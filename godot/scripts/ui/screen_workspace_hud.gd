class_name ScreenWorkspaceHud
extends Control

var workspace: ConstructionWorkspace

var top_title: Label
var budget_lbl: Label
var mode_lbl: Label
var hint_lbl: Label
var progress_bar: ProgressBar

var build_bar: HBoxContainer
var sim_bar: HBoxContainer
var replay_bar: HBoxContainer
var inspector_panel: PanelContainer
var sel_title_lbl: Label
var param_lbl: Label
var param_slider: HSlider
var stats_lbl: Label
var del_links_btn: Button
var snap_btn: Button
var specs_btn: Button

var palette_container: HBoxContainer
var palette_buttons: Dictionary = {}
var results_overlay: Control
var results_vbox: VBoxContainer


func _init(p_workspace: ConstructionWorkspace) -> void:
	workspace = p_workspace


func _ready() -> void:
	name = "WorkspaceHUD"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	var mc := MarginContainer.new()
	mc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mc.add_theme_constant_override("margin_left", 16)
	mc.add_theme_constant_override("margin_right", 16)
	mc.add_theme_constant_override("margin_top", 12)
	mc.add_theme_constant_override("margin_bottom", 12)
	add_child(mc)

	var root_vbox := VBoxContainer.new()
	root_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_vbox.add_theme_constant_override("separation", 10)
	mc.add_child(root_vbox)

	# TOP BAR
	var top_panel := PanelContainer.new()
	root_vbox.add_child(top_panel)
	var top_hbox := HBoxContainer.new()
	top_hbox.add_theme_constant_override("separation", 12)
	top_panel.add_child(top_hbox)

	var exit_btn := UiHelpers.make_button("← Exit", Vector2(96, 44))
	exit_btn.pressed.connect(func() -> void:
		workspace.sim.stop_simulation()
		var gs := Services.game_state()
		if is_instance_valid(gs):
			gs.navigate_to("challenge_select" if String(gs.active_mode) == "campaign" else "main_menu")
	)
	top_hbox.add_child(exit_btn)

	top_title = UiHelpers.make_label("Challenge", 20, JugaadTheme.COL_MANGO, false)
	top_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_title.clip_text = true
	top_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	top_hbox.add_child(top_title)

	mode_lbl = UiHelpers.make_label("BUILD", 16, JugaadTheme.COL_SAFFRON, false)
	top_hbox.add_child(mode_lbl)

	budget_lbl = UiHelpers.make_label("Cost: 0 / 100", 16, JugaadTheme.COL_CREAM, false)
	top_hbox.add_child(budget_lbl)

	var view_btn := UiHelpers.make_button("Reset View", Vector2(106, 44))
	view_btn.pressed.connect(func() -> void: workspace.reset_camera_view())
	top_hbox.add_child(view_btn)

	specs_btn = UiHelpers.make_button("Specs:OFF", Vector2(100, 44))
	specs_btn.pressed.connect(func() -> void:
		var on := workspace.toggle_engineering_specs()
		specs_btn.text = "Specs:ON" if on else "Specs:OFF"
		_refresh_hud_counts()
		if not workspace.selected_part_id.is_empty():
			_on_selection_changed(workspace.selected_part_id, workspace.blueprint.find_part(workspace.selected_part_id))
	)
	top_hbox.add_child(specs_btn)

	var demo_btn := UiHelpers.make_button("Demo", Vector2(82, 44))
	demo_btn.pressed.connect(func() -> void: workspace.start_demo_preview())
	top_hbox.add_child(demo_btn)

	var hint_btn := UiHelpers.make_button("Hint", Vector2(78, 44))
	hint_btn.pressed.connect(func() -> void: hint_lbl.visible = not hint_lbl.visible)
	top_hbox.add_child(hint_btn)

	hint_lbl = UiHelpers.make_label("", 16, JugaadTheme.COL_CREAM)
	hint_lbl.visible = false
	root_vbox.add_child(hint_lbl)

	progress_bar = ProgressBar.new()
	progress_bar.custom_minimum_size = Vector2(0, 18)
	progress_bar.visible = false
	root_vbox.add_child(progress_bar)

	# MIDDLE SPACER + FLOATING INSPECTOR
	var mid_hbox := HBoxContainer.new()
	mid_hbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mid_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_vbox.add_child(mid_hbox)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mid_hbox.add_child(spacer)

	inspector_panel = PanelContainer.new()
	inspector_panel.custom_minimum_size = Vector2(260, 0)
	inspector_panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	inspector_panel.visible = false
	mid_hbox.add_child(inspector_panel)

	var iv := VBoxContainer.new()
	iv.add_theme_constant_override("separation", 8)
	inspector_panel.add_child(iv)
	sel_title_lbl = UiHelpers.make_label("Selected Part", 18, JugaadTheme.COL_MANGO)
	iv.add_child(sel_title_lbl)

	stats_lbl = UiHelpers.make_label("Mass: 1.0kg", 13, JugaadTheme.COL_CREAM)
	iv.add_child(stats_lbl)

	var rot_row := HBoxContainer.new()
	rot_row.add_theme_constant_override("separation", 8)
	iv.add_child(rot_row)
	var rl := UiHelpers.make_button("↺ -15°", Vector2(105, 42))
	rl.pressed.connect(func() -> void: workspace.rotate_selected(15.0))
	rot_row.add_child(rl)
	var rr := UiHelpers.make_button("↻ +15°", Vector2(105, 42))
	rr.pressed.connect(func() -> void: workspace.rotate_selected(-15.0))
	rot_row.add_child(rr)

	param_lbl = UiHelpers.make_label("Setting", 15, JugaadTheme.COL_CREAM)
	iv.add_child(param_lbl)
	param_slider = HSlider.new()
	param_slider.custom_minimum_size = Vector2(210, 32)
	param_slider.value_changed.connect(func(v: float) -> void: workspace.set_selected_param(v))
	iv.add_child(param_slider)

	var act_row := HBoxContainer.new()
	act_row.add_theme_constant_override("separation", 8)
	iv.add_child(act_row)
	var dup_b := UiHelpers.make_button("Duplicate", Vector2(108, 42))
	dup_b.pressed.connect(func() -> void: workspace.duplicate_selected())
	act_row.add_child(dup_b)
	var del_b := UiHelpers.make_button("Delete", Vector2(100, 42), JugaadTheme.COL_TERRACOTTA)
	del_b.pressed.connect(func() -> void: workspace.delete_selected())
	act_row.add_child(del_b)

	del_links_btn = UiHelpers.make_button("Remove Attached Links", Vector2(216, 38))
	del_links_btn.visible = false
	del_links_btn.pressed.connect(func() -> void: workspace.delete_links_on_part(workspace.selected_part_id))
	iv.add_child(del_links_btn)

	# BOTTOM BUILD BAR
	build_bar = HBoxContainer.new()
	build_bar.add_theme_constant_override("separation", 10)
	root_vbox.add_child(build_bar)

	var tool_col := HBoxContainer.new()
	tool_col.add_theme_constant_override("separation", 6)
	build_bar.add_child(tool_col)
	var sel_btn := UiHelpers.make_button("Move", Vector2(80, 58))
	sel_btn.pressed.connect(func() -> void: workspace.set_select_mode())
	tool_col.add_child(sel_btn)
	var undo_b := UiHelpers.make_button("Undo", Vector2(80, 58))
	undo_b.pressed.connect(func() -> void: workspace.undo())
	tool_col.add_child(undo_b)
	var redo_b := UiHelpers.make_button("Redo", Vector2(80, 58))
	redo_b.pressed.connect(func() -> void: workspace.redo())
	tool_col.add_child(redo_b)
	var clr_b := UiHelpers.make_button("Clear", Vector2(76, 58))
	clr_b.pressed.connect(func() -> void: workspace.clear_all_parts())
	tool_col.add_child(clr_b)
	snap_btn = UiHelpers.make_button("Snap:ON", Vector2(92, 58))
	snap_btn.pressed.connect(func() -> void:
		var on := workspace.toggle_grid_snap()
		snap_btn.text = "Snap:ON" if on else "Snap:OFF"
	)
	tool_col.add_child(snap_btn)

	var pal_scroll := ScrollContainer.new()
	pal_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pal_scroll.custom_minimum_size = Vector2(0, 74)
	pal_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	build_bar.add_child(pal_scroll)

	palette_container = HBoxContainer.new()
	palette_container.add_theme_constant_override("separation", 8)
	pal_scroll.add_child(palette_container)

	var play_btn := UiHelpers.make_button("TEST ▶", Vector2(140, 58), JugaadTheme.COL_NEEM)
	play_btn.pressed.connect(func() -> void: workspace.start_play_simulation())
	build_bar.add_child(play_btn)

	# SIMULATION CONTROLS BAR
	sim_bar = HBoxContainer.new()
	sim_bar.add_theme_constant_override("separation", 10)
	sim_bar.visible = false
	root_vbox.add_child(sim_bar)

	var rev_b := UiHelpers.make_button("◀ REV", Vector2(115, 56))
	rev_b.pressed.connect(func() -> void: workspace.sim.record_live_control("motor_dir", -1.0))
	sim_bar.add_child(rev_b)
	var fwd_b := UiHelpers.make_button("FWD ▶", Vector2(115, 56), JugaadTheme.COL_SAFFRON)
	fwd_b.pressed.connect(func() -> void: workspace.sim.record_live_control("motor_dir", 1.0))
	sim_bar.add_child(fwd_b)
	var fan_b := UiHelpers.make_button("Toggle Fans", Vector2(140, 56))
	fan_b.pressed.connect(func() -> void: workspace.sim.record_live_control("fan_toggle", 0.0 if workspace.sim._live_fans_enabled else 1.0))
	sim_bar.add_child(fan_b)
	var rel_b := UiHelpers.make_button("Cut Ropes", Vector2(130, 56))
	rel_b.pressed.connect(func() -> void: workspace.sim.record_live_control("release_links", 1.0))
	sim_bar.add_child(rel_b)
	var pop_b := UiHelpers.make_button("Pop Balloons", Vector2(145, 56))
	pop_b.pressed.connect(func() -> void: workspace.sim.record_live_control("pop_balloons", 1.0))
	sim_bar.add_child(pop_b)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sim_bar.add_child(sp)
	var edit_b := UiHelpers.make_button("✎ STOP & EDIT", Vector2(170, 56), JugaadTheme.COL_TERRACOTTA)
	edit_b.pressed.connect(func() -> void: workspace.return_to_edit())
	sim_bar.add_child(edit_b)

	# REPLAY / DEMO BAR
	replay_bar = HBoxContainer.new()
	replay_bar.add_theme_constant_override("separation", 12)
	replay_bar.visible = false
	root_vbox.add_child(replay_bar)
	var back_edit_b := UiHelpers.make_button("← Back to Edit", Vector2(180, 54), JugaadTheme.COL_TERRACOTTA)
	back_edit_b.pressed.connect(func() -> void: workspace.return_to_edit())
	replay_bar.add_child(back_edit_b)

	# RESULTS OVERLAY
	_build_results_overlay()

	workspace.blueprint_changed.connect(_refresh_hud_counts)
	workspace.selection_changed.connect(_on_selection_changed)
	workspace.mode_changed.connect(_on_mode_changed)
	workspace.sim.simulation_tick.connect(_on_sim_tick)
	workspace.sim.simulation_finished.connect(_on_sim_finished)


