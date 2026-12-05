class_name BlueprintModel
extends RefCounted

const SCHEMA_VERSION := 1
const MAX_TOTAL_PARTS := 64
const MAX_TOTAL_LINKS := 96
const MAX_LINK_SPAN := 6.5
const MIN_SAME_LANE_SEPARATION := 0.22

var version: int = SCHEMA_VERSION
var challenge_id: String = ""
var seed: int = 1
var title: String = "My Jugaad"
var author_name: String = "Player"
var parts: Array[Dictionary] = []
var links: Array[Dictionary] = []
var controls: Array[Dictionary] = []


static func create_empty(p_challenge_id: String, p_seed: int = 1, p_title: String = "My Jugaad") -> BlueprintModel:
	var bp := BlueprintModel.new()
	bp.challenge_id = p_challenge_id
	bp.seed = p_seed
	bp.title = p_title
	return bp


func clone() -> BlueprintModel:
	return BlueprintModel.from_dict(to_dict())


func to_dict() -> Dictionary:
	var sorted_parts := parts.duplicate(true)
	sorted_parts.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return String(a.get("id", "")) < String(b.get("id", ""))
	)
	var sorted_links := links.duplicate(true)
	sorted_links.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return String(a.get("id", "")) < String(b.get("id", ""))
	)
	var sorted_controls := controls.duplicate(true)
	sorted_controls.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ta := int(a.get("tick", 0))
		var tb := int(b.get("tick", 0))
		if ta == tb:
			return String(a.get("part_id", "")) < String(b.get("part_id", ""))
		return ta < tb
	)
	return {
		"version": version,
		"challenge_id": challenge_id,
		"seed": seed,
		"title": title,
		"author_name": author_name,
		"parts": sorted_parts,
		"links": sorted_links,
		"controls": sorted_controls,
	}


static func from_dict(data: Dictionary) -> BlueprintModel:
	var bp := BlueprintModel.new()
	bp.version = int(data.get("version", SCHEMA_VERSION))
	bp.challenge_id = String(data.get("challenge_id", ""))
	bp.seed = int(data.get("seed", 1))
	bp.title = String(data.get("title", "My Jugaad")).left(64)
	bp.author_name = String(data.get("author_name", "Player")).left(32)
	var raw_parts: Variant = data.get("parts", [])
	if raw_parts is Array:
		for item in raw_parts:
			if item is Dictionary:
				var p_type := String(item.get("type", ""))
				var raw_pos: Variant = item.get("pos", [0.0, 0.0])
				var px := 0.0
				var py := 0.0
				if raw_pos is Array and raw_pos.size() >= 2:
					px = float(raw_pos[0])
					py = float(raw_pos[1])
				bp.parts.append({
					"id": String(item.get("id", "")),
					"type": p_type,
					"pos": [snappedf(px, 0.01), snappedf(py, 0.01)],
					"rot_deg": snappedf(float(item.get("rot_deg", 0.0)), 0.1),
					"param": ComponentCatalog.clamp_param(p_type, float(item.get("param", 1.0))),
					"pinned": bool(item.get("pinned", false)),
				})
	var raw_links: Variant = data.get("links", [])
	if raw_links is Array:
		for item in raw_links:
			if item is Dictionary:
				var l_type := String(item.get("type", ""))
				var a_loc: Variant = item.get("a_local", [0.0, 0.0])
				var b_loc: Variant = item.get("b_local", [0.0, 0.0])
				bp.links.append({
					"id": String(item.get("id", "")),
					"type": l_type,
					"a": String(item.get("a", "")),
					"b": String(item.get("b", "")),
					"a_local": [float(a_loc[0]) if a_loc is Array and a_loc.size() >= 2 else 0.0, float(a_loc[1]) if a_loc is Array and a_loc.size() >= 2 else 0.0],
					"b_local": [float(b_loc[0]) if b_loc is Array and b_loc.size() >= 2 else 0.0, float(b_loc[1]) if b_loc is Array and b_loc.size() >= 2 else 0.0],
					"param": ComponentCatalog.clamp_param(l_type, float(item.get("param", 1.0))),
				})
	var raw_controls: Variant = data.get("controls", [])
	if raw_controls is Array:
		for item in raw_controls:
			if item is Dictionary:
				bp.controls.append({
					"tick": maxi(0, int(item.get("tick", 0))),
					"part_id": String(item.get("part_id", "")),
					"action": String(item.get("action", "set_param")),
					"value": float(item.get("value", 0.0)),
				})
	return bp


func canonical_hash() -> String:
	var canonical := JSON.stringify(to_dict())
	return canonical.sha256_text()


func to_share_code() -> String:
	var bytes := JSON.stringify(to_dict()).to_utf8_buffer()
	return "JGD1:" + Marshalls.raw_to_base64(bytes)


static func from_share_code(raw_code: String) -> BlueprintModel:
	var cleaned := raw_code.strip_edges()
	if not cleaned.begins_with("JGD1:"):
		return null
	var payload_b64 := cleaned.substr(5).strip_edges()
	if payload_b64.is_empty():
		return null
	var raw := Marshalls.base64_to_raw(payload_b64)
	if raw.is_empty():
		return null
	var json_str := raw.get_string_from_utf8()
	if json_str.is_empty():
		return null
	var parsed := JSON.new()
	if parsed.parse(json_str) != OK or not (parsed.data is Dictionary):
		return null
	return from_dict(parsed.data as Dictionary)


