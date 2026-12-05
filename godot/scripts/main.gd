extends Node3D

var workspace: ConstructionWorkspace
var ui_layer: CanvasLayer
var ui_root: Control
var workspace_hud: ScreenWorkspaceHud
var active_screen_node: Control = null
var toast_label: Label


func _ready() -> void:
	workspace = ConstructionWorkspace.new()
	workspace.name = "ConstructionWorkspace"
	add_child(workspace)

	ui_layer = CanvasLayer.new()
	ui_layer.name = "UILayer"
	add_child(ui_layer)

	ui_root = Control.new()
	ui_root.name = "UIRoot"
	ui_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_layer.add_child(ui_root)

	_apply_theme()

	workspace_hud = ScreenWorkspaceHud.new(workspace)
	workspace_hud.visible = false
	ui_root.add_child(workspace_hud)

	_build_toast_banner()

	GameState.screen_changed.connect(_on_screen_changed)
	GameState.status_toast.connect(_on_status_toast)
	MobilePlatform.back_requested.connect(_on_back_requested)

	# Background preview diorama on menu: live sunlit terrace bridge showcase
	var showcase_chal := ChallengeRegistry.get_by_id("tut_01_mango_ramp")
	var showcase_bp := BlueprintModel.from_dict(showcase_chal.get("demo_blueprint", {})) if showcase_chal.has("demo_blueprint") else BlueprintModel.create_empty("tut_01_mango_ramp")
	workspace.setup_challenge(showcase_chal, showcase_bp)
	workspace.diorama.set_camera_view(Vector2(0.0, 2.3), 14.5)
	AudioManager.play_music("music_workshop")
	AudioManager.start_ambience()

	GameState.navigate_to("splash")


func _apply_theme() -> void:
	var scale := float(SaveManager.settings.get("ui_scale", 1.0)) if is_instance_valid(SaveManager) else 1.0
	ui_root.theme = JugaadTheme.build_theme(scale)


func _build_toast_banner() -> void:
	toast_label = Label.new()
	toast_label.set_anchors_preset(Control.PRESET_TOP_WIDE)
	toast_label.offset_top = 80
	toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_label.add_theme_font_size_override("font_size", 19)
	toast_label.visible = false
	toast_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_layer.add_child(toast_label)


func _on_status_toast(msg: String, is_err: bool) -> void:
	toast_label.text = "  " + msg + "  "
	toast_label.add_theme_color_override("font_color", JugaadTheme.COL_TERRACOTTA if is_err else JugaadTheme.COL_NEEM)
	toast_label.visible = true
	await get_tree().create_timer(3.2).timeout
	if is_instance_valid(toast_label):
		toast_label.visible = false


func _on_screen_changed(screen_id: String, _payload: Dictionary) -> void:
	if is_instance_valid(active_screen_node):
		active_screen_node.queue_free()
		active_screen_node = null

	workspace_hud.visible = false
	if screen_id == "workspace":
		workspace.setup_challenge(GameState.active_challenge, GameState.active_blueprint)
		workspace_hud.refresh_for_challenge()
		workspace_hud.visible = true
		UiHelpers.focus_first_button(workspace_hud)
		return

	match screen_id:
		"splash":
			active_screen_node = ScreenCampaignAndMenus.build_splash(func() -> void:
				var tut_done := bool(SaveManager.settings.get("tutorial_completed", false))
				GameState.navigate_to("main_menu" if tut_done else "tutorial")
			)
		"tutorial":
			active_screen_node = ScreenCampaignAndMenus.build_tutorial()
		"main_menu":
			active_screen_node = ScreenCampaignAndMenus.build_main_menu()
		"challenge_select":
			active_screen_node = ScreenCampaignAndMenus.build_challenge_select()
		"sandbox":
			active_screen_node = ScreenCampaignAndMenus.build_sandbox()
		"multiplayer_lobby":
			active_screen_node = ScreenSocialAndMeta.build_multiplayer_lobby(self)
		"rankings":
			active_screen_node = ScreenSocialAndMeta.build_rankings()
		"profile":
			active_screen_node = ScreenSocialAndMeta.build_profile()
		"settings":
			active_screen_node = ScreenSocialAndMeta.build_settings()
		"accessibility":
			active_screen_node = ScreenSocialAndMeta.build_accessibility(_apply_theme)
		"privacy":
			active_screen_node = ScreenSocialAndMeta.build_privacy()
		"credits":
			active_screen_node = ScreenSocialAndMeta.build_credits()
		_:
			active_screen_node = ScreenCampaignAndMenus.build_main_menu()

	if active_screen_node != null:
		ui_root.add_child(active_screen_node)
		UiHelpers.focus_first_button(active_screen_node)


func _unhandled_input(event: InputEvent) -> void:
	if GameState.current_screen == "workspace" and workspace_hud.visible and not workspace_hud.results_overlay.visible:
		if event is InputEventKey and (event as InputEventKey).pressed:
			var ek := event as InputEventKey
			if ek.keycode == KEY_Z and ek.ctrl_pressed:
				workspace.undo()
				return
			elif ek.keycode == KEY_Y and ek.ctrl_pressed:
				workspace.redo()
				return
			elif ek.keycode == KEY_DELETE or ek.keycode == KEY_BACKSPACE:
				workspace.delete_selected()
				return
			elif ek.keycode == KEY_Q:
				workspace.rotate_selected(15.0)
				return
			elif ek.keycode == KEY_E:
				workspace.rotate_selected(-15.0)
				return
		workspace.handle_workspace_input(event)


func _on_back_requested() -> void:
	if GameState.current_screen == "workspace":
		if workspace.tool_mode == ConstructionWorkspace.ToolMode.SIMULATE:
			workspace.return_to_edit()
		else:
			GameState.navigate_to("main_menu")
	elif not GameState.pop_screen():
		get_tree().quit()
