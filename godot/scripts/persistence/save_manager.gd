extends Node

signal profile_changed

const SAVE_VERSION := 2
const PROFILE_PATH := "user://save_profile.json"
const SETTINGS_PATH := "user://settings.json"
const INVENTIONS_DIR := "user://inventions"
const REPLAYS_DIR := "user://replays"

var profile: Dictionary = {}
var settings: Dictionary = {}
var last_newly_discovered_styles: Array[String] = []


func _ready() -> void:
	_ensure_dirs()
	load_settings()
	load_profile()


func _ensure_dirs() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(INVENTIONS_DIR))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(REPLAYS_DIR))


static func default_profile() -> Dictionary:
	return {
		"version": SAVE_VERSION,
		"player_name": "Maker",
		"avatar_color": "#F49824",
		"workshop_theme": "rooftop_sunset",
		"unlocked_parts": [
			"bamboo_stick",
			"wooden_plank",
			"plastic_bottle",
			"bucket",
			"rope",
			"bicycle_wheel",
			"small_motor",
			"hinge",
			"slipper"
		],
		"completed_challenges": {},
		"discovered_styles": {},
		"achievements": [],
		"stats": {
			"challenges_completed": 0,
			"total_runs": 0,
			"parts_placed": 0,
			"daily_completed": 0,
			"competitive_wins": 0
		},
		"privacy": {
			"offline_only": false,
			"analytics_opt_in": false
		}
	}


static func default_settings() -> Dictionary:
	return {
		"version": 1,
		"music_volume": 0.75,
		"sfx_volume": 0.85,
		"ambience_volume": 0.65,
		"ui_volume": 0.85,
		"quality_preset": "balanced",
		"target_fps": 60,
		"shake_strength": 1.0,
		"haptics_enabled": true,
		"reduced_motion": false,
		"colorblind_cues": false,
		"ui_scale": 1.0,
		"tutorial_completed": false,
		"server_url": "http://127.0.0.1:8787"
	}


func save_atomic(path: String, data: Dictionary) -> Error:
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	if not f.store_string(JSON.stringify(data, "\t")):
		f.close()
		return ERR_FILE_CANT_WRITE
	f.close()
	var abs_path := ProjectSettings.globalize_path(path)
	var abs_tmp := ProjectSettings.globalize_path(tmp)
	var abs_bak := abs_path + ".bak"
	if FileAccess.file_exists(path):
		DirAccess.rename_absolute(abs_path, abs_bak)
	return DirAccess.rename_absolute(abs_tmp, abs_path)


func load_json_safe(path: String) -> Dictionary:
	for candidate in [path, path + ".bak"]:
		if FileAccess.file_exists(candidate):
			var raw := FileAccess.get_file_as_string(candidate)
			var parser := JSON.new()
			if parser.parse(raw) == OK and parser.data is Dictionary and (parser.data as Dictionary).has("version"):
				var dict := parser.data as Dictionary
				dict["version"] = int(dict["version"])
				return dict
	return {}


func load_profile() -> Dictionary:
	var loaded := load_json_safe(PROFILE_PATH)
	if loaded.is_empty():
		profile = default_profile()
		save_profile()
		return profile
	profile = migrate_profile(loaded)
	return profile


func migrate_profile(data: Dictionary) -> Dictionary:
	var v := int(data.get("version", 1))
	if v > SAVE_VERSION:
		push_warning("Save profile version %d is newer than supported %d; falling back cleanly." % [v, SAVE_VERSION])
		return default_profile()
	var d := data.duplicate(true)
	if v < 2:
		if not d.has("workshop_theme"):
			d["workshop_theme"] = "rooftop_sunset"
		if not d.has("privacy"):
			d["privacy"] = {"offline_only": false, "analytics_opt_in": false}
		d["version"] = 2
	var def := default_profile()
	for k in def.keys():
		if not d.has(k):
			d[k] = def[k]
	return d


func save_profile() -> Error:
	profile["version"] = SAVE_VERSION
	var err := save_atomic(PROFILE_PATH, profile)
	profile_changed.emit()
	return err