func compute_total_cost() -> int:
	var total := 0
	for p in parts:
		total += ComponentCatalog.get_cost(String(p.get("type", "")))
	for l in links:
		total += ComponentCatalog.get_cost(String(l.get("type", "")))
	return total


func count_by_type() -> Dictionary:
	var counts: Dictionary = {}
	for p in parts:
		var t := String(p.get("type", ""))
		counts[t] = int(counts.get(t, 0)) + 1
	for l in links:
		var t := String(l.get("type", ""))
		counts[t] = int(counts.get(t, 0)) + 1
	return counts


func next_part_id(prefix: String = "p") -> String:
	var max_num := 0
	for p in parts:
		var pid := String(p.get("id", ""))
		if pid.begins_with(prefix + "_"):
			max_num = maxi(max_num, pid.trim_prefix(prefix + "_").to_int())
	return "%s_%03d" % [prefix, max_num + 1]


func next_link_id() -> String:
	var max_num := 0
	for l in links:
		var lid := String(l.get("id", ""))
		if lid.begins_with("l_"):
			max_num = maxi(max_num, lid.trim_prefix("l_").to_int())
	return "l_%03d" % (max_num + 1)


func find_part(part_id: String) -> Dictionary:
	for p in parts:
		if String(p.get("id", "")) == part_id:
			return p
	return {}


func add_part(p_type: String, pos: Vector2, rot_deg: float = 0.0, param: float = -99999.0, pinned: bool = false) -> Dictionary:
	var def := ComponentCatalog.get_def(p_type)
	var final_param := float(def.get("default_param", 1.0)) if param < -90000.0 else ComponentCatalog.clamp_param(p_type, param)
	var entry := {
		"id": next_part_id(),
		"type": p_type,
		"pos": [snappedf(pos.x, 0.05), snappedf(pos.y, 0.05)],
		"rot_deg": snappedf(rot_deg, 1.0),
		"param": final_param,
		"pinned": pinned,
	}
	parts.append(entry)
	return entry


func add_link(l_type: String, a_id: String, b_id: String, a_local: Vector2 = Vector2.ZERO, b_local: Vector2 = Vector2.ZERO, param: float = -99999.0) -> Dictionary:
	var def := ComponentCatalog.get_def(l_type)
	var final_param := float(def.get("default_param", 1.0)) if param < -90000.0 else ComponentCatalog.clamp_param(l_type, param)
	var entry := {
		"id": next_link_id(),
		"type": l_type,
		"a": a_id,
		"b": b_id,
		"a_local": [snappedf(a_local.x, 0.01), snappedf(a_local.y, 0.01)],
		"b_local": [snappedf(b_local.x, 0.01), snappedf(b_local.y, 0.01)],
		"param": final_param,
	}
	links.append(entry)
	return entry


func remove_part(part_id: String) -> void:
	for i in range(parts.size() - 1, -1, -1):
		if String(parts[i].get("id", "")) == part_id:
			parts.remove_at(i)
	for i in range(links.size() - 1, -1, -1):
		if String(links[i].get("a", "")) == part_id or String(links[i].get("b", "")) == part_id:
			links.remove_at(i)