func _build_results_overlay() -> void:
	results_overlay = Control.new()
	results_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	results_overlay.visible = false
	add_child(results_overlay)
	UiHelpers.make_backdrop(results_overlay, Color(0.05, 0.07, 0.14, 0.78))
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	results_overlay.add_child(center)
	var pc := PanelContainer.new()
	pc.custom_minimum_size = Vector2(620, 0)
	center.add_child(pc)
	results_vbox = VBoxContainer.new()
	results_vbox.add_theme_constant_override("separation", 10)
	pc.add_child(results_vbox)


func refresh_for_challenge() -> void:
	results_overlay.visible = false
	var chal := workspace.challenge
	top_title.text = String(chal.get("title", "Workshop"))
	hint_lbl.text = "Goal: %s | Tip: %s" % [String(chal.get("description", "")), String(chal.get("hint", ""))]
	hint_lbl.visible = false
	_rebuild_palette()
	_refresh_hud_counts()


func _rebuild_palette() -> void:
	for c in palette_container.get_children():
		c.queue_free()
	palette_buttons.clear()
	var inv: Dictionary = workspace.challenge.get("inventory", {})
	var gs := Services.game_state()
	var is_sandbox: bool = is_instance_valid(gs) and String(gs.active_mode) == "sandbox"
	var mp := Services.mobile()
	var show_cues: bool = is_instance_valid(mp) and mp.is_colorblind_mode()
	for cid in ComponentCatalog.get_ordered_ids():
		var max_c := int(inv.get(cid, 0))
		if not is_sandbox and max_c <= 0:
			continue
		var def := ComponentCatalog.get_def(cid)
		var label := "%s\nCost:%d" % [String(def["name"]), int(def["cost"])]
		if show_cues:
			label = "[%s] %s" % [String(def["shape_cue"]), label]
		var btn := UiHelpers.make_button(label, Vector2(142, 62))
		var comp_id := cid
		btn.pressed.connect(func() -> void: workspace.select_palette_tool(comp_id))
		palette_container.add_child(btn)
		palette_buttons[cid] = btn