func load_settings() -> Dictionary:
	var loaded := load_json_safe(SETTINGS_PATH)
	if loaded.is_empty():
		settings = default_settings()
		save_settings()
		return settings
	var def := default_settings()
	for k in def.keys():
		if not loaded.has(k):
			loaded[k] = def[k]
	settings = loaded
	return settings


func save_settings() -> Error:
	return save_atomic(SETTINGS_PATH, settings)


func unlock_part(part_id: String) -> void:
	if part_id.is_empty():
		return
	var unlocked: Array = profile.get("unlocked_parts", [])
	if not unlocked.has(part_id):
		unlocked.append(part_id)
		profile["unlocked_parts"] = unlocked


func unlock_all_parts_for_sandbox() -> Array[String]:
	return ComponentCatalog.get_ordered_ids()


func is_part_unlocked(part_id: String) -> bool:
	var unlocked: Array = profile.get("unlocked_parts", [])
	return unlocked.has(part_id)


func record_challenge_result(challenge_id: String, score_res: Dictionary, blueprint: BlueprintModel) -> Array[String]:
	var newly_unlocked_achievements: Array[String] = []
	var completed_map: Dictionary = profile.get("completed_challenges", {})
	var existing: Dictionary = completed_map.get(challenge_id, {})
	var prev_best := int(existing.get("best_score", 0))
	var new_score := int(score_res.get("score", 0))
	var first_time := not completed_map.has(challenge_id)

	completed_map[challenge_id] = {
		"best_score": maxi(prev_best, new_score),
		"best_stars": maxi(int(existing.get("best_stars", 0)), int(score_res.get("stars", 0))),
		"best_time_s": minf(float(existing.get("best_time_s", 9999.0)), float(score_res.get("elapsed_s", 9999.0))),
		"best_cost": mini(int(existing.get("best_cost", 99999)), int(score_res.get("cost", 99999))),
		"medal": String(score_res.get("medal", "Bronze")) if new_score >= prev_best else String(existing.get("medal", "Bronze")),
		"blueprint_hash": blueprint.canonical_hash(),
	}
	profile["completed_challenges"] = completed_map

	last_newly_discovered_styles = []
	var styles_map: Dictionary = profile.get("discovered_styles", {})
	var chal_styles: Array = styles_map.get(challenge_id, [])
	for st_name in classify_solution_styles(blueprint):
		if not chal_styles.has(st_name):
			chal_styles.append(st_name)
			last_newly_discovered_styles.append(st_name)
	styles_map[challenge_id] = chal_styles
	profile["discovered_styles"] = styles_map

	var stats: Dictionary = profile.get("stats", {})
	if first_time:
		stats["challenges_completed"] = int(stats.get("challenges_completed", 0)) + 1
	stats["total_runs"] = int(stats.get("total_runs", 0)) + 1
	profile["stats"] = stats

	# Check achievement milestones
	newly_unlocked_achievements = _evaluate_achievements()
	save_profile()
	return newly_unlocked_achievements


func get_discovered_styles(challenge_id: String) -> Array:
	var styles_map: Dictionary = profile.get("discovered_styles", {})
	var arr: Variant = styles_map.get(challenge_id, [])
	return arr if arr is Array else []


func get_total_discovered_style_count() -> int:
	var total := 0
	var styles_map: Dictionary = profile.get("discovered_styles", {})
	for val in styles_map.values():
		if val is Array:
			total += (val as Array).size()
	return total