func validate_against_challenge(challenge: Dictionary, enforce_inventory: bool = true) -> Dictionary:
	var errors: Array[String] = []
	if version != SCHEMA_VERSION:
		errors.append("Unsupported blueprint schema version: %d" % version)
	if parts.size() > MAX_TOTAL_PARTS:
		errors.append("Too many parts (%d > %d)" % [parts.size(), MAX_TOTAL_PARTS])
	if links.size() > MAX_TOTAL_LINKS:
		errors.append("Too many links (%d > %d)" % [links.size(), MAX_TOTAL_LINKS])

	var part_map: Dictionary = {}
	var counts: Dictionary = {}
	var total_cost := 0
	var build_zones: Array = challenge.get("build_zones", [])
	var anchors: Dictionary = {}
	for anc in challenge.get("anchors", []):
		if anc is Dictionary:
			anchors[String(anc.get("id", ""))] = anc

	for p in parts:
		var pid := String(p.get("id", ""))
		var p_type := String(p.get("type", ""))
		if pid.is_empty():
			errors.append("Part missing id")
			continue
		if part_map.has(pid):
			errors.append("Duplicate part id: %s" % pid)
			continue
		if not ComponentCatalog.has_component(p_type) or ComponentCatalog.is_link_component(p_type):
			errors.append("Invalid placeable part type: %s" % p_type)
			continue
		part_map[pid] = p
		counts[p_type] = int(counts.get(p_type, 0)) + 1
		total_cost += ComponentCatalog.get_cost(p_type)

		var pos_arr: Array = p.get("pos", [0.0, 0.0])
		var pos := Vector2(float(pos_arr[0]), float(pos_arr[1]))
		if not is_finite(pos.x) or not is_finite(pos.y):
			errors.append("Non-finite coordinate on %s" % pid)
			continue
		if build_zones.size() > 0:
			var inside := false
			for z in build_zones:
				if z is Dictionary:
					var zx := float(z.get("x", 0.0))
					var zy := float(z.get("y", 0.0))
					var zw := float(z.get("w", 20.0))
					var zh := float(z.get("h", 12.0))
					if pos.x >= zx - zw * 0.5 and pos.x <= zx + zw * 0.5 and pos.y >= zy - zh * 0.5 and pos.y <= zy + zh * 0.5:
						inside = true
						break
			if not inside:
				errors.append("Part %s outside allowed build zone at (%.2f, %.2f)" % [pid, pos.x, pos.y])

		var param_val := float(p.get("param", 0.0))
		var def := ComponentCatalog.get_def(p_type)
		if param_val < float(def.get("param_min", 0.0)) - 0.001 or param_val > float(def.get("param_max", 1.0)) + 0.001:
			errors.append("Parameter out of bounds on %s" % pid)

	# Impossible stacked overlap check on same collision Z-lane
	for i in range(parts.size()):
		var a := parts[i]
		var ta := String(a.get("type", ""))
		if not ComponentCatalog.has_component(ta):
			continue
		var def_a := ComponentCatalog.get_def(ta)
		var lane_a := int(def_a.get("z_lane", 0))
		var pos_a := Vector2(float(a["pos"][0]), float(a["pos"][1]))
		for j in range(i + 1, parts.size()):
			var b := parts[j]
			var tb := String(b.get("type", ""))
			if not ComponentCatalog.has_component(tb):
				continue
			var def_b := ComponentCatalog.get_def(tb)
			var lane_b := int(def_b.get("z_lane", 0))
			if lane_a == lane_b and ta != "hinge" and tb != "hinge":
				var pos_b := Vector2(float(b["pos"][0]), float(b["pos"][1]))
				if pos_a.distance_to(pos_b) < MIN_SAME_LANE_SEPARATION:
					errors.append("Impossible overlap between %s and %s" % [a["id"], b["id"]])

	# Validate links
	var link_ids: Dictionary = {}
	for l in links:
		var lid := String(l.get("id", ""))
		var l_type := String(l.get("type", ""))
		var a_id := String(l.get("a", ""))
		var b_id := String(l.get("b", ""))
		if lid.is_empty() or link_ids.has(lid):
			errors.append("Invalid or duplicate link id: %s" % lid)
			continue
		link_ids[lid] = true
		if not ComponentCatalog.has_component(l_type) or not ComponentCatalog.is_link_component(l_type):
			errors.append("Invalid link type: %s" % l_type)
			continue
		if a_id == b_id:
			errors.append("Self-loop link on %s" % a_id)
			continue
		if not part_map.has(a_id) and not anchors.has(a_id):
			errors.append("Link %s missing endpoint %s" % [lid, a_id])
			continue
		if not part_map.has(b_id) and not anchors.has(b_id):
			errors.append("Link %s missing endpoint %s" % [lid, b_id])
			continue
		var pos_a := _endpoint_world_pos(a_id, l.get("a_local", [0.0, 0.0]), part_map, anchors)
		var pos_b := _endpoint_world_pos(b_id, l.get("b_local", [0.0, 0.0]), part_map, anchors)
		if pos_a.distance_to(pos_b) > MAX_LINK_SPAN:
			errors.append("Link %s span exceeds %.1fm" % [lid, MAX_LINK_SPAN])
		counts[l_type] = int(counts.get(l_type, 0)) + 1
		total_cost += ComponentCatalog.get_cost(l_type)

	if enforce_inventory:
		var inv: Dictionary = challenge.get("inventory", {})
		for mat_id in counts.keys():
			var used := int(counts[mat_id])
			var allowed := int(inv.get(mat_id, 0))
			if used > allowed:
				errors.append("Material limit exceeded for %s (%d > %d)" % [mat_id, used, allowed])
		var budget := int(challenge.get("budget", 9999))
		if total_cost > budget:
			errors.append("Budget exceeded (%d > %d)" % [total_cost, budget])

	return {
		"ok": errors.is_empty(),
		"errors": errors,
		"part_counts": counts,
		"total_cost": total_cost,
	}


static func _endpoint_world_pos(id: String, local_arr: Variant, part_map: Dictionary, anchors: Dictionary) -> Vector2:
	var local_v := Vector2.ZERO
	if local_arr is Array and local_arr.size() >= 2:
		local_v = Vector2(float(local_arr[0]), float(local_arr[1]))
	if part_map.has(id):
		var p: Dictionary = part_map[id]
		var base := Vector2(float(p["pos"][0]), float(p["pos"][1]))
		var rad := deg_to_rad(float(p.get("rot_deg", 0.0)))
		return base + local_v.rotated(rad)
	if anchors.has(id):
		var anc: Dictionary = anchors[id]
		var ap: Array = anc.get("pos", [0.0, 0.0])
		return Vector2(float(ap[0]), float(ap[1])) + local_v
	return Vector2.ZERO
