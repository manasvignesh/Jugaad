class_name ChallengeRegistry
extends RefCounted

static var _cached: Array[Dictionary] = []


static func get_all() -> Array[Dictionary]:
	if not _cached.is_empty():
		return _cached
	_cached = _build_all_challenges()
	return _cached


static func get_by_id(challenge_id: String) -> Dictionary:
	for c in get_all():
		if String(c.get("id", "")) == challenge_id:
			return c.duplicate(true)
	return {}


static func get_by_category(category: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for c in get_all():
		if String(c.get("category", "")) == category:
			out.append(c)
	return out


static func get_daily_challenge_for_day(day_index: int) -> Dictionary:
	var all := get_all()
	var playable: Array[Dictionary] = []
	for c in all:
		if String(c.get("category", "")) != "tutorial":
			playable.append(c)
	var pick := playable[posmod(day_index, playable.size())].duplicate(true)
	pick["seed"] = 10000 + day_index * 7919
	pick["is_daily"] = true
	return pick


static func _make(
	idx: int,
	id: String,
	title: String,
	cat: String,
	theme: String,
	desc: String,
	hint: String,
	win_cond: String,
	inv: Dictionary,
	budget: int,
	par_cost: int,
	par_time: float,
	time_limit: float,
	terrain: Array,
	payloads: Array,
	targets: Array,
	opts: Dictionary = {}
) -> Dictionary:
	var d := {
		"index": idx,
		"id": id,
		"title": title,
		"category": cat,
		"theme": theme,
		"seed": 1000 + idx * 137,
		"description": desc,
		"hint": hint,
		"demo_caption": String(opts.get("demo_caption", desc)),
		"demo_blueprint": opts.get("demo_blueprint", {}),
		"win_condition": win_cond,
		"inventory": inv,
		"budget": budget,
		"par_cost": par_cost,
		"par_time_s": par_time,
		"time_limit_s": time_limit,
		"gravity_scale": float(opts.get("gravity_scale", 1.0)),
		"wind_force": opts.get("wind_force", [0.0, 0.0]),
		"wind_gust": bool(opts.get("wind_gust", false)),
		"rain_enabled": bool(opts.get("rain_enabled", false)),
		"build_zones": opts.get("build_zones", [{"x": -3.5, "y": 3.4, "w": 11.5, "h": 6.8}]),
		"anchors": opts.get("anchors", []),
		"terrain_blocks": terrain,
		"water_zones": opts.get("water_zones", []),
		"hazards": opts.get("hazards", []),
		"payloads": payloads,
		"targets": targets,
		"unlocks_part": String(opts.get("unlocks_part", "")),
	}
	return d


static func _build_all_challenges() -> Array[Dictionary]:
	var list: Array[Dictionary] = []

	# ==================== TUTORIALS (2) ====================
	list.append(_make(
		1, "tut_01_mango_ramp", "First Jugaad: Roll the Mango", "tutorial", "rooftop",
		"Guide the ripe Alphonso mango across the courtyard gap into the basket using planks and bamboo.",
		"Bridge the gap with angled wooden planks or bounce it off a slipper!",
		ChallengeModel.WIN_DELIVER_PAYLOAD,
		{"wooden_plank": 4, "bamboo_stick": 4, "slipper": 2, "rope": 2},
		65, 36, 9.0, 22.0,
		[
			{"pos": [-5.1, 1.45], "size": [5.6, 1.0], "rot_deg": -8.0, "kind": "terracotta"},
			{"pos": [5.0, 0.2], "size": [6.4, 1.0], "rot_deg": 0.0, "kind": "terracotta"},
			{"pos": [-1.0, -2.0], "size": [22.0, 1.0], "rot_deg": 0.0, "kind": "ground"}
		],
		[{"id": "mango_1", "kind": "mango", "pos": [-6.6, 2.7], "mass": 1.1, "fragile_impulse": 999.0}],
		[{"id": "goal_1", "kind": "goal_zone", "pos": [5.2, 1.4], "size": [3.2, 2.0], "required_count": 1}],
		{
			"unlocks_part": "bicycle_wheel",
			"anchors": [{"id": "anchor_left", "pos": [-2.18, 1.38], "label": "Left Terrace Edge"}, {"id": "anchor_right", "pos": [1.70, 0.65], "label": "Far Terrace Edge"}],
			"build_zones": [{"x": -0.5, "y": 2.4, "w": 15.0, "h": 6.0}],
			"demo_caption": "Demo: Two angled planks carry the mango straight across.",
			"demo_blueprint": {
				"parts": [
					{"id": "d1", "type": "wooden_plank", "pos": [-1.12, 1.18], "rot_deg": -11.0, "param": 1.0},
					{"id": "d2", "type": "wooden_plank", "pos": [0.65, 0.84], "rot_deg": -10.0, "param": 1.0}
				],
				"links": []
			}
		}
	))

	list.append(_make(
		2, "tut_02_motor_cart", "Chai Cart Express", "tutorial", "rooftop",
		"Deliver the parcel uphill onto the terrace stall. Attach wheels and a small motor, or push with ropes!",
		"Place a plank chassis, snap two bicycle wheels, add a small motor, and set positive RPM.",
		ChallengeModel.WIN_DELIVER_PAYLOAD,
		{"wooden_plank": 3, "bamboo_stick": 4, "bicycle_wheel": 4, "small_motor": 2, "hinge": 2, "bucket": 1, "slipper": 2},
		95, 62, 11.0, 26.0,
		[
			{"pos": [-5.8, 0.0], "size": [6.5, 1.0], "rot_deg": 0.0, "kind": "terracotta"},
			{"pos": [0.8, 0.65], "size": [7.5, 0.9], "rot_deg": 10.0, "kind": "terracotta"},
			{"pos": [6.4, 1.3], "size": [4.5, 1.0], "rot_deg": 0.0, "kind": "terracotta"}
		],
		[{"id": "parcel_1", "kind": "parcel", "pos": [-5.2, 2.2], "mass": 1.3, "fragile_impulse": 999.0}],
		[{"id": "goal_1", "kind": "goal_zone", "pos": [6.8, 2.5], "size": [2.8, 2.0], "required_count": 1}],
		{
			"unlocks_part": "cardboard_sheet",
			"build_zones": [{"x": -5.4, "y": 2.3, "w": 6.0, "h": 4.5}],
			"demo_caption": "Demo: A two-wheel motorized chassis climbs the slope with cargo.",
			"demo_blueprint": {
				"parts": [
					{"id": "d1", "type": "wooden_plank", "pos": [-5.2, 1.32], "rot_deg": 0.0, "param": 1.0},
					{"id": "d2", "type": "bicycle_wheel", "pos": [-6.1, 1.02], "rot_deg": 0.0, "param": 10.0},
					{"id": "d3", "type": "bicycle_wheel", "pos": [-4.3, 1.02], "rot_deg": 0.0, "param": 10.0},
					{"id": "d4", "type": "small_motor", "pos": [-5.74, 1.00], "rot_deg": 0.0, "param": 80.0},
					{"id": "d5", "type": "bamboo_stick", "pos": [-6.2, 1.92], "rot_deg": 90.0, "param": 1.0},
					{"id": "d6", "type": "bamboo_stick", "pos": [-4.2, 1.92], "rot_deg": 90.0, "param": 1.0}
				],
				"links": []
			}
		}
	))

	# ==================== TRANSPORTATION (10) ====================
	list.append(_make(
		3, "trans_01_mango_river", "Mango Across the Ghat", "transportation", "village_ghat",
		"Carry the mango across the calm river. Float a bottle raft, swing a ropeway, or catapult it!",
		"Plastic bottles float effortlessly — strap two under a plank or bucket with a fan/motor, or string a ropeway from the hooks!",
		ChallengeModel.WIN_DELIVER_PAYLOAD,
		{"wooden_plank": 4, "bamboo_stick": 6, "plastic_bottle": 6, "bucket": 2, "rope": 4, "rubber_band": 3, "old_fan": 2, "bicycle_wheel": 2, "small_motor": 1},
		110, 62, 14.0, 32.0,
		[
			{"pos": [-7.8, 0.0], "size": [6.4, 1.4], "rot_deg": 0.0, "kind": "stone"},
			{"pos": [-3.8, -0.38], "size": [3.6, 0.55], "rot_deg": -16.0, "kind": "stone"},
			{"pos": [0.0, -2.3], "size": [10.0, 1.0], "rot_deg": 0.0, "kind": "bed"},
			{"pos": [3.8, -0.38], "size": [3.6, 0.55], "rot_deg": 16.0, "kind": "stone"},
			{"pos": [7.8, 0.0], "size": [6.4, 1.4], "rot_deg": 0.0, "kind": "stone"}
		],
		[{"id": "mango_1", "kind": "mango", "pos": [-5.2, 1.65], "mass": 1.0, "fragile_impulse": 999.0}],
		[{"id": "goal_1", "kind": "goal_zone", "pos": [6.1, 1.5], "size": [3.6, 2.2], "required_count": 1}],
		{
			"water_zones": [{"pos": [0.0, -0.68], "size": [8.8, 2.12]}],
			"anchors": [{"id": "anchor_left", "pos": [-5.0, 5.2], "label": "Ghat Tree"}, {"id": "anchor_right", "pos": [5.5, 5.2], "label": "Far Post"}],
			"build_zones": [{"x": -1.0, "y": 2.8, "w": 17.0, "h": 7.0}],
			"unlocks_part": "old_fan"
		}
	))

	list.append(_make(
		4, "trans_02_fragile_egg", "Monsoon Egg Express", "transportation", "monsoon_lane",
		"Deliver the fragile egg intact across cobblestone bumps. Hard jolts will crack the shell!",
		"Cushion the bucket or deck with rubber chappals, springs, or a balloon lift.",
		ChallengeModel.WIN_DELIVER_PAYLOAD,
		{"wooden_plank": 4, "bamboo_stick": 4, "bicycle_wheel": 4, "small_motor": 2, "slipper": 4, "spring": 3, "bucket": 2, "rubber_band": 2},
		120, 74, 14.0, 30.0,
		[
			{"pos": [-6.5, 0.0], "size": [6.5, 1.0], "rot_deg": 0.0, "kind": "cobble"},
			{"pos": [-2.0, 0.2], "size": [1.5, 0.7], "rot_deg": 12.0, "kind": "cobble"},
			{"pos": [0.4, 0.25], "size": [1.6, 0.7], "rot_deg": -10.0, "kind": "cobble"},
			{"pos": [2.8, 0.2], "size": [1.5, 0.7], "rot_deg": 10.0, "kind": "cobble"},
			{"pos": [7.0, 0.0], "size": [6.0, 1.0], "rot_deg": 0.0, "kind": "cobble"}
		],
		[{"id": "egg_1", "kind": "egg", "pos": [-6.0, 2.0], "mass": 0.75, "fragile_impulse": 9.5}],
		[{"id": "goal_1", "kind": "goal_zone", "pos": [7.4, 1.3], "size": [2.8, 2.0], "required_count": 1}],
		{"build_zones": [{"x": -5.8, "y": 2.2, "w": 5.5, "h": 4.5}], "unlocks_part": "rubber_band"}
	))

	list.append(_make(
		5, "trans_03_broken_parcel", "Broken Steps Delivery", "transportation", "railway_arch",
		"Haul the heavy parcel over stepped railway masonry without getting snagged.",
		"Large bicycle wheels climb steps, or build a ramp bridge with planks and bamboo.",
		ChallengeModel.WIN_DELIVER_PAYLOAD,
		{"wooden_plank": 5, "bamboo_stick": 6, "bicycle_wheel": 4, "small_motor": 2, "old_fan": 2, "rope": 3, "hinge": 2},
		115, 72, 13.0, 30.0,
		[
			{"pos": [-7.0, 0.0], "size": [5.5, 1.0], "rot_deg": 0.0, "kind": "stone"},
			{"pos": [-2.5, 0.55], "size": [3.0, 1.2], "rot_deg": 0.0, "kind": "stone"},
			{"pos": [1.2, 1.1], "size": [3.2, 1.2], "rot_deg": 0.0, "kind": "stone"},
			{"pos": [6.0, 1.1], "size": [5.5, 1.2], "rot_deg": 0.0, "kind": "stone"}
		],
		[{"id": "parcel_1", "kind": "parcel", "pos": [-6.5, 2.1], "mass": 1.5, "fragile_impulse": 999.0}],
		[{"id": "goal_1", "kind": "goal_zone", "pos": [6.8, 2.4], "size": [2.6, 2.0], "required_count": 1}],
		{"build_zones": [{"x": -1.5, "y": 2.8, "w": 15.0, "h": 6.5}], "unlocks_part": "spring"}
	))

	list.append(_make(
		6, "trans_04_uphill_climb", "Charminar Hill Climb", "transportation", "rooftop",
		"Move the heavy mango crate up a steep 22-degree terrace slope.",
		"Keep center of mass low between wide bicycle wheels, or push with two fans!",
		ChallengeModel.WIN_DELIVER_PAYLOAD,
		{"wooden_plank": 4, "bamboo_stick": 4, "bicycle_wheel": 4, "small_motor": 3, "old_fan": 2, "slipper": 3, "bucket": 1},
		125, 78, 13.0, 30.0,
		[
			{"pos": [-7.0, -0.5], "size": [5.0, 1.0], "rot_deg": 0.0, "kind": "terracotta"},
			{"pos": [-0.4, 1.25], "size": [10.0, 0.9], "rot_deg": 20.0, "kind": "terracotta"},
			{"pos": [6.4, 3.0], "size": [5.2, 1.0], "rot_deg": 0.0, "kind": "terracotta"}
		],
		[{"id": "mango_1", "kind": "mango", "pos": [-6.6, 1.6], "mass": 1.2, "fragile_impulse": 999.0}],
		[{"id": "goal_1", "kind": "goal_zone", "pos": [6.8, 4.2], "size": [2.8, 2.0], "required_count": 1}],
		{"build_zones": [{"x": -6.5, "y": 2.0, "w": 5.0, "h": 4.2}], "unlocks_part": "umbrella"}
	))

	list.append(_make(
		7, "trans_05_flooded_street", "Flooded Monsoon Lane", "transportation", "monsoon_lane",
		"A monsoon downpour flooded the street! Cross the water channel despite gusting rain.",
		"Build a wide plastic-bottle pontoon boat with a fan, or bridge high above the water.",
		ChallengeModel.WIN_DELIVER_PAYLOAD,
		{"wooden_plank": 5, "bamboo_stick": 8, "plastic_bottle": 6, "old_fan": 2, "umbrella": 2, "cardboard_sheet": 3, "rope": 4, "bucket": 2},
		120, 72, 15.0, 34.0,
		[
			{"pos": [-8.0, 0.2], "size": [5.2, 1.2], "rot_deg": 0.0, "kind": "cobble"},
			{"pos": [-4.4, -0.25], "size": [3.2, 0.55], "rot_deg": -16.0, "kind": "cobble"},
			{"pos": [0.0, -2.1], "size": [11.0, 0.9], "rot_deg": 0.0, "kind": "bed"},
			{"pos": [4.4, -0.25], "size": [3.2, 0.55], "rot_deg": 16.0, "kind": "cobble"},
			{"pos": [8.0, 0.2], "size": [5.2, 1.2], "rot_deg": 0.0, "kind": "cobble"}
		],
		[{"id": "parcel_1", "kind": "parcel", "pos": [-6.2, 2.0], "mass": 1.2, "fragile_impulse": 999.0}],
		[{"id": "goal_1", "kind": "goal_zone", "pos": [7.8, 1.6], "size": [2.6, 2.0], "required_count": 1}],
		{
			"water_zones": [{"pos": [0.0, -0.75], "size": [10.4, 2.0]}],
			"wind_force": [-2.2, 0.0],
			"rain_enabled": true,
			"build_zones": [{"x": -1.0, "y": 2.6, "w": 17.0, "h": 6.8}],
			"unlocks_part": "pulley"
		}
	))

	list.append(_make(
		8, "trans_06_twin_mangoes", "Double Mango Harvest", "transportation", "village_ghat",
		"Deliver BOTH mangoes across the split river channels without losing either to the water.",
		"A wide bucket barge or twin-span bamboo bridge carries both payloads smoothly.",
		ChallengeModel.WIN_DELIVER_PAYLOAD,
		{"wooden_plank": 6, "bamboo_stick": 8, "plastic_bottle": 6, "bucket": 2, "old_fan": 2, "bicycle_wheel": 2, "small_motor": 1, "rope": 4},
		140, 88, 16.0, 36.0,
		[
			{"pos": [-8.0, 0.0], "size": [5.2, 1.2], "rot_deg": 0.0, "kind": "stone"},
			{"pos": [-4.6, -0.35], "size": [2.4, 0.50], "rot_deg": -16.0, "kind": "stone"},
			{"pos": [0.0, 0.0], "size": [2.4, 1.2], "rot_deg": 0.0, "kind": "stone"},
			{"pos": [4.6, -0.35], "size": [2.4, 0.50], "rot_deg": 16.0, "kind": "stone"},
			{"pos": [8.0, 0.0], "size": [5.2, 1.2], "rot_deg": 0.0, "kind": "stone"},
			{"pos": [0.0, -2.2], "size": [16.0, 0.9], "rot_deg": 0.0, "kind": "bed"}
		],
		[
			{"id": "mango_1", "kind": "mango", "pos": [-6.2, 1.8], "mass": 1.0, "fragile_impulse": 999.0},
			{"id": "mango_2", "kind": "mango", "pos": [-5.2, 1.8], "mass": 1.0, "fragile_impulse": 999.0}
		],
		[{"id": "goal_1", "kind": "goal_zone", "pos": [7.6, 1.4], "size": [3.2, 2.2], "required_count": 2}],
		{"water_zones": [{"pos": [-3.2, -0.9], "size": [4.0, 1.9]}, {"pos": [3.2, -0.9], "size": [4.0, 1.9]}], "build_zones": [{"x": 0.0, "y": 2.6, "w": 17.5, "h": 6.5}], "unlocks_part": "balloon"}
	))

	list.append(_make(
		9, "trans_07_egg_cliff_drop", "Terrace Egg Parachute", "transportation", "rooftop",
		"Lower the fragile egg safely from the high terrace down into the courtyard basket!",
		"Attach an umbrella canopy, festive balloons, or build a cushioned spring-and-chappal catcher below.",
		ChallengeModel.WIN_DELIVER_PAYLOAD,
		{"umbrella": 2, "balloon": 4, "rope": 4, "bamboo_stick": 4, "wooden_plank": 3, "slipper": 4, "spring": 3, "cardboard_sheet": 3, "bucket": 1},
		105, 58, 12.0, 28.0,
		[
			{"pos": [-6.0, 4.6], "size": [5.5, 0.9], "rot_deg": -8.0, "kind": "terracotta"},
			{"pos": [4.8, -0.4], "size": [9.5, 1.0], "rot_deg": 0.0, "kind": "terracotta"}
		],
		[{"id": "egg_1", "kind": "egg", "pos": [-6.5, 5.75], "mass": 0.75, "fragile_impulse": 9.0}],
		[{"id": "goal_1", "kind": "goal_zone", "pos": [4.8, 0.9], "size": [3.2, 2.0], "required_count": 1}],
		{"build_zones": [{"x": -0.5, "y": 3.5, "w": 16.0, "h": 8.0}]}
	))

	list.append(_make(
		10, "trans_08_windy_ferry", "Crosswind River Ferry", "transportation", "village_ghat",
		"Strong winds push backward over the ghat river. Power your mango vessel across!",
		"Pair buoyant bottles with an old fan or use the overhead anchor hooks for a pulley ropeway.",
		ChallengeModel.WIN_DELIVER_PAYLOAD,
		{"wooden_plank": 4, "bamboo_stick": 6, "plastic_bottle": 6, "old_fan": 3, "small_motor": 2, "pulley": 2, "rope": 4, "bucket": 2},
		125, 76, 15.0, 32.0,
		[
			{"pos": [-7.8, 0.0], "size": [6.0, 1.2], "rot_deg": 0.0, "kind": "stone"},
			{"pos": [-3.8, -0.35], "size": [3.2, 0.55], "rot_deg": -16.0, "kind": "stone"},
			{"pos": [0.0, -2.3], "size": [10.0, 1.0], "rot_deg": 0.0, "kind": "bed"},
			{"pos": [3.8, -0.35], "size": [3.2, 0.55], "rot_deg": 16.0, "kind": "stone"},
			{"pos": [7.8, 0.0], "size": [6.0, 1.2], "rot_deg": 0.0, "kind": "stone"}
		],
		[{"id": "mango_1", "kind": "mango", "pos": [-5.5, 1.8], "mass": 1.0, "fragile_impulse": 999.0}],
		[{"id": "goal_1", "kind": "goal_zone", "pos": [7.5, 1.5], "size": [2.8, 2.0], "required_count": 1}],
		{
			"water_zones": [{"pos": [0.0, -0.85], "size": [8.6, 2.1]}],
			"wind_force": [-4.5, 0.0],
			"anchors": [{"id": "anchor_left", "pos": [-5.2, 5.2], "label": "Ghat Pole"}, {"id": "anchor_right", "pos": [5.8, 5.2], "label": "Far Pole"}],
			"build_zones": [{"x": 0.0, "y": 2.8, "w": 16.5, "h": 6.8}]
		}
	))

	list.append(_make(
		11, "trans_09_rail_gap_courier", "Junction Courier Leap", "transportation", "railway_arch",
		"A broken viaduct leaves a 4.5m drop gap. Launch, bridge, or glide the fragile parcel across!",
		"Bridge with bamboo triangles, or use balloons + fan thrust to fly over the drop.",
		ChallengeModel.WIN_DELIVER_PAYLOAD,
		{"wooden_plank": 5, "bamboo_stick": 8, "bicycle_wheel": 4, "small_motor": 2, "old_fan": 2, "balloon": 3, "rubber_band": 3, "rope": 4},
		135, 82, 14.0, 32.0,
		[
			{"pos": [-7.0, 0.8], "size": [6.0, 1.0], "rot_deg": 0.0, "kind": "stone"},
			{"pos": [6.5, 0.4], "size": [6.5, 1.0], "rot_deg": 0.0, "kind": "stone"}
		],
		[{"id": "parcel_1", "kind": "parcel", "pos": [-6.2, 2.4], "mass": 1.1, "fragile_impulse": 14.0}],
		[{"id": "goal_1", "kind": "goal_zone", "pos": [7.2, 1.7], "size": [2.8, 2.0], "required_count": 1}],
		{"build_zones": [{"x": -0.5, "y": 3.0, "w": 16.5, "h": 7.0}]}
	))

	list.append(_make(
		12, "trans_10_grand_relay", "Bazaar Relay Run", "transportation", "science_fair",
		"Navigate an obstacle course: rolling ramp into a water basin and up to the prize stage!",
		"Combine wheels + plastic bottles so your vehicle rolls on land and floats across the basin.",
		ChallengeModel.WIN_DELIVER_PAYLOAD,
		{"wooden_plank": 5, "bamboo_stick": 6, "plastic_bottle": 4, "bicycle_wheel": 4, "small_motor": 2, "old_fan": 2, "bucket": 1, "slipper": 2},
		145, 90, 18.0, 38.0,
		[
			{"pos": [-7.8, 0.8], "size": [5.5, 1.0], "rot_deg": -6.0, "kind": "wood"},
			{"pos": [0.0, -2.0], "size": [7.0, 0.9], "rot_deg": 0.0, "kind": "bed"},
			{"pos": [6.8, 0.2], "size": [6.8, 1.0], "rot_deg": 6.0, "kind": "wood"}
		],
		[{"id": "mango_1", "kind": "mango", "pos": [-7.0, 2.4], "mass": 1.0, "fragile_impulse": 999.0}],
		[{"id": "goal_1", "kind": "goal_zone", "pos": [7.8, 1.8], "size": [2.8, 2.2], "required_count": 1}],
		{"water_zones": [{"pos": [-0.4, -0.75], "size": [6.2, 1.8]}], "build_zones": [{"x": -5.5, "y": 2.8, "w": 6.5, "h": 5.0}]}
	))

	# ==================== CONSTRUCTION (10) ====================
	list.append(_make(
		13, "const_01_bamboo_span", "Ghat Bamboo Bridge", "construction", "village_ghat",
		"Build a sturdy bridge across the 7m gorge so the heavy mango rolls safely across!",
		"Triangulate bamboo trusses or suspend planks from the bridge pylons using rope.",
		ChallengeModel.WIN_BRIDGE_CROSS,
		{"wooden_plank": 6, "bamboo_stick": 10, "rope": 6, "hinge": 4},
		140, 84, 12.0, 28.0,
		[
			{"pos": [-7.6, 1.0], "size": [6.2, 1.2], "rot_deg": -8.0, "kind": "stone"},
			{"pos": [7.6, 0.2], "size": [6.2, 1.2], "rot_deg": 0.0, "kind": "stone"}
		],
		[{"id": "cart_1", "kind": "mango", "pos": [-8.2, 2.4], "mass": 2.4, "fragile_impulse": 999.0}],
		[{"id": "goal_1", "kind": "goal_zone", "pos": [7.8, 1.6], "size": [3.0, 2.0], "required_count": 1}],
		{
			"anchors": [
				{"id": "anchor_l_base", "pos": [-4.7, 1.2], "label": "Left Pier"},
				{"id": "anchor_r_base", "pos": [4.7, 0.7], "label": "Right Pier"},
				{"id": "anchor_l_top", "pos": [-4.7, 4.4], "label": "Left Pylon"},
				{"id": "anchor_r_top", "pos": [4.7, 4.4], "label": "Right Pylon"}
			],
			"build_zones": [{"x": 0.0, "y": 2.4, "w": 11.5, "h": 6.0}]
		}
	))

	list.append(_make(
		14, "const_02_slope_climber", "Terrace Ramp Climber", "construction", "rooftop",
		"Construct a self-powered climbing vehicle to conquer the 28-degree rooftop slope!",
		"Use high-grip bicycle wheels, a strong motor, and a rubber chappal tail-stop to prevent flip-overs.",
		ChallengeModel.WIN_DELIVER_PAYLOAD,
		{"wooden_plank": 3, "bamboo_stick": 6, "bicycle_wheel": 4, "small_motor": 3, "slipper": 3, "old_fan": 2, "hinge": 2},
		125, 76, 12.0, 28.0,
		[
			{"pos": [-7.0, -0.8], "size": [5.5, 1.0], "rot_deg": 0.0, "kind": "terracotta"},
			{"pos": [0.0, 1.7], "size": [10.5, 0.9], "rot_deg": 28.0, "kind": "terracotta"},
			{"pos": [6.8, 4.2], "size": [5.0, 1.0], "rot_deg": 0.0, "kind": "terracotta"}
		],
		[{"id": "parcel_1", "kind": "parcel", "pos": [-6.5, 1.3], "mass": 1.1, "fragile_impulse": 999.0}],
		[{"id": "goal_1", "kind": "goal_zone", "pos": [7.0, 5.4], "size": [2.8, 2.0], "required_count": 1}],
		{"build_zones": [{"x": -6.5, "y": 1.8, "w": 5.0, "h": 4.2}]}
	))

	list.append(_make(
		15, "const_03_wind_tower", "Monsoon Watchtower", "construction", "monsoon_lane",
		"Raise the beacon mango above the 5.2m roof marker and hold it steady through 5 seconds of monsoon gusts!",
		"Wide braced legs and diagonal bamboo ties resist lateral wind toppling.",
		ChallengeModel.WIN_HEIGHT_HOLD,
		{"wooden_plank": 5, "bamboo_stick": 12, "rope": 6, "slipper": 4, "bucket": 1, "balloon": 2},
		135, 82, 9.0, 22.0,
		[
			{"pos": [0.0, -0.5], "size": [18.0, 1.0], "rot_deg": 0.0, "kind": "cobble"}
		],
		[{"id": "beacon_1", "kind": "mango", "pos": [0.0, 5.6], "mass": 0.9, "fragile_impulse": 999.0}],
		[{"id": "height_line", "kind": "height_hold", "min_y": 5.0, "hold_seconds": 4.5, "pos": [0.0, 5.0], "size": [12.0, 0.3]}],
		{"wind_force": [5.2, 0.0], "wind_gust": true, "rain_enabled": true, "build_zones": [{"x": 0.0, "y": 3.2, "w": 11.0, "h": 6.8}]}
	))

	list.append(_make(
		16, "const_04_floating_platform", "Steady Ghat Raft", "construction", "village_ghat",
		"Build a floating platform that keeps BOTH heavy crates dry above water for 5 seconds!",
		"Spread plastic bottles evenly beneath a wooden deck so the raft doesn't capsize.",
		ChallengeModel.WIN_HEIGHT_HOLD,
		{"wooden_plank": 4, "bamboo_stick": 8, "plastic_bottle": 8, "bucket": 2, "rope": 4},
		120, 74, 8.0, 22.0,
		[
			{"pos": [-8.2, 0.5], "size": [3.5, 1.5], "rot_deg": 0.0, "kind": "stone"},
			{"pos": [0.0, -2.5], "size": [14.0, 1.0], "rot_deg": 0.0, "kind": "bed"},
			{"pos": [8.2, 0.5], "size": [3.5, 1.5], "rot_deg": 0.0, "kind": "stone"}
		],
		[
			{"id": "crate_1", "kind": "heavy_crate", "pos": [-1.2, 2.0], "mass": 1.6, "fragile_impulse": 999.0},
			{"id": "crate_2", "kind": "heavy_crate", "pos": [1.2, 2.0], "mass": 1.6, "fragile_impulse": 999.0}
		],
		[{"id": "dry_hold", "kind": "height_hold", "min_y": -0.2, "hold_seconds": 4.5, "pos": [0.0, -0.2], "size": [12.0, 0.3]}],
		{"water_zones": [{"pos": [0.0, -0.9], "size": [12.4, 2.4]}], "build_zones": [{"x": 0.0, "y": 1.4, "w": 11.0, "h": 4.5}]}
	))

	list.append(_make(
		17, "const_05_suspension_rope", "Jhula Suspension Bridge", "construction", "railway_arch",
		"Span an 8.5m ravine without center pillars! Hang a rope-and-plank jhula bridge from the upper arch hooks.",
		"Connect ropes from the left & right arch anchors down to linked wooden deck planks.",
		ChallengeModel.WIN_BRIDGE_CROSS,
		{"wooden_plank": 5, "bamboo_stick": 6, "rope": 10, "hinge": 4},
		140, 88, 12.0, 28.0,
		[
			{"pos": [-8.0, 1.0], "size": [5.5, 1.2], "rot_deg": -9.0, "kind": "stone"},
			{"pos": [8.0, 0.5], "size": [5.5, 1.2], "rot_deg": 0.0, "kind": "stone"}
		],
		[{"id": "parcel_1", "kind": "mango", "pos": [-8.2, 2.3], "mass": 2.0, "fragile_impulse": 999.0}],
		[{"id": "goal_1", "kind": "goal_zone", "pos": [8.0, 1.9], "size": [2.8, 2.0], "required_count": 1}],
		{
			"anchors": [
				{"id": "anchor_l_top", "pos": [-5.0, 5.4], "label": "West Arch"},
				{"id": "anchor_r_top", "pos": [5.0, 5.4], "label": "East Arch"},
				{"id": "anchor_l_deck", "pos": [-5.2, 1.3], "label": "West Deck"},
				{"id": "anchor_r_deck", "pos": [5.2, 1.0], "label": "East Deck"}
			],
			"build_zones": [{"x": 0.0, "y": 2.8, "w": 11.5, "h": 6.5}]
		}
	))

	list.append(_make(
		18, "const_06_cantilever_balcony", "Rooftop Overhang", "construction", "rooftop",
		"Anchor a cantilevered walkway off the left rooftop edge to carry the mango across without touching the right side first.",
		"Use a heavy counterweight or rope tie-back to the rooftop chimney hook!",
		ChallengeModel.WIN_DELIVER_PAYLOAD,
		{"wooden_plank": 5, "bamboo_stick": 8, "rope": 6, "bucket": 2, "slipper": 2},
		125, 76, 12.0, 28.0,
		[
			{"pos": [-6.5, 1.2], "size": [7.0, 1.2], "rot_deg": -4.0, "kind": "terracotta"},
			{"pos": [6.8, 0.4], "size": [4.6, 1.2], "rot_deg": 0.0, "kind": "terracotta"}
		],
		[{"id": "mango_1", "kind": "mango", "pos": [-7.5, 2.6], "mass": 1.0, "fragile_impulse": 999.0}],
		[{"id": "goal_1", "kind": "goal_zone", "pos": [6.8, 1.8], "size": [2.8, 2.0], "required_count": 1}],
		{"anchors": [{"id": "anchor_chimney", "pos": [-6.2, 4.4], "label": "Chimney Pin"}], "build_zones": [{"x": -1.5, "y": 2.5, "w": 14.0, "h": 6.0}]}
	))

	list.append(_make(
		19, "const_07_arch_support", "Masonry Arch Challenge", "construction", "railway_arch",
		"Catch and hold the heavy parcel above the pit floor using a tight budget of bamboo and rope.",
		"A classic A-frame truss directs load cleanly into the stone ledges.",
		ChallengeModel.WIN_HEIGHT_HOLD,
		{"bamboo_stick": 10, "wooden_plank": 3, "rope": 6, "spring": 2},
		105, 68, 8.0, 20.0,
		[
			{"pos": [-6.2, 0.0], "size": [5.0, 1.4], "rot_deg": 0.0, "kind": "stone"},
			{"pos": [6.2, 0.0], "size": [5.0, 1.4], "rot_deg": 0.0, "kind": "stone"}
		],
		[{"id": "crate_1", "kind": "heavy_crate", "pos": [0.0, 4.5], "mass": 2.8, "fragile_impulse": 999.0}],
		[{"id": "hold_1", "kind": "height_hold", "min_y": 0.6, "hold_seconds": 4.0, "pos": [0.0, 0.6], "size": [10.0, 0.3]}],
		{"anchors": [{"id": "anchor_l", "pos": [-3.8, 0.6], "label": "West Ledge"}, {"id": "anchor_r", "pos": [3.8, 0.6], "label": "East Ledge"}], "build_zones": [{"x": 0.0, "y": 2.2, "w": 9.0, "h": 4.2}]}
	))

	list.append(_make(
		20, "const_08_tall_beacon", "Science Fair Sky-Spire", "construction", "science_fair",
		"Lift and hold the glowing mango trophy above y = 6.0m with a strict budget under mild table-fan breeze.",
		"Combine a slim braced tripod with one balloon or rope guy-wires!",
		ChallengeModel.WIN_HEIGHT_HOLD,
		{"bamboo_stick": 10, "wooden_plank": 2, "rope": 6, "balloon": 2, "cardboard_sheet": 2},
		100, 64, 9.0, 20.0,
		[{"pos": [0.0, -0.5], "size": [16.0, 1.0], "rot_deg": 0.0, "kind": "wood"}],
		[{"id": "mango_1", "kind": "mango", "pos": [0.0, 6.4], "mass": 0.7, "fragile_impulse": 999.0}],
		[{"id": "height_line", "kind": "height_hold", "min_y": 5.8, "hold_seconds": 4.0, "pos": [0.0, 5.8], "size": [10.0, 0.3]}],
		{"wind_force": [2.8, 0.0], "build_zones": [{"x": 0.0, "y": 3.4, "w": 9.0, "h": 7.4}]}
	))

	list.append(_make(
		21, "const_09_aquatic_dock", "Floating Tea Stall", "construction", "village_ghat",
		"Keep a fragile egg AND a heavy parcel balanced together on water for 5 seconds!",
		"Wide bottle outriggers keep the dock stable; slippers prevent sliding.",
		ChallengeModel.WIN_HEIGHT_HOLD,
		{"wooden_plank": 4, "bamboo_stick": 6, "plastic_bottle": 8, "slipper": 3, "bucket": 2, "rope": 4},
		135, 86, 8.0, 22.0,
		[
			{"pos": [-8.5, 0.5], "size": [3.0, 1.4], "rot_deg": 0.0, "kind": "stone"},
			{"pos": [0.0, -2.5], "size": [15.0, 1.0], "rot_deg": 0.0, "kind": "bed"},
			{"pos": [8.5, 0.5], "size": [3.0, 1.4], "rot_deg": 0.0, "kind": "stone"}
		],
		[
			{"id": "egg_1", "kind": "egg", "pos": [-1.0, 2.0], "mass": 0.75, "fragile_impulse": 10.5},
			{"id": "parcel_1", "kind": "parcel", "pos": [1.0, 2.0], "mass": 1.3, "fragile_impulse": 999.0}
		],
		[{"id": "hold_1", "kind": "height_hold", "min_y": -0.25, "hold_seconds": 4.5, "pos": [0.0, -0.25], "size": [12.0, 0.3]}],
		{"water_zones": [{"pos": [0.0, -0.9], "size": [13.5, 2.4]}], "wind_force": [1.6, 0.0], "build_zones": [{"x": 0.0, "y": 1.5, "w": 11.5, "h": 4.2}]}
	))

	list.append(_make(
		22, "const_10_monsoon_overpass", "Flood Bypass Bridge", "construction", "monsoon_lane",
		"Span across flooded road spikes so the parcel cart crosses completely dry above y = 1.0m.",
		"Build an arched bridge anchored on both banks, or motorize an elevated zipline shuttle.",
		ChallengeModel.WIN_BRIDGE_CROSS,
		{"wooden_plank": 6, "bamboo_stick": 10, "rope": 8, "pulley": 2, "bicycle_wheel": 2, "small_motor": 1},
		155, 96, 14.0, 32.0,
		[
			{"pos": [-7.5, 1.2], "size": [5.5, 1.2], "rot_deg": -12.0, "kind": "cobble"},
			{"pos": [0.0, -2.0], "size": [11.0, 0.9], "rot_deg": 0.0, "kind": "bed"},
			{"pos": [7.5, 0.6], "size": [5.5, 1.2], "rot_deg": 0.0, "kind": "cobble"}
		],
		[{"id": "parcel_1", "kind": "mango", "pos": [-7.8, 2.5], "mass": 1.8, "fragile_impulse": 999.0}],
		[{"id": "goal_1", "kind": "goal_zone", "pos": [7.8, 2.0], "size": [2.8, 2.0], "required_count": 1}],
		{
			"water_zones": [{"pos": [0.0, -0.8], "size": [9.4, 1.8]}],
			"hazards": [{"kind": "spikes", "pos": [0.0, -1.2], "size": [7.5, 0.6]}],
			"anchors": [{"id": "anchor_l", "pos": [-4.8, 4.6], "label": "Lamp Post"}, {"id": "anchor_r", "pos": [4.8, 4.6], "label": "Pole Hook"}],
			"rain_enabled": true,
			"build_zones": [{"x": 0.0, "y": 2.8, "w": 12.5, "h": 6.0}]
		}
	))

	# ==================== MECHANICAL INVENTION (10) ====================
	list.append(_make(
		23, "mech_01_catapult_target", "Mango Catapult", "mechanical", "rooftop",
		"Launch the mango over the central courtyard wall into the rooftop target basket!",
		"Build a hinged bamboo lever powered by stretched rubber bands, coil springs, or a spinning motor arm!",
		ChallengeModel.WIN_DELIVER_PAYLOAD,
		{"wooden_plank": 4, "bamboo_stick": 6, "hinge": 3, "rubber_band": 4, "spring": 3, "bucket": 2, "slipper": 2, "small_motor": 1},
		125, 72, 9.0, 25.0,
		[
			{"pos": [-5.5, 0.0], "size": [8.5, 1.0], "rot_deg": 0.0, "kind": "terracotta"},
			{"pos": [0.5, 1.25], "size": [0.9, 2.5], "rot_deg": 0.0, "kind": "terracotta"},
			{"pos": [6.5, 0.0], "size": [7.0, 1.0], "rot_deg": 0.0, "kind": "terracotta"}
		],
		[{"id": "mango_1", "kind": "mango", "pos": [-4.8, 2.2], "mass": 0.9, "fragile_impulse": 999.0}],
		[{"id": "goal_1", "kind": "goal_zone", "pos": [4.8, 1.6], "size": [4.2, 2.4], "required_count": 1}],
		{"anchors": [{"id": "anchor_pivot", "pos": [-5.2, 1.4], "label": "Anchor Pin"}], "build_zones": [{"x": -5.2, "y": 2.6, "w": 6.5, "h": 4.8}]}
	))

	list.append(_make(
		24, "mech_02_water_transfer", "Rooftop Water Transfer", "mechanical", "rooftop",
		"Transfer at least 5 water droplets from the left source tank over the wall into the garden barrel!",
		"Use a motorized bucket scoop on a hinged boom, a pulley hoist, or a tipping bamboo trough.",
		ChallengeModel.WIN_WATER_TRANSFER,
		{"bucket": 3, "bamboo_stick": 8, "wooden_plank": 4, "hinge": 3, "pulley": 2, "rope": 5, "small_motor": 2, "old_fan": 2},
		140, 86, 16.0, 35.0,
		[
			{"pos": [-5.5, 0.0], "size": [8.0, 1.0], "rot_deg": 0.0, "kind": "terracotta"},
			{"pos": [0.0, 1.6], "size": [0.8, 3.2], "rot_deg": 0.0, "kind": "terracotta"},
			{"pos": [5.5, 0.0], "size": [8.0, 1.0], "rot_deg": 0.0, "kind": "terracotta"}
		],
		[
			{"id": "drop_1", "kind": "water_drop", "pos": [-4.6, 2.2], "mass": 0.35, "fragile_impulse": 999.0},
			{"id": "drop_2", "kind": "water_drop", "pos": [-4.3, 2.4], "mass": 0.35, "fragile_impulse": 999.0},
			{"id": "drop_3", "kind": "water_drop", "pos": [-4.0, 2.2], "mass": 0.35, "fragile_impulse": 999.0},
			{"id": "drop_4", "kind": "water_drop", "pos": [-4.5, 2.7], "mass": 0.35, "fragile_impulse": 999.0},
			{"id": "drop_5", "kind": "water_drop", "pos": [-4.1, 2.7], "mass": 0.35, "fragile_impulse": 999.0},
			{"id": "drop_6", "kind": "water_drop", "pos": [-3.8, 2.5], "mass": 0.35, "fragile_impulse": 999.0},
			{"id": "drop_7", "kind": "water_drop", "pos": [-4.4, 3.0], "mass": 0.35, "fragile_impulse": 999.0},
			{"id": "drop_8", "kind": "water_drop", "pos": [-3.9, 3.0], "mass": 0.35, "fragile_impulse": 999.0}
		],
		[{"id": "water_tank", "kind": "goal_zone", "pos": [5.5, 1.4], "size": [3.4, 2.4], "required_count": 5}],
		{"anchors": [{"id": "anchor_crane", "pos": [0.0, 5.2], "label": "Overhead Beam"}], "build_zones": [{"x": 0.0, "y": 2.8, "w": 13.0, "h": 6.0}]}
	))

	list.append(_make(
		25, "mech_03_heavy_lift", "Well Pulley Hoist", "mechanical", "village_ghat",
		"Hoist the heavy brass crate up into the elevated platform zone (y >= 4.2m) and keep it lifted!",
		"Rig a pulley & rope with a motorized winch, heavy counterweight bucket, or multiple balloons!",
		ChallengeModel.WIN_LIFT_HEIGHT,
		{"pulley": 3, "rope": 6, "small_motor": 2, "bucket": 2, "bamboo_stick": 6, "wooden_plank": 3, "balloon": 4, "hinge": 2},
		135, 82, 12.0, 28.0,
		[
			{"pos": [0.0, -0.5], "size": [16.0, 1.0], "rot_deg": 0.0, "kind": "stone"}
		],
		[{"id": "heavy_1", "kind": "heavy_crate", "pos": [-2.0, 0.9], "mass": 3.2, "fragile_impulse": 999.0}],
		[{"id": "lift_zone", "kind": "height_hold", "min_y": 4.2, "hold_seconds": 2.5, "pos": [-2.0, 4.2], "size": [10.0, 0.3]}],
		{"anchors": [{"id": "anchor_well_top", "pos": [-2.0, 6.2], "label": "Well Beam"}, {"id": "anchor_side", "pos": [3.2, 5.8], "label": "Side Hook"}], "build_zones": [{"x": 0.5, "y": 3.4, "w": 12.0, "h": 6.5}]}
	))

	list.append(_make(
		26, "mech_04_chain_reaction", "Science Fair Rube Machine", "mechanical", "science_fair",
		"Trigger Switch A and then Switch B in a joyful chain reaction across the exhibition table!",
		"Roll a mango/weight onto Switch A to tip a hinged lever or fan-launch a wheel into Switch B.",
		ChallengeModel.WIN_CHAIN_REACTION,
		{"wooden_plank": 5, "bamboo_stick": 6, "hinge": 3, "bicycle_wheel": 3, "spring": 3, "rubber_band": 3, "old_fan": 2, "rope": 4},
		135, 82, 14.0, 30.0,
		[
			{"pos": [-6.5, 2.4], "size": [4.5, 0.8], "rot_deg": -10.0, "kind": "wood"},
			{"pos": [0.0, 0.4], "size": [14.0, 0.9], "rot_deg": 0.0, "kind": "wood"},
			{"pos": [6.5, 1.8], "size": [4.0, 0.8], "rot_deg": 0.0, "kind": "wood"}
		],
		[{"id": "ball_1", "kind": "mango", "pos": [-7.4, 3.6], "mass": 1.4, "fragile_impulse": 999.0}],
		[
			{"id": "sw_a", "kind": "switch_a", "pos": [-1.8, 1.4], "size": [1.5, 1.2]},
			{"id": "sw_b", "kind": "switch_b", "pos": [6.5, 2.7], "size": [1.6, 1.3]}
		],
		{"build_zones": [{"x": 0.0, "y": 2.6, "w": 15.0, "h": 5.8}]}
	))

	list.append(_make(
		27, "mech_05_fan_glider", "Kite Terrace Glider", "mechanical", "rooftop",
		"Fly the parcel over the open sky gap using cardboard wings, balloons, and old table-fan thrust!",
		"Balance balloon lift against payload weight and aim a powered fan forward.",
		ChallengeModel.WIN_DELIVER_PAYLOAD,
		{"cardboard_sheet": 4, "bamboo_stick": 5, "old_fan": 3, "balloon": 4, "umbrella": 2, "rope": 4, "bucket": 1},
		125, 74, 13.0, 30.0,
		[
			{"pos": [-7.2, 2.2], "size": [4.8, 0.9], "rot_deg": 0.0, "kind": "terracotta"},
			{"pos": [7.2, 1.2], "size": [5.2, 1.0], "rot_deg": 0.0, "kind": "terracotta"}
		],
		[{"id": "parcel_1", "kind": "parcel", "pos": [-6.8, 3.5], "mass": 0.95, "fragile_impulse": 999.0}],
		[{"id": "goal_1", "kind": "goal_zone", "pos": [7.4, 2.5], "size": [3.0, 2.4], "required_count": 1}],
		{"build_zones": [{"x": -6.5, "y": 3.8, "w": 5.0, "h": 4.2}]}
	))

	list.append(_make(
		28, "mech_06_seesaw_launcher", "Chappal Seesaw Toss", "mechanical", "science_fair",
		"Use the dropping heavy weight on one end of a plank seesaw to catapult the mango onto the high shelf!",
		"Place a hinge pivot under a plank; put the mango on the right tip and let the falling crate strike the left!",
		ChallengeModel.WIN_DELIVER_PAYLOAD,
		{"wooden_plank": 4, "bamboo_stick": 4, "hinge": 3, "slipper": 3, "spring": 2, "rubber_band": 2, "bucket": 1},
		105, 58, 9.0, 22.0,
		[
			{"pos": [-2.5, 0.0], "size": [10.0, 1.0], "rot_deg": 0.0, "kind": "wood"},
			{"pos": [6.5, 3.6], "size": [4.8, 0.9], "rot_deg": 0.0, "kind": "wood"}
		],
		[
			{"id": "mango_1", "kind": "mango", "pos": [-0.5, 1.6], "mass": 0.8, "fragile_impulse": 999.0},
			{"id": "drop_wt", "kind": "heavy_crate", "pos": [-4.4, 5.2], "mass": 3.4, "fragile_impulse": 999.0}
		],
		[{"id": "goal_1", "kind": "goal_zone", "pos": [6.6, 4.9], "size": [3.0, 2.2], "required_count": 1}],
		{"anchors": [{"id": "anchor_fulcrum", "pos": [-2.5, 1.1], "label": "Fulcrum Pin"}], "build_zones": [{"x": -2.4, "y": 2.0, "w": 6.5, "h": 3.8}]}
	))

	list.append(_make(
		29, "mech_07_water_wheel", "Canal Bucket Lift", "mechanical", "village_ghat",
		"Scoop water droplets from the low canal basin up into the high irrigation channel!",
		"Spin a motorized bucket wheel or lift buckets with a pulley + balloon counterbalance.",
		ChallengeModel.WIN_WATER_TRANSFER,
		{"bucket": 4, "wooden_plank": 4, "bamboo_stick": 6, "small_motor": 2, "hinge": 3, "pulley": 2, "rope": 4},
		140, 88, 16.0, 35.0,
		[
			{"pos": [-4.5, -0.5], "size": [7.5, 1.0], "rot_deg": 0.0, "kind": "stone"},
			{"pos": [5.5, 2.4], "size": [7.0, 0.9], "rot_deg": 0.0, "kind": "stone"}
		],
		[
			{"id": "drop_1", "kind": "water_drop", "pos": [-3.6, 1.2], "mass": 0.35, "fragile_impulse": 999.0},
			{"id": "drop_2", "kind": "water_drop", "pos": [-3.3, 1.5], "mass": 0.35, "fragile_impulse": 999.0},
			{"id": "drop_3", "kind": "water_drop", "pos": [-3.0, 1.2], "mass": 0.35, "fragile_impulse": 999.0},
			{"id": "drop_4", "kind": "water_drop", "pos": [-3.5, 1.8], "mass": 0.35, "fragile_impulse": 999.0},
			{"id": "drop_5", "kind": "water_drop", "pos": [-3.1, 1.8], "mass": 0.35, "fragile_impulse": 999.0},
			{"id": "drop_6", "kind": "water_drop", "pos": [-2.8, 1.5], "mass": 0.35, "fragile_impulse": 999.0}
		],
		[{"id": "canal_goal", "kind": "goal_zone", "pos": [5.3, 3.8], "size": [4.2, 2.2], "required_count": 4}],
		{"anchors": [{"id": "anchor_wheel", "pos": [0.2, 2.6], "label": "Canal Axle"}], "build_zones": [{"x": 0.0, "y": 2.4, "w": 11.5, "h": 5.8}]}
	))

	list.append(_make(
		30, "mech_08_twin_switch", "Dual Bell Circuit", "mechanical", "railway_arch",
		"Ring BOTH station bells (Switch A on the left, Switch B on the right) from one contraption!",
		"Split a central drop using two opposite levers, a fan + cart combo, or mirrored springs.",
		ChallengeModel.WIN_CHAIN_REACTION,
		{"wooden_plank": 4, "bamboo_stick": 8, "hinge": 3, "bicycle_wheel": 3, "small_motor": 2, "old_fan": 2, "spring": 3, "rubber_band": 3},
		140, 86, 14.0, 30.0,
		[
			{"pos": [0.0, 0.0], "size": [18.0, 1.0], "rot_deg": 0.0, "kind": "stone"}
		],
		[
			{"id": "ball_l", "kind": "mango", "pos": [-0.8, 3.2], "mass": 1.1, "fragile_impulse": 999.0},
			{"id": "ball_r", "kind": "mango", "pos": [0.8, 3.2], "mass": 1.1, "fragile_impulse": 999.0}
		],
		[
			{"id": "sw_a", "kind": "switch_a", "pos": [-6.8, 1.2], "size": [1.8, 1.4]},
			{"id": "sw_b", "kind": "switch_b", "pos": [6.8, 1.2], "size": [1.8, 1.4]}
		],
		{"build_zones": [{"x": 0.0, "y": 2.4, "w": 13.0, "h": 5.2}]}
	))

	list.append(_make(
		31, "mech_09_crane_swing", "Bazaar Swing Crane", "mechanical", "science_fair",
		"Pick up the heavy parcel from the left pit and swing or shuttle it over to the right dock.",
		"Build a tall jib crane suspended from the central overhead hook, or a motorized overhead trolley.",
		ChallengeModel.WIN_DELIVER_PAYLOAD,
		{"bamboo_stick": 8, "wooden_plank": 4, "pulley": 3, "rope": 6, "small_motor": 2, "hinge": 3, "bucket": 2, "old_fan": 2},
		145, 92, 16.0, 34.0,
		[
			{"pos": [-6.0, -0.5], "size": [5.5, 1.0], "rot_deg": 0.0, "kind": "wood"},
			{"pos": [0.0, 1.2], "size": [1.2, 3.2], "rot_deg": 0.0, "kind": "wood"},
			{"pos": [6.2, 0.2], "size": [5.5, 1.0], "rot_deg": 0.0, "kind": "wood"}
		],
		[{"id": "parcel_1", "kind": "heavy_crate", "pos": [-4.6, 1.1], "mass": 2.2, "fragile_impulse": 999.0}],
		[{"id": "goal_1", "kind": "goal_zone", "pos": [6.4, 1.5], "size": [2.8, 2.0], "required_count": 1}],
		{"anchors": [{"id": "anchor_gantry", "pos": [0.0, 4.9], "label": "Gantry Hook"}], "build_zones": [{"x": 0.0, "y": 3.0, "w": 14.0, "h": 6.4}]}
	))

	list.append(_make(
		32, "mech_10_trebuchet", "Grand Exhibition Trebuchet", "mechanical", "science_fair",
		"Hurl the mango 11 meters across the exhibition hall and over a towering divider wall!",
		"Combine a long hinged throwing arm, counterweight bucket/crate, and rubber-band snap!",
		ChallengeModel.WIN_DELIVER_PAYLOAD,
		{"bamboo_stick": 8, "wooden_plank": 4, "hinge": 3, "rubber_band": 4, "spring": 3, "rope": 4, "bucket": 2, "slipper": 2},
		145, 90, 11.0, 26.0,
		[
			{"pos": [-6.8, 0.0], "size": [7.0, 1.0], "rot_deg": 0.0, "kind": "wood"},
			{"pos": [0.0, 2.5], "size": [0.9, 5.0], "rot_deg": 0.0, "kind": "wood"},
			{"pos": [7.5, 0.0], "size": [6.5, 1.0], "rot_deg": 0.0, "kind": "wood"}
		],
		[
			{"id": "mango_1", "kind": "mango", "pos": [-5.8, 2.2], "mass": 0.85, "fragile_impulse": 999.0},
			{"id": "cw_1", "kind": "heavy_crate", "pos": [-8.2, 4.4], "mass": 3.5, "fragile_impulse": 999.0}
		],
		[{"id": "goal_1", "kind": "goal_zone", "pos": [7.8, 1.5], "size": [3.2, 2.4], "required_count": 1}],
		{"anchors": [{"id": "anchor_pivot", "pos": [-6.8, 2.2], "label": "Trebuchet Axle"}], "build_zones": [{"x": -6.5, "y": 2.8, "w": 6.5, "h": 5.2}]}
	))

	# ==================== SURVIVAL (10) ====================
	list.append(_make(
		33, "surv_01_debris_shelter", "Hailstorm Canopy", "survival", "monsoon_lane",
		"Protect the fragile egg for 6 seconds from falling rooftop tiles and hailstones!",
		"Build an angled A-frame roof of wooden planks, umbrellas, and rubber chappal cushions over the egg.",
		ChallengeModel.WIN_SURVIVE_DURATION,
		{"wooden_plank": 4, "bamboo_stick": 8, "umbrella": 3, "slipper": 3, "spring": 2, "rope": 4},
		115, 68, 7.0, 16.0,
		[{"pos": [0.0, -0.5], "size": [16.0, 1.0], "rot_deg": 0.0, "kind": "cobble"}],
		[{"id": "egg_1", "kind": "egg", "pos": [0.0, 0.7], "mass": 0.75, "fragile_impulse": 8.5}],
		[{"id": "survive_1", "kind": "survive_duration", "duration_s": 6.0, "pos": [0.0, 1.2], "size": [6.0, 2.5]}],
		{
			"rain_enabled": true,
			"hazards": [{"kind": "debris_spawner", "pos": [0.0, 7.5], "width": 5.2, "interval_s": 0.65, "mass": 1.1}],
			"build_zones": [{"x": 0.0, "y": 2.4, "w": 8.5, "h": 4.8}]
		}
	))

	list.append(_make(
		34, "surv_02_monsoon_gust", "Cyclone Terrace Hold", "survival", "rooftop",
		"Keep the fragile egg inside the rooftop safety circle during 6 seconds of fierce oscillating gusts!",
		"Anchor down a protective cradle with slippers, heavy planks, and side braces.",
		ChallengeModel.WIN_SURVIVE_DURATION,
		{"wooden_plank": 4, "bamboo_stick": 6, "slipper": 4, "bucket": 2, "rope": 5, "hinge": 2},
		110, 66, 7.0, 16.0,
		[{"pos": [0.0, -0.5], "size": [14.0, 1.0], "rot_deg": 0.0, "kind": "terracotta"}],
		[{"id": "egg_1", "kind": "egg", "pos": [0.0, 0.8], "mass": 0.75, "fragile_impulse": 8.5}],
		[{"id": "survive_1", "kind": "survive_duration", "duration_s": 6.0, "pos": [0.0, 1.2], "size": [5.5, 2.8]}],
		{
			"wind_force": [6.8, 0.0],
			"wind_gust": true,
			"rain_enabled": true,
			"anchors": [{"id": "anchor_l", "pos": [-3.2, 0.2], "label": "Left Bolt"}, {"id": "anchor_r", "pos": [3.2, 0.2], "label": "Right Bolt"}],
			"build_zones": [{"x": 0.0, "y": 2.0, "w": 8.0, "h": 4.0}]
		}
	))

	list.append(_make(
		35, "surv_03_spike_gauntlet", "Thorny Track Survival", "survival", "railway_arch",
		"Cross the thorn-lined railway track without popping balloons or shattering your fragile parcel!",
		"Raise the chassis on tall wheels, protect the bottom with slippers/planks, and outrun overhead pebbles.",
		ChallengeModel.WIN_DELIVER_PAYLOAD,
		{"wooden_plank": 4, "bamboo_stick": 6, "bicycle_wheel": 4, "small_motor": 2, "slipper": 4, "umbrella": 2, "balloon": 2},
		135, 82, 13.0, 28.0,
		[{"pos": [0.0, -0.5], "size": [20.0, 1.0], "rot_deg": 0.0, "kind": "stone"}],
		[{"id": "egg_1", "kind": "egg", "pos": [-7.0, 2.0], "mass": 0.85, "fragile_impulse": 10.5}],
		[{"id": "goal_1", "kind": "goal_zone", "pos": [7.5, 1.2], "size": [2.8, 2.2], "required_count": 1}],
		{
			"hazards": [
				{"kind": "spikes", "pos": [-1.2, 0.2], "size": [2.4, 0.5]},
				{"kind": "spikes", "pos": [3.2, 0.2], "size": [2.4, 0.5]},
				{"kind": "debris_spawner", "pos": [1.0, 7.2], "width": 6.0, "interval_s": 0.9, "mass": 0.8}
			],
			"build_zones": [{"x": -6.8, "y": 2.2, "w": 5.0, "h": 4.2}]
		}
	))

	list.append(_make(
		36, "surv_04_balance_beam", "Tightrope Balance", "survival", "village_ghat",
		"Keep the structure and BOTH mangoes balanced atop a narrow central pillar for 5.5 seconds!",
		"Lower the center of gravity with counterweighted hanging buckets or wide bamboo outriggers.",
		ChallengeModel.WIN_SURVIVE_DURATION,
		{"wooden_plank": 4, "bamboo_stick": 8, "bucket": 2, "rope": 4, "slipper": 2, "plastic_bottle": 2},
		110, 66, 7.0, 16.0,
		[{"pos": [0.0, 0.0], "size": [1.2, 2.2], "rot_deg": 0.0, "kind": "stone"}],
		[
			{"id": "mango_1", "kind": "mango", "pos": [-1.1, 2.3], "mass": 1.0, "fragile_impulse": 999.0},
			{"id": "mango_2", "kind": "mango", "pos": [1.1, 2.3], "mass": 1.2, "fragile_impulse": 999.0}
		],
		[{"id": "survive_1", "kind": "survive_duration", "duration_s": 5.5, "pos": [0.0, 2.4], "size": [6.5, 3.2]}],
		{"wind_force": [2.0, 0.0], "wind_gust": true, "build_zones": [{"x": 0.0, "y": 2.0, "w": 8.0, "h": 4.2}]}
	))

	list.append(_make(
		37, "surv_05_rain_and_wind", "Cardboard in the Storm", "survival", "monsoon_lane",
		"Shield the fragile egg for 6 seconds! Warning: cardboard softens quickly in monsoon rain.",
		"Rely on durable umbrellas, wooden planks, and slippers rather than fragile cardboard.",
		ChallengeModel.WIN_SURVIVE_DURATION,
		{"cardboard_sheet": 6, "wooden_plank": 3, "bamboo_stick": 6, "umbrella": 2, "slipper": 3, "spring": 2},
		105, 62, 7.0, 16.0,
		[{"pos": [0.0, -0.5], "size": [16.0, 1.0], "rot_deg": 0.0, "kind": "cobble"}],
		[{"id": "egg_1", "kind": "egg", "pos": [0.0, 0.8], "mass": 0.75, "fragile_impulse": 8.5}],
		[{"id": "survive_1", "kind": "survive_duration", "duration_s": 6.0, "pos": [0.0, 1.2], "size": [5.5, 2.6]}],
		{
			"rain_enabled": true,
			"wind_force": [4.2, 0.0],
			"wind_gust": true,
			"hazards": [{"kind": "debris_spawner", "pos": [0.0, 7.5], "width": 4.8, "interval_s": 0.55, "mass": 1.15}],
			"build_zones": [{"x": 0.0, "y": 2.2, "w": 7.5, "h": 4.4}]
		}
	))

	list.append(_make(
		38, "surv_06_boulder_barrage", "Quarry Rockslide Shield", "survival", "railway_arch",
		"Heavy stones rain down! Build a shock-absorbing deflector shelter to protect the egg for 6 seconds.",
		"Slope the roof at 35° with springs and rubber chappals so boulders bounce sideways!",
		ChallengeModel.WIN_SURVIVE_DURATION,
		{"wooden_plank": 4, "bamboo_stick": 8, "spring": 4, "slipper": 4, "rubber_band": 3, "umbrella": 1},
		125, 76, 7.0, 16.0,
		[{"pos": [0.0, -0.5], "size": [16.0, 1.0], "rot_deg": 0.0, "kind": "stone"}],
		[{"id": "egg_1", "kind": "egg", "pos": [0.0, 0.8], "mass": 0.75, "fragile_impulse": 8.0}],
		[{"id": "survive_1", "kind": "survive_duration", "duration_s": 6.0, "pos": [0.0, 1.2], "size": [6.0, 2.6]}],
		{
			"hazards": [{"kind": "debris_spawner", "pos": [0.0, 8.0], "width": 4.4, "interval_s": 0.50, "mass": 1.75}],
			"build_zones": [{"x": 0.0, "y": 2.4, "w": 8.0, "h": 4.6}]
		}
	))

	list.append(_make(
		39, "surv_07_moving_raft_storm", "Stormy River Crossing", "survival", "village_ghat",
		"Sail across the ghat river while coconuts fall from overhanging trees!",
		"Put a bottle raft beneath, a motor fan behind, and an umbrella shield on top.",
		ChallengeModel.WIN_DELIVER_PAYLOAD,
		{"wooden_plank": 4, "bamboo_stick": 6, "plastic_bottle": 6, "umbrella": 2, "old_fan": 2, "bucket": 1, "rope": 4},
		130, 80, 14.0, 32.0,
		[
			{"pos": [-7.8, 0.0], "size": [5.5, 1.2], "rot_deg": 0.0, "kind": "stone"},
			{"pos": [-4.0, -0.35], "size": [3.2, 0.55], "rot_deg": -16.0, "kind": "stone"},
			{"pos": [0.0, -2.3], "size": [11.0, 1.0], "rot_deg": 0.0, "kind": "bed"},
			{"pos": [4.0, -0.35], "size": [3.2, 0.55], "rot_deg": 16.0, "kind": "stone"},
			{"pos": [7.8, 0.0], "size": [5.5, 1.2], "rot_deg": 0.0, "kind": "stone"}
		],
		[{"id": "egg_1", "kind": "egg", "pos": [-5.8, 1.8], "mass": 0.8, "fragile_impulse": 10.5}],
		[{"id": "goal_1", "kind": "goal_zone", "pos": [7.8, 1.4], "size": [2.8, 2.2], "required_count": 1}],
		{
			"water_zones": [{"pos": [0.0, -0.85], "size": [9.4, 2.1]}],
			"hazards": [{"kind": "debris_spawner", "pos": [0.0, 7.6], "width": 7.5, "interval_s": 0.75, "mass": 1.0}],
			"rain_enabled": true,
			"build_zones": [{"x": -5.5, "y": 2.4, "w": 5.5, "h": 4.8}]
		}
	))

	list.append(_make(
		40, "surv_08_balloon_sky_shield", "Float Through Hazards", "survival", "rooftop",
		"Fly the fragile egg across the courtyard between floor spikes and hanging ceiling thorns!",
		"Balance balloon lift carefully so you glide mid-air without hitting ceiling thorns, and push with an old fan.",
		ChallengeModel.WIN_DELIVER_PAYLOAD,
		{"balloon": 4, "old_fan": 2, "bamboo_stick": 4, "cardboard_sheet": 3, "umbrella": 2, "slipper": 3, "bucket": 1, "rope": 4},
		125, 76, 13.0, 28.0,
		[
			{"pos": [-7.5, 0.0], "size": [5.0, 1.0], "rot_deg": 0.0, "kind": "terracotta"},
			{"pos": [7.5, 0.0], "size": [5.0, 1.0], "rot_deg": 0.0, "kind": "terracotta"}
		],
		[{"id": "egg_1", "kind": "egg", "pos": [-6.6, 2.0], "mass": 0.8, "fragile_impulse": 9.5}],
		[{"id": "goal_1", "kind": "goal_zone", "pos": [7.5, 1.4], "size": [2.8, 2.2], "required_count": 1}],
		{
			"hazards": [
				{"kind": "spikes", "pos": [0.0, -1.8], "size": [9.0, 0.6]},
				{"kind": "spikes", "pos": [0.0, 6.2], "size": [8.5, 0.6]}
			],
			"build_zones": [{"x": -6.5, "y": 2.6, "w": 4.8, "h": 4.4}]
		}
	))

	list.append(_make(
		41, "surv_09_earthquake_jolt", "Tremor-Proof Tower", "survival", "science_fair",
		"Keep the fragile egg trophy elevated above y = 3.2m through strong rhythmic wind jolts for 6 seconds!",
		"Shock-isolate the egg cradle using springs and slippers atop a wide bamboo truss.",
		ChallengeModel.WIN_SURVIVE_DURATION,
		{"wooden_plank": 4, "bamboo_stick": 10, "spring": 4, "slipper": 4, "bucket": 2, "rope": 6},
		130, 82, 7.5, 18.0,
		[{"pos": [0.0, -0.5], "size": [14.0, 1.0], "rot_deg": 0.0, "kind": "wood"}],
		[{"id": "egg_1", "kind": "egg", "pos": [0.0, 3.8], "mass": 0.75, "fragile_impulse": 8.0}],
		[{"id": "survive_1", "kind": "survive_duration", "duration_s": 6.0, "min_y": 3.0, "pos": [0.0, 3.8], "size": [5.5, 3.5]}],
		{"wind_force": [5.8, 0.0], "wind_gust": true, "build_zones": [{"x": 0.0, "y": 2.4, "w": 8.5, "h": 5.0}]}
	))

	list.append(_make(
		42, "surv_10_grand_jugaad_finale", "The Grand Jugaad Cup", "survival", "science_fair",
		"The ultimate test: escort the fragile egg across water, wind gusts, falling debris, and a final climb!",
		"Combine every craft: bottle pontoons, wheel axles, motor drive, umbrella roof shield, and chappal shock pads!",
		ChallengeModel.WIN_DELIVER_PAYLOAD,
		{
			"wooden_plank": 6, "bamboo_stick": 8, "plastic_bottle": 6, "bicycle_wheel": 4,
			"small_motor": 2, "old_fan": 2, "umbrella": 2, "slipper": 4, "spring": 3,
			"bucket": 2, "rope": 4, "rubber_band": 2, "hinge": 2
		},
		180, 118, 20.0, 42.0,
		[
			{"pos": [-8.2, 0.2], "size": [5.0, 1.1], "rot_deg": 0.0, "kind": "wood"},
			{"pos": [-0.5, -2.2], "size": [8.5, 0.9], "rot_deg": 0.0, "kind": "bed"},
			{"pos": [6.8, 0.4], "size": [6.8, 1.0], "rot_deg": 12.0, "kind": "wood"}
		],
		[{"id": "egg_1", "kind": "egg", "pos": [-7.2, 2.0], "mass": 0.85, "fragile_impulse": 11.0}],
		[{"id": "goal_1", "kind": "goal_zone", "pos": [8.2, 2.2], "size": [3.0, 2.4], "required_count": 1}],
		{
			"water_zones": [{"pos": [-0.8, -0.85], "size": [7.2, 2.0]}],
			"wind_force": [-2.6, 0.0],
			"wind_gust": true,
			"rain_enabled": true,
			"hazards": [{"kind": "debris_spawner", "pos": [0.0, 7.8], "width": 8.0, "interval_s": 0.85, "mass": 0.9}],
			"build_zones": [{"x": -6.8, "y": 2.5, "w": 5.5, "h": 4.8}]
		}
	))

	return list