func _refresh_hud_counts() -> void:
	if workspace.blueprint == null:
		return
	var cost := workspace.blueprint.compute_total_cost()
	var budget := int(workspace.challenge.get("budget", 9999))
	var mass_kg := float(workspace.last_build_summary.get("total_mass", 0.0))
	var j_cnt := (workspace.last_build_summary.get("connections", []) as Array).size()
	var cost_txt := "Cost: %d" % cost if (is_instance_valid(Services.game_state()) and String(Services.game_state().active_mode) == "sandbox") else "Cost: %d / %d" % [cost, budget]
	if workspace.show_engineering_specs:
		budget_lbl.text = "%s • %.1fkg • %d Joints" % [cost_txt, mass_kg, j_cnt]
	else:
		budget_lbl.text = cost_txt
	var counts := workspace.blueprint.count_by_type()
	var inv: Dictionary = workspace.challenge.get("inventory", {})
	var is_sandbox: bool = is_instance_valid(Services.game_state()) and String(Services.game_state().active_mode) == "sandbox"
	for cid in palette_buttons.keys():
		var btn: Button = palette_buttons[cid]
		var def := ComponentCatalog.get_def(cid)
		var used := int(counts.get(cid, 0))
		var max_c := int(inv.get(cid, 0))
		var rem_txt := "∞" if is_sandbox else ("x%d" % maxi(0, max_c - used))
		btn.text = "%s (%s)\nCost %d" % [String(def["name"]), rem_txt, int(def["cost"])]
		btn.disabled = (not is_sandbox) and (used >= max_c)