static func classify_solution_styles(bp: BlueprintModel) -> Array[String]:
	var out: Array[String] = []
	if bp == null:
		return out
	var counts := bp.count_by_type()
	if int(counts.get("small_motor", 0)) > 0 or int(counts.get("bicycle_wheel", 0)) >= 2:
		out.append("Motor & Wheels")
	if int(counts.get("balloon", 0)) > 0:
		out.append("Balloon Lift")
	if int(counts.get("old_fan", 0)) > 0 or int(counts.get("umbrella", 0)) > 0 or int(counts.get("cardboard_sheet", 0)) > 0:
		out.append("Wind & Glider")
	if int(counts.get("plastic_bottle", 0)) > 0 or int(counts.get("bucket", 0)) > 0:
		out.append("Buoyant Vessel")
	if int(counts.get("spring", 0)) > 0 or int(counts.get("rubber_band", 0)) > 0 or int(counts.get("hinge", 0)) > 0:
		out.append("Elastic & Pivot")
	if int(counts.get("rope", 0)) > 0:
		out.append("Rope Rigging")
	if out.is_empty():
		out.append("Gravity Ramp")
	if (bp.parts.size() + bp.links.size()) <= 3:
		out.append("Minimalist")
	return out


func increment_run_stat(key: String, delta: int = 1) -> void:
	var stats: Dictionary = profile.get("stats", {})
	stats[key] = int(stats.get(key, 0)) + delta
	profile["stats"] = stats
	_evaluate_achievements()
	save_profile()


func _evaluate_achievements() -> Array[String]:
	var newly: Array[String] = []
	var unlocked: Array = profile.get("achievements", [])
	var stats: Dictionary = profile.get("stats", {})
	var completed: Dictionary = profile.get("completed_challenges", {})

	var three_stars := 0
	for c in completed.values():
		if c is Dictionary and int(c.get("best_stars", 0)) >= 3:
			three_stars += 1

	var checks := {
		"first_jugaad": int(stats.get("challenges_completed", 0)) >= 1,
		"ten_inventions": int(stats.get("challenges_completed", 0)) >= 10,
		"half_campaign": int(stats.get("challenges_completed", 0)) >= 21,
		"full_campaign": int(stats.get("challenges_completed", 0)) >= 40,
		"master_engineer": three_stars >= 10,
		"frugal_genius": int(stats.get("parts_placed", 0)) >= 25,
		"daily_contender": int(stats.get("daily_completed", 0)) >= 1,
		"competitive_winner": int(stats.get("competitive_wins", 0)) >= 1,
	}
	for ach_id in checks.keys():
		if checks[ach_id] and not unlocked.has(ach_id):
			unlocked.append(ach_id)
			newly.append(ach_id)
	profile["achievements"] = unlocked
	return newly


func save_invention(slot_name: String, blueprint: BlueprintModel) -> Error:
	_ensure_dirs()
	var safe_name := slot_name.validate_filename()
	if safe_name.is_empty():
		safe_name = "invention_%d" % Time.get_unix_time_from_system()
	var path := "%s/%s.json" % [INVENTIONS_DIR, safe_name]
	var data := blueprint.to_dict()
	data["saved_at"] = Time.get_datetime_string_from_system(true)
	return save_atomic(path, data)


func list_inventions() -> Array[Dictionary]:
	_ensure_dirs()
	var results: Array[Dictionary] = []
	var dir := DirAccess.open(INVENTIONS_DIR)
	if dir == null:
		return results
	dir.list_dir_begin()
	var fname := dir.get_next()
	while fname != "":
		if not dir.current_is_dir() and fname.ends_with(".json") and not fname.ends_with(".bak"):
			var raw := FileAccess.get_file_as_string("%s/%s" % [INVENTIONS_DIR, fname])
			var parsed: Variant = JSON.parse_string(raw)
			if parsed is Dictionary:
				parsed["_filename"] = fname
				results.append(parsed)
		fname = dir.get_next()
	dir.list_dir_end()
	results.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return String(a.get("saved_at", "")) > String(b.get("saved_at", ""))
	)
	return results


func save_replay(replay_id: String, replay_data: Dictionary) -> Error:
	_ensure_dirs()
	var safe := replay_id.validate_filename()
	return save_atomic("%s/%s.json" % [REPLAYS_DIR, safe], replay_data)


func load_replay(replay_id: String) -> Dictionary:
	var safe := replay_id.validate_filename()
	return load_json_safe("%s/%s.json" % [REPLAYS_DIR, safe])


func reset_all_local_data() -> void:
	profile = default_profile()
	settings = default_settings()
	save_profile()
	save_settings()
