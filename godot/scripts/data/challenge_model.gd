class_name ChallengeModel
extends RefCounted

const WIN_DELIVER_PAYLOAD := "deliver_payload"
const WIN_SURVIVE_DURATION := "survive_duration"
const WIN_HEIGHT_HOLD := "height_hold"
const WIN_WATER_TRANSFER := "water_transfer"
const WIN_BRIDGE_CROSS := "bridge_cross"
const WIN_CHAIN_REACTION := "chain_reaction"
const WIN_LIFT_HEIGHT := "lift_height"

const CATEGORIES: Array[String] = [
	"tutorial",
	"transportation",
	"construction",
	"mechanical",
	"survival"
]

const THEMES: Array[String] = [
	"rooftop",
	"village_ghat",
	"monsoon_lane",
	"science_fair",
	"railway_arch"
]


static func validate_challenge_def(def: Dictionary) -> Array[String]:
	var errs: Array[String] = []
	for required_key in ["id", "title", "category", "theme", "win_condition", "inventory", "budget"]:
		if not def.has(required_key):
			errs.append("Missing required key: %s" % required_key)
	var cat := String(def.get("category", ""))
	if not CATEGORIES.has(cat):
		errs.append("Invalid category: %s" % cat)
	var theme := String(def.get("theme", ""))
	if not THEMES.has(theme):
		errs.append("Invalid theme: %s" % theme)
	var inv: Variant = def.get("inventory", {})
	if inv is Dictionary:
		for mat_id in inv.keys():
			if not ComponentCatalog.has_component(String(mat_id)):
				errs.append("Unknown inventory material: %s" % mat_id)
	else:
		errs.append("inventory must be Dictionary")
	if float(def.get("time_limit_s", 20.0)) <= 2.0:
		errs.append("time_limit_s too short")
	return errs


static func default_sandbox_challenge(theme: String = "rooftop", wind_x: float = 0.0, rain: bool = false, gravity_scale: float = 1.0) -> Dictionary:
	var inv: Dictionary = {}
	for mat_id in ComponentCatalog.get_ordered_ids():
		inv[mat_id] = 16
	return {
		"id": "sandbox_%s" % theme,
		"index": 999,
		"title": "Free Workshop Sandbox",
		"category": "construction",
		"theme": theme if THEMES.has(theme) else "rooftop",
		"seed": 4242,
		"description": "Experiment freely with all unlocked components, wind, monsoon rain, and water tanks.",
		"hint": "Combine motors, balloons, bottles, pulleys, and rubber bands to invent anything!",
		"demo_caption": "Open sandbox — build, test, and save your own machines.",
		"win_condition": WIN_DELIVER_PAYLOAD,
		"time_limit_s": 45.0,
		"par_time_s": 15.0,
		"par_cost": 120,
		"budget": 9999,
		"gravity_scale": gravity_scale,
		"wind_force": [wind_x, 0.0],
		"rain_enabled": rain,
		"inventory": inv,
		"build_zones": [{"x": 0.0, "y": 3.5, "w": 22.0, "h": 9.0}],
		"anchors": [
			{"id": "anchor_left", "pos": [-6.0, 5.2], "label": "Left Hook"},
			{"id": "anchor_right", "pos": [6.0, 5.2], "label": "Right Hook"}
		],
		"terrain_blocks": [
			{"pos": [-7.5, -0.5], "size": [10.0, 1.0], "rot_deg": 0.0, "kind": "ground"},
			{"pos": [0.0, -1.6], "size": [6.0, 1.0], "rot_deg": 0.0, "kind": "bed"},
			{"pos": [7.5, -0.5], "size": [10.0, 1.0], "rot_deg": 0.0, "kind": "ground"}
		],
		"water_zones": [
			{"pos": [0.0, -0.65], "size": [5.8, 1.4]}
		],
		"wind_zones": [],
		"hazards": [],
		"payloads": [
			{"id": "mango_main", "kind": "mango", "pos": [-5.2, 0.9], "mass": 1.1, "fragile_impulse": 999.0}
		],
		"targets": [
			{"id": "goal_basket", "kind": "goal_zone", "pos": [8.5, 0.8], "size": [2.8, 2.2], "required_count": 1}
		],
		"unlocks_part": "",
	}