func _on_selection_changed(selected_id: String, part_data: Dictionary) -> void:
	if selected_id.is_empty() or part_data.is_empty():
		inspector_panel.visible = false
		return
	var def := ComponentCatalog.get_def(String(part_data.get("type", "")))
	sel_title_lbl.text = "%s (%s)" % [String(def.get("name", "")), String(def.get("hindi_hint", ""))]
	var link_cnt := 0
	if workspace.blueprint != null:
		for l in workspace.blueprint.links:
			if String(l.get("a", "")) == selected_id or String(l.get("b", "")) == selected_id:
				link_cnt += 1
	if workspace.show_engineering_specs:
		stats_lbl.text = "Mass: %.2f kg • Strength: %d • Role: %s" % [
			float(def.get("mass", 1.0)),
			int(def.get("durability", 80)),
			String(def.get("shape_cue", "PART"))
		]
	else:
		stats_lbl.text = "Drag to position • Rotate or tune below"
	del_links_btn.visible = link_cnt > 0
	del_links_btn.text = "Cut Links (%d)" % link_cnt
	var plabel := String(def.get("param_label", ""))
	if plabel.is_empty():
		param_lbl.visible = false
		param_slider.visible = false
	else:
		param_lbl.visible = true
		param_slider.visible = true
		param_lbl.text = "%s: %.1f" % [plabel, float(part_data.get("param", 1.0))]
		param_slider.min_value = float(def.get("param_min", 0.0))
		param_slider.max_value = float(def.get("param_max", 1.0))
		param_slider.step = 5.0 if param_slider.max_value > 20.0 else 0.1
		param_slider.set_value_no_signal(float(part_data.get("param", 1.0)))
	inspector_panel.visible = true


