extends Node

signal safe_area_updated(margins: Dictionary)
signal back_requested

var current_quality: String = "balanced"
var safe_margins: Dictionary = {"left": 0, "top": 0, "right": 0, "bottom": 0}


func _ready() -> void:
	get_tree().set_auto_accept_quit(false)
	apply_performance_settings()
	update_safe_area()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		back_requested.emit()
	elif what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
		if is_instance_valid(SaveManager):
			SaveManager.save_profile()
			SaveManager.save_settings()
		if what == NOTIFICATION_WM_CLOSE_REQUEST:
			get_tree().quit()
	elif what == NOTIFICATION_WM_SIZE_CHANGED:
		update_safe_area()


func apply_performance_settings() -> void:
	if not is_instance_valid(SaveManager):
		return
	var s: Dictionary = SaveManager.settings
	var fps := int(s.get("target_fps", 60))
	Engine.max_fps = clampi(fps, 30, 120)
	current_quality = String(s.get("quality_preset", "balanced"))
	var vp := get_viewport()
	if vp == null:
		return
	match current_quality:
		"eco":
			vp.scaling_3d_scale = 0.72
			vp.msaa_3d = Viewport.MSAA_DISABLED
			Engine.max_fps = 30
		"balanced":
			vp.scaling_3d_scale = 0.88
			vp.msaa_3d = Viewport.MSAA_DISABLED
		"high":
			vp.scaling_3d_scale = 1.0
			vp.msaa_3d = Viewport.MSAA_2X


func update_safe_area() -> void:
	if not OS.has_feature("mobile"):
		safe_margins = {"left": 16, "top": 12, "right": 16, "bottom": 12}
		safe_area_updated.emit(safe_margins)
		return
	var safe := Rect2(DisplayServer.get_display_safe_area())
	var win := Rect2(Rect2i(DisplayServer.window_get_position(), DisplayServer.window_get_size()))
	if win.size.x <= 0 or win.size.y <= 0:
		return
	var inner := safe.intersection(win)
	var vp_size := get_viewport().get_visible_rect().size
	var to_ui := Vector2(vp_size.x / win.size.x, vp_size.y / win.size.y)
	safe_margins = {
		"left": maxi(16, int((inner.position.x - win.position.x) * to_ui.x)),
		"top": maxi(12, int((inner.position.y - win.position.y) * to_ui.y)),
		"right": maxi(16, int((win.end.x - inner.end.x) * to_ui.x)),
		"bottom": maxi(12, int((win.end.y - inner.end.y) * to_ui.y)),
	}
	safe_area_updated.emit(safe_margins)


func trigger_haptic(ms: int = 20) -> void:
	if is_instance_valid(SaveManager) and not bool(SaveManager.settings.get("haptics_enabled", true)):
		return
	if OS.has_feature("mobile") and DisplayServer.get_name() != "headless":
		Input.vibrate_handheld(ms)


func is_reduced_motion() -> bool:
	return bool(SaveManager.settings.get("reduced_motion", false)) if is_instance_valid(SaveManager) else false


func is_colorblind_mode() -> bool:
	return bool(SaveManager.settings.get("colorblind_cues", false)) if is_instance_valid(SaveManager) else false


func shake_strength() -> float:
	if is_reduced_motion():
		return 0.0
	return float(SaveManager.settings.get("shake_strength", 1.0)) if is_instance_valid(SaveManager) else 1.0
