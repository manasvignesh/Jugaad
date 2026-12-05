extends SceneTree

var passed: int = 0
var failed: int = 0


func _initialize() -> void:
	OS.low_processor_usage_mode_sleep_usec = 0
	root.size = Vector2i(1280, 720)
	await process_frame

	var main_packed := load("res://scenes/main.tscn") as PackedScene
	var main_scene := main_packed.instantiate()
	root.add_child(main_scene)
	await process_frame
	await process_frame

	# 1. Splash -> click "Tap to Enter Workshop"
	var enter_btn := _find_button(main_scene.ui_root, "Tap to Enter Workshop")
	_assert(enter_btn != null, "GUI Journey: Splash screen has Enter button")
	if enter_btn != null:
		enter_btn.pressed.emit()
	await process_frame
	await process_frame

	# 2. Tutorial -> click "Play First Challenge →" (or if tutorial already done, navigate)
	var play_first := _find_button(main_scene.ui_root, "Play First Challenge →")
	if play_first != null:
		play_first.pressed.emit()
		await process_frame
		await process_frame
	else:
		var gs := main_scene.get_node("/root/GameState")
		gs.start_challenge(ChallengeRegistry.get_by_id("tut_01_mango_ramp"), "campaign")
		await process_frame
		await process_frame

	var ws: ConstructionWorkspace = main_scene.workspace
	var hud: ScreenWorkspaceHud = main_scene.workspace_hud
	_assert(hud.visible and String(ws.challenge.get("id", "")) == "tut_01_mango_ramp", "GUI Journey: Opens tut_01 workspace HUD")

	# 3. Use real palette button + screen-space tap input to place a single wrong-angle plank
	var plank_btn: Button = hud.palette_buttons.get("wooden_plank")
	_assert(plank_btn != null, "GUI Journey: Palette shows Wooden Plank tool")
	plank_btn.pressed.emit()
	await process_frame
	_assert(ws.tool_mode == ConstructionWorkspace.ToolMode.PLACE_PART, "GUI Journey: Selecting plank enters PLACE_PART mode")

	var cam: Camera3D = ws.diorama.camera
	var scr1 := cam.unproject_position(Vector3(-1.0, 1.25, 0.0))
	var click1 := InputEventMouseButton.new()
	click1.button_index = MOUSE_BUTTON_LEFT
	click1.pressed = true
	click1.position = scr1
	ws.handle_workspace_input(click1)
	var rel1 := InputEventMouseButton.new()
	rel1.button_index = MOUSE_BUTTON_LEFT
	rel1.pressed = false
	rel1.position = scr1
	ws.handle_workspace_input(rel1)
	await process_frame

	_assert(ws.blueprint.parts.size() == 1, "GUI Journey: Screen tap placed Wooden Plank (%s)" % str(ws.blueprint.parts[0]["pos"]))
	_assert(ws.overlay_root.get_child_count() >= 1, "GUI Journey: COM & visual overlays created in workspace")

	# 4. Run simulation on intentionally incomplete single-plank invention, then Stop & Edit without losing part
	var test_btn := _find_button(hud, "TEST ▶")
	_assert(test_btn != null, "GUI Journey: TEST button present")
	test_btn.pressed.emit()
	await process_frame
	_assert(ws.tool_mode == ConstructionWorkspace.ToolMode.SIMULATE and hud.sim_bar.visible, "GUI Journey: TEST launches simulation bar")

	for _t in range(45):
		await physics_frame
	var stop_btn := _find_button(hud, "✎ STOP & EDIT")
	_assert(stop_btn != null, "GUI Journey: STOP & EDIT button present during simulation")
	stop_btn.pressed.emit()
	await process_frame
	_assert(ws.blueprint.parts.size() == 1 and ws.tool_mode == ConstructionWorkspace.ToolMode.SELECT_MOVE, "GUI Journey: Returning to edit preserves placed blueprint")

	# 5. Inspect placed plank (rotate +15/-15), then add second plank via UI + rotate CW -15 deg to reach right terrace
	ws.selected_part_id = "p_001"
	ws._refresh_selection_visual()
	await process_frame
	_assert(hud.inspector_panel.visible, "GUI Journey: Selecting placed part reveals Inspector panel")
	var rot_cw_btn := _find_button(hud, "↻ +15°")
	var rot_ccw_btn := _find_button(hud, "↺ -15°")
	_assert(rot_cw_btn != null and rot_ccw_btn != null, "GUI Journey: Rotate buttons present in Inspector")
	rot_cw_btn.pressed.emit()
	await process_frame
	_assert(is_equal_approx(float(ws.blueprint.parts[0]["rot_deg"]), 345.0), "GUI Journey: Rotate button sets plank angle cleanly")
	rot_ccw_btn.pressed.emit()
	await process_frame

	# Place second plank bridging to right terrace (exercises socket snap + wins cleanly)
	plank_btn.pressed.emit()
	await process_frame
	var scr2 := cam.unproject_position(Vector3(1.05, 1.38, 0.0))
	var click2 := InputEventMouseButton.new()
	click2.button_index = MOUSE_BUTTON_LEFT
	click2.pressed = true
	click2.position = scr2
	var rel2 := InputEventMouseButton.new()
	rel2.button_index = MOUSE_BUTTON_LEFT
	rel2.pressed = false
	rel2.position = scr2
	ws.handle_workspace_input(click2)
	ws.handle_workspace_input(rel2)
	await process_frame
	_assert(ws.blueprint.parts.size() == 2 and ws.overlay_root.get_child_count() >= 3, "GUI Journey: Second plank placed and weld/COM overlays updated")

	# 6. Test modified invention and verify victory results modal appears!
	test_btn.pressed.emit()
	var limit := 1400
	var step := 0
	while not hud.results_overlay.visible and step < limit:
		await physics_frame
		step += 1

	_assert(hud.results_overlay.visible, "GUI Journey: Modified invention completes tut_01 and opens Results Modal")
	var win_lbl := _find_label(hud.results_overlay, "JUGAAD WORKED!")
	if win_lbl == null:
		var gs_dbg := main_scene.get_node("/root/GameState")
		print("DEBUG_GUI parts=", ws.blueprint.parts, " res=", gs_dbg.last_run_result.get("reason", ""), " score=", gs_dbg.last_run_result.get("score", -1))
	_assert(win_lbl != null, "GUI Journey: Results modal announces 'JUGAAD WORKED!'")

	# 7. Exercise Replay & Return to Edit controls from Results Modal
	var replay_btn := _find_button(hud.results_overlay, "▶ Watch Replay")
	_assert(replay_btn != null, "GUI Journey: Watch Replay button visible on win")
	replay_btn.pressed.emit()
	await process_frame
	_assert(ws.tool_mode == ConstructionWorkspace.ToolMode.REPLAY and hud.replay_bar.visible, "GUI Journey: Replay playback starts smoothly")

	var back_edit_btn := _find_button(hud.replay_bar, "← Back to Edit")
	back_edit_btn.pressed.emit()
	await process_frame
	_assert(ws.tool_mode == ConstructionWorkspace.ToolMode.SELECT_MOVE and hud.build_bar.visible, "GUI Journey: Back to Edit restores workshop cleanly")

	print("GUI_JOURNEY_RESULTS passed=%d failed=%d" % [passed, failed])
	main_scene.queue_free()
	await process_frame
	quit(1 if failed > 0 else 0)


func _find_button(node: Node, text_exact: String) -> Button:
	if node is Button and (node as Button).text == text_exact:
		return node as Button
	for c in node.get_children():
		var res := _find_button(c, text_exact)
		if res != null:
			return res
	return null


func _find_label(node: Node, text_exact: String) -> Label:
	if node is Label and (node as Label).text == text_exact:
		return node as Label
	for c in node.get_children():
		var res := _find_label(c, text_exact)
		if res != null:
			return res
	return null


func _assert(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
		print("PASS %s" % msg)
	else:
		failed += 1
		push_error("FAIL %s" % msg)