func _on_mode_changed(mode_name: String) -> void:
	results_overlay.visible = false
	build_bar.visible = mode_name in ["build", "place", "link_a", "link_b"]
	sim_bar.visible = mode_name == "simulate"
	replay_bar.visible = mode_name == "replay" or mode_name == "demo"
	progress_bar.visible = mode_name == "simulate"
	match mode_name:
		"build": mode_lbl.text = "BUILD"
		"place": mode_lbl.text = "TAP TO PLACE"
		"link_a": mode_lbl.text = "PICK START"
		"link_b": mode_lbl.text = "PICK END"
		"simulate": mode_lbl.text = "SIMULATING"
		"demo": mode_lbl.text = "DEMO PREVIEW"
		"replay": mode_lbl.text = "REPLAY"


func _on_sim_tick(_tick: int, elapsed_s: float, progress: float) -> void:
	progress_bar.value = progress * 100.0
	if workspace.tool_mode == ConstructionWorkspace.ToolMode.SIMULATE:
		mode_lbl.text = "SIM %.1fs" % elapsed_s


func _on_sim_finished(res: Dictionary) -> void:
	if workspace.tool_mode == ConstructionWorkspace.ToolMode.DEMO:
		workspace.return_to_edit()
		return
	var gs := Services.game_state()
	var sm := Services.save_manager()
	if is_instance_valid(gs):
		gs.last_run_result = res
		gs.last_replay_data = res.get("replay", {})
	var won := bool(res.get("completed", false))
	var cid := String(workspace.challenge.get("id", ""))
	var unlock_part := String(workspace.challenge.get("unlocks_part", ""))
	if won and is_instance_valid(sm):
		if not unlock_part.is_empty():
			sm.unlock_part(unlock_part)
		sm.record_challenge_result(cid, res, workspace.blueprint)
		sm.save_replay(cid + "_latest", res.get("replay", {}))

	_populate_results_modal(res, won, unlock_part)


