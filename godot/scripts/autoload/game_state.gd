extends Node

signal screen_changed(screen_id: String, payload: Dictionary)
signal status_toast(message: String, is_error: bool)
signal server_connection_changed(connected: bool)

const WORKSHOP_THEMES: Dictionary = {
	"rooftop_sunset": {
		"name": "Terracotta Rooftop",
		"sky_top": Color(0.24, 0.44, 0.72),
		"sky_horizon": Color(0.95, 0.64, 0.42),
		"floor_color": Color(0.76, 0.36, 0.24),
		"accent": Color(0.96, 0.74, 0.22),
		"unlocked_by_default": true,
		"unlock_req": 0
	},
	"village_ghat": {
		"name": "River Ghat Courtyard",
		"sky_top": Color(0.18, 0.56, 0.78),
		"sky_horizon": Color(0.84, 0.90, 0.82),
		"floor_color": Color(0.68, 0.56, 0.40),
		"accent": Color(0.18, 0.66, 0.58),
		"unlocked_by_default": false,
		"unlock_req": 5
	},
	"science_fair": {
		"name": "School Science Fair",
		"sky_top": Color(0.16, 0.28, 0.50),
		"sky_horizon": Color(0.68, 0.78, 0.92),
		"floor_color": Color(0.54, 0.38, 0.24),
		"accent": Color(0.92, 0.32, 0.26),
		"unlocked_by_default": false,
		"unlock_req": 12
	},
	"monsoon_garage": {
		"name": "Monsoon Brass Bench",
		"sky_top": Color(0.14, 0.20, 0.30),
		"sky_horizon": Color(0.40, 0.50, 0.60),
		"floor_color": Color(0.32, 0.36, 0.42),
		"accent": Color(0.95, 0.72, 0.20),
		"unlocked_by_default": false,
		"unlock_req": 20
	}
}

const ACHIEVEMENTS_META: Dictionary = {
	"first_jugaad": {"title": "First Jugaad", "desc": "Complete your first challenge."},
	"ten_inventions": {"title": "Bazaar Tinkerer", "desc": "Complete 10 campaign challenges."},
	"half_campaign": {"title": "Workshop Veteran", "desc": "Complete 21 campaign challenges."},
	"full_campaign": {"title": "Master Innovator", "desc": "Complete 40 campaign challenges."},
	"master_engineer": {"title": "Golden Jugaad", "desc": "Earn 3 stars on 10 different challenges."},
	"frugal_genius": {"title": "Builder's Hands", "desc": "Place 25 components across your inventions."},
	"daily_contender": {"title": "Daily Challenger", "desc": "Submit or complete a Daily Jugaad challenge."},
	"competitive_winner": {"title": "Arena Champion", "desc": "Win a Competitive Jugaad match."}
}

var current_screen: String = "splash"
var screen_stack: Array[Dictionary] = []

var active_mode: String = "campaign" # campaign | sandbox | daily | competitive | creator | workshop | tutorial | replay
var active_challenge: Dictionary = {}
var active_blueprint: BlueprintModel = null
var last_run_result: Dictionary = {}
var last_replay_data: Dictionary = {}
var active_room_id: String = ""
var active_room_state: Dictionary = {}
var is_online: bool = false


func navigate_to(screen_id: String, payload: Dictionary = {}, push_stack: bool = false) -> void:
	if push_stack and not current_screen.is_empty():
		screen_stack.append({"id": current_screen, "payload": {}})
	else:
		screen_stack.clear()
	current_screen = screen_id
	screen_changed.emit(screen_id, payload)


func push_overlay(screen_id: String, payload: Dictionary = {}) -> void:
	screen_stack.append({"id": current_screen, "payload": {}})
	current_screen = screen_id
	screen_changed.emit(screen_id, payload)


func pop_screen() -> bool:
	if screen_stack.is_empty():
		return false
	var prev: Dictionary = screen_stack.pop_back()
	current_screen = String(prev.get("id", "main_menu"))
	screen_changed.emit(current_screen, prev.get("payload", {}))
	return true


func show_toast(message: String, is_error: bool = false) -> void:
	status_toast.emit(message, is_error)


func start_challenge(challenge: Dictionary, mode: String = "campaign", existing_bp: BlueprintModel = null) -> void:
	active_mode = mode
	active_challenge = challenge.duplicate(true)
	var cid := String(active_challenge.get("id", ""))
	var seed_val := int(active_challenge.get("seed", 1))
	if existing_bp != null:
		active_blueprint = existing_bp.clone()
		active_blueprint.challenge_id = cid
		active_blueprint.seed = seed_val
	else:
		active_blueprint = BlueprintModel.create_empty(cid, seed_val, String(active_challenge.get("title", "My Jugaad")))
	last_run_result = {}
	if mode == "sandbox":
		navigate_to("workspace", {"mode": "sandbox"})
	else:
		navigate_to("workspace", {"mode": mode})


func is_theme_unlocked(theme_id: String) -> bool:
	if not WORKSHOP_THEMES.has(theme_id):
		return false
	var info: Dictionary = WORKSHOP_THEMES[theme_id]
	if bool(info.get("unlocked_by_default", false)):
		return true
	var completed := 0
	if is_instance_valid(SaveManager):
		completed = int(SaveManager.profile.get("stats", {}).get("challenges_completed", 0))
	return completed >= int(info.get("unlock_req", 999))