func _populate_results_modal(res: Dictionary, won: bool, unlock_part: String) -> void:
	for c in results_vbox.get_children():
		c.queue_free()
	var stars := int(res.get("stars", 0))
	var star_txt := "★".repeat(stars) + "☆".repeat(3 - stars)
	results_vbox.add_child(UiHelpers.make_label("JUGAAD WORKED!" if won else "NEEDS MORE JUGAAD!", 30, JugaadTheme.COL_NEEM if won else JugaadTheme.COL_TERRACOTTA))
	results_vbox.add_child(UiHelpers.make_label("%s   |   Medal: %s   |   Score: %d" % [star_txt, String(res.get("medal", "Incomplete")), int(res.get("score", 0))], 22, JugaadTheme.COL_MANGO))
	results_vbox.add_child(UiHelpers.make_label("%s\nTime: %.2fs  |  Cost: %d  |  Speed +%d  |  Efficiency +%d  |  Integrity +%d" % [
		String(res.get("reason", "")),
		float(res.get("elapsed_s", 0.0)),
		int(res.get("cost", 0)),
		int(res.get("speed_bonus", 0)),
		int(res.get("efficiency_bonus", 0)),
		int(res.get("integrity_bonus", 0))
	], 16, JugaadTheme.COL_CREAM))
	if won and not unlock_part.is_empty():
		results_vbox.add_child(UiHelpers.make_label("Unlocked Material: " + String(ComponentCatalog.get_def(unlock_part).get("name", unlock_part)), 18, JugaadTheme.COL_SAFFRON))
	var sm_st := Services.save_manager()
	if won and is_instance_valid(sm_st) and not sm_st.last_newly_discovered_styles.is_empty():
		results_vbox.add_child(UiHelpers.make_label("New Style Discovered: " + ", ".join(sm_st.last_newly_discovered_styles), 17, JugaadTheme.COL_MANGO))

	var row1 := HBoxContainer.new()
	row1.add_theme_constant_override("separation", 10)
	results_vbox.add_child(row1)

	var edit_btn := UiHelpers.make_button("✎ Retry & Edit", Vector2(160, 48), JugaadTheme.COL_TERRACOTTA)
	edit_btn.pressed.connect(func() -> void: workspace.return_to_edit())
	row1.add_child(edit_btn)

	var rep_btn := UiHelpers.make_button("▶ Watch Replay", Vector2(160, 48))
	rep_btn.pressed.connect(func() -> void:
		var gs := Services.game_state()
		workspace.start_replay_playback(gs.last_replay_data if is_instance_valid(gs) else {})
	)
	row1.add_child(rep_btn)

	var gs_cur := Services.game_state()
	var cur_mode := String(gs_cur.active_mode) if is_instance_valid(gs_cur) else "campaign"
	if won and cur_mode == "campaign":
		var next_idx := int(workspace.challenge.get("index", 1)) + 1
		var all := ChallengeRegistry.get_all()
		if next_idx <= all.size():
			var next_btn := UiHelpers.make_button("Next Challenge →", Vector2(180, 48), JugaadTheme.COL_NEEM)
			var next_chal := all[next_idx - 1]
			next_btn.pressed.connect(func() -> void:
				var gs := Services.game_state()
				if is_instance_valid(gs):
					gs.start_challenge(next_chal, "campaign")
			)
			row1.add_child(next_btn)

	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 10)
	results_vbox.add_child(row2)

	var save_btn := UiHelpers.make_button("Save", Vector2(120, 46))
	save_btn.pressed.connect(func() -> void:
		var slot := "%s_%d" % [String(workspace.challenge.get("id", "jugaad")), Time.get_unix_time_from_system()]
		var sm := Services.save_manager()
		if is_instance_valid(sm):
			sm.save_invention(slot, workspace.blueprint)
		var gs := Services.game_state()
		if is_instance_valid(gs):
			gs.show_toast("Invention saved locally!", false)
	)
	row2.add_child(save_btn)

	var code_btn := UiHelpers.make_button("Copy Code", Vector2(138, 46))
	code_btn.pressed.connect(func() -> void:
		if workspace.blueprint != null:
			DisplayServer.clipboard_set(workspace.blueprint.to_share_code())
			var gs := Services.game_state()
			if is_instance_valid(gs):
				gs.show_toast("Copied shareable JGD1 code!", false)
	)
	row2.add_child(code_btn)

	var share_btn := UiHelpers.make_button("Share Summary", Vector2(150, 46))
	share_btn.pressed.connect(func() -> void:
		var summary := ScoringEngine.format_share_summary(workspace.challenge, workspace.blueprint, res)
		DisplayServer.clipboard_set(summary)
		var gs := Services.game_state()
		if is_instance_valid(gs):
			gs.show_toast("Copied summary: " + summary, false)
	)
	row2.add_child(share_btn)

	if won and (cur_mode == "daily" or cur_mode == "competitive"):
		var sub_btn := UiHelpers.make_button("Verify & Submit Online", Vector2(210, 46), JugaadTheme.COL_SAFFRON)
		sub_btn.pressed.connect(func() -> void:
			var r: Dictionary = {}
			var api := Services.api()
			var gs := Services.game_state()
			if not is_instance_valid(api):
				return
			if cur_mode == "daily":
				r = await api.submit_daily_blueprint(workspace.blueprint)
			else:
				r = await api.submit_room_blueprint(String(gs.active_room_id) if is_instance_valid(gs) else "", workspace.blueprint)
			if is_instance_valid(gs):
				if bool(r.get("ok", false)):
					gs.show_toast("Server verified score: %d!" % int(r["data"].get("verified_score", res["score"])), false)
				else:
					gs.show_toast("Verify failed: %s" % String(r.get("error", "")), true)
		)
		row2.add_child(sub_btn)

	results_overlay.visible = true
	UiHelpers.focus_first_button(results_vbox)
