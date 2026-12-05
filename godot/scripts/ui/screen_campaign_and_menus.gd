class_name ScreenCampaignAndMenus
extends RefCounted


static func build_splash(on_ready_done: Callable) -> Control:
	var root := UiHelpers.make_root_control("SplashScreen")
	UiHelpers.make_backdrop(root, Color(0.07, 0.09, 0.16, 0.28))
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(580, 0)
	center.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 16)
	card.add_child(vbox)

	var badge := UiHelpers.make_label("HANDCRAFTED PHYSICS SANDBOX", 14, JugaadTheme.COL_SAFFRON, false)
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(badge)

	var title := UiHelpers.make_label("JUGAAD", 62, JugaadTheme.COL_MANGO, false)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(title)

	var sub := UiHelpers.make_label("MAKE IT WORK", 26, JugaadTheme.COL_CREAM, false)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(sub)

	var tag := UiHelpers.make_label("Same Problem. Same Materials. Completely Different Solutions.", 18, JugaadTheme.COL_MUTED)
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(tag)

	var start_btn := UiHelpers.make_button("Tap to Enter Workshop", Vector2(300, 60), JugaadTheme.COL_TERRACOTTA)
	start_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	start_btn.pressed.connect(on_ready_done)
	vbox.add_child(start_btn)
	return root


static func build_tutorial() -> Control:
	var root := UiHelpers.make_root_control("TutorialScreen")
	UiHelpers.make_backdrop(root, Color(0.08, 0.11, 0.19, 0.92))
	var mc := UiHelpers.make_safe_margin(root)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 16)
	mc.add_child(vbox)

	UiHelpers.make_header(vbox, "Welcome to JUGAAD — How to Invent", func() -> void:
		SaveManager.settings["tutorial_completed"] = true
		SaveManager.save_settings()
		GameState.navigate_to("main_menu")
	)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(scroll)

	var cards := GridContainer.new()
	cards.columns = 2
	cards.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cards.add_theme_constant_override("h_separation", 18)
	cards.add_theme_constant_override("v_separation", 18)
	scroll.add_child(cards)

	var steps := [
		["1. Watch & Pick Materials", "Each challenge shows the goal visually. Tap any material from the bottom tray (Planks, Bamboo, Bottles, Wheels, Motors) and tap inside the blue build zone to place it."],
		["2. Snap, Link & Tune", "Bring parts close together to auto-snap joints! Use Rope, Rubber Band, or Spring tools to tap Point A then Point B. Tap any placed part to Rotate or tune RPM / Tension."],
		["3. Test Anytime, No Penalty", "Tap TEST JUGAAD to launch live Jolt 3D physics. Tap EDIT anytime to modify your contraption without losing your design!"],
		["4. Invent Your Own Way", "Cross water with plastic bottle boats, ropeways, or catapults. Fewer parts and faster times earn Gold & Jugaad Master medals!"]
	]
	for st in steps:
		var pc := PanelContainer.new()
		pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var pv := VBoxContainer.new()
		pv.add_theme_constant_override("separation", 8)
		pc.add_child(pv)
		pv.add_child(UiHelpers.make_label(st[0], 22, JugaadTheme.COL_SAFFRON))
		pv.add_child(UiHelpers.make_label(st[1], 18, JugaadTheme.COL_CREAM))
		cards.add_child(pc)

	var footer := HBoxContainer.new()
	footer.alignment = BoxContainer.ALIGNMENT_CENTER
	footer.add_theme_constant_override("separation", 18)
	vbox.add_child(footer)

	var play_first := UiHelpers.make_button("Play First Challenge →", Vector2(260, 56), JugaadTheme.COL_NEEM)
	play_first.pressed.connect(func() -> void:
		SaveManager.settings["tutorial_completed"] = true
		SaveManager.save_settings()
		var first := ChallengeRegistry.get_by_id("tut_01_mango_ramp")
		GameState.start_challenge(first, "campaign")
	)
	footer.add_child(play_first)

	var menu_btn := UiHelpers.make_button("Go to Main Menu", Vector2(220, 56))
	menu_btn.pressed.connect(func() -> void:
		SaveManager.settings["tutorial_completed"] = true
		SaveManager.save_settings()
		GameState.navigate_to("main_menu")
	)
	footer.add_child(menu_btn)
	return root


static func build_main_menu() -> Control:
	var root := UiHelpers.make_root_control("MainMenuScreen")
	UiHelpers.make_backdrop(root, Color(0.07, 0.09, 0.16, 0.36))
	var mc := UiHelpers.make_safe_margin(root)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 24)
	mc.add_child(hbox)

	# Left Hero & Primary Play Actions
	var left_panel := PanelContainer.new()
	left_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 14)
	left_panel.add_child(lv)
	hbox.add_child(left_panel)

	lv.add_child(UiHelpers.make_label("JUGAAD — MAKE IT WORK", 38, JugaadTheme.COL_MANGO, false))
	lv.add_child(UiHelpers.make_label("Same Problem. Same Materials. Completely Different Solutions.", 19, JugaadTheme.COL_CREAM))

	var stats: Dictionary = SaveManager.profile.get("stats", {})
	var done_cnt := int(stats.get("challenges_completed", 0))
	var style_cnt := SaveManager.get_total_discovered_style_count()
	lv.add_child(UiHelpers.make_label("Maker: %s  |  Stages: %d / 42  |  Styles: %d" % [String(SaveManager.profile.get("player_name", "Maker")), done_cnt, style_cnt], 18, JugaadTheme.COL_SAFFRON))

	var play_btn := UiHelpers.make_button("CAMPAIGN (42 Challenges)", Vector2(320, 60), JugaadTheme.COL_TERRACOTTA)
	play_btn.pressed.connect(func() -> void: GameState.navigate_to("challenge_select", {}, true))
	lv.add_child(play_btn)

	var daily_btn := UiHelpers.make_button("DAILY JUGAAD (Standardized Seed)", Vector2(320, 56), JugaadTheme.COL_NEEM)
	daily_btn.pressed.connect(func() -> void:
		var day_idx := int(Time.get_unix_time_from_system() / 86400.0)
		var daily := ChallengeRegistry.get_daily_challenge_for_day(day_idx)
		GameState.start_challenge(daily, "daily")
	)
	lv.add_child(daily_btn)

	var sandbox_btn := UiHelpers.make_button("FREE SANDBOX", Vector2(320, 54))
	sandbox_btn.pressed.connect(func() -> void: GameState.navigate_to("sandbox", {}, true))
	lv.add_child(sandbox_btn)

	var multi_btn := UiHelpers.make_button("COMPETITIVE, CREATOR ROOMS & WORKSHOP", Vector2(320, 54))
	multi_btn.pressed.connect(func() -> void: GameState.navigate_to("multiplayer_lobby", {}, true))
	lv.add_child(multi_btn)

	# Right Utility Navigation Grid
	var right_panel := PanelContainer.new()
	right_panel.custom_minimum_size = Vector2(340, 0)
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 12)
	right_panel.add_child(rv)
	hbox.add_child(right_panel)

	rv.add_child(UiHelpers.make_label("Workshop & Settings", 24, JugaadTheme.COL_MANGO, false))
	var nav_items := [
		["Rankings & Leaderboards", "rankings"],
		["Maker Profile & Inventions", "profile"],
		["How to Play Tutorial", "tutorial"],
		["Audio & Quality Settings", "settings"],
		["Accessibility Options", "accessibility"],
		["Privacy & Account", "privacy"],
		["Credits & Support", "credits"]
	]
	for item in nav_items:
		var b := UiHelpers.make_button(item[0], Vector2(280, 48))
		var target_id: String = item[1]
		b.pressed.connect(func() -> void: GameState.navigate_to(target_id, {}, true))
		rv.add_child(b)

	return root


static func build_challenge_select() -> Control:
	var root := UiHelpers.make_root_control("ChallengeSelectScreen")
	UiHelpers.make_backdrop(root, Color(0.08, 0.11, 0.19, 0.94))
	var mc := UiHelpers.make_safe_margin(root)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	mc.add_child(vbox)

	UiHelpers.make_header(vbox, "Campaign Challenges (42 Stages)", func() -> void: GameState.navigate_to("main_menu"))

	var filter_bar := HBoxContainer.new()
	filter_bar.add_theme_constant_override("separation", 10)
	vbox.add_child(filter_bar)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(scroll)

	var grid := GridContainer.new()
	grid.columns = 3
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	scroll.add_child(grid)

	var populate := func(cat_filter: String) -> void:
		for ch in grid.get_children():
			ch.queue_free()
		var completed: Dictionary = SaveManager.profile.get("completed_challenges", {})
		for c in ChallengeRegistry.get_all():
			var cat := String(c.get("category", ""))
			if cat_filter != "all" and cat != cat_filter:
				continue
			var cid := String(c.get("id", ""))
			var rec: Dictionary = completed.get(cid, {})
			var stars := int(rec.get("best_stars", 0))
			var best_score := int(rec.get("best_score", 0))
			var star_txt := "★".repeat(stars) + "☆".repeat(3 - stars)
			var card := PanelContainer.new()
			card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var cv := VBoxContainer.new()
			cv.add_theme_constant_override("separation", 6)
			card.add_child(cv)
			cv.add_child(UiHelpers.make_label("#%d  %s" % [int(c["index"]), String(c["title"])], 20, JugaadTheme.COL_MANGO))
			cv.add_child(UiHelpers.make_label("%s  •  %s" % [cat.capitalize(), String(c["theme"]).replace("_", " ").capitalize()], 15, JugaadTheme.COL_SAFFRON))
			cv.add_child(UiHelpers.make_label(String(c["description"]), 15, JugaadTheme.COL_MUTED))
			var st_list := SaveManager.get_discovered_styles(cid)
			var st_txt := " • Styles: %s" % ", ".join(st_list.slice(0, 2)) if not st_list.is_empty() else ""
			cv.add_child(UiHelpers.make_label("%s   Best: %d pts%s" % [star_txt, best_score, st_txt], 16, JugaadTheme.COL_CREAM))
			var go_btn := UiHelpers.make_button("Build & Solve", Vector2(180, 44), JugaadTheme.COL_NEEM if stars > 0 else JugaadTheme.COL_TERRACOTTA)
			var chal_copy: Dictionary = c.duplicate(true)
			go_btn.pressed.connect(func() -> void: GameState.start_challenge(chal_copy, "campaign"))
			cv.add_child(go_btn)
			grid.add_child(card)

	var cats := [
		["All (42)", "all"],
		["Tutorial", "tutorial"],
		["Transportation", "transportation"],
		["Construction", "construction"],
		["Mechanical", "mechanical"],
		["Survival", "survival"]
	]
	for item in cats:
		var fb := UiHelpers.make_button(item[0], Vector2(140, 44))
		var key: String = item[1]
		fb.pressed.connect(func() -> void: populate.call(key))
		filter_bar.add_child(fb)

	populate.call("all")
	return root


static func build_sandbox() -> Control:
	var root := UiHelpers.make_root_control("SandboxScreen")
	UiHelpers.make_backdrop(root, Color(0.08, 0.11, 0.19, 0.94))
	var mc := UiHelpers.make_safe_margin(root)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 16)
	mc.add_child(vbox)

	UiHelpers.make_header(vbox, "Sandbox Lab Configurator", func() -> void: GameState.navigate_to("main_menu"))

	var pc := PanelContainer.new()
	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 14)
	pc.add_child(pv)
	vbox.add_child(pc)

	var state := {"theme": "rooftop", "wind": 0.0, "rain": false, "gravity": 1.0}
	pv.add_child(UiHelpers.make_label("Select Miniature Environment:", 20, JugaadTheme.COL_SAFFRON))
	var theme_row := HBoxContainer.new()
	theme_row.add_theme_constant_override("separation", 10)
	pv.add_child(theme_row)
	var theme_lbl := UiHelpers.make_label("Selected: rooftop", 17, JugaadTheme.COL_CREAM)
	for th in ChallengeModel.THEMES:
		var tb := UiHelpers.make_button(th.replace("_", " ").capitalize(), Vector2(170, 46))
		var t_id := th
		tb.pressed.connect(func() -> void:
			state["theme"] = t_id
			theme_lbl.text = "Selected: " + t_id.replace("_", " ").capitalize()
		)
		theme_row.add_child(tb)
	pv.add_child(theme_lbl)

	var wind_lbl := UiHelpers.make_label("Wind Speed: 0.0", 18, JugaadTheme.COL_CREAM)
	pv.add_child(wind_lbl)
	var wind_sl := HSlider.new()
	wind_sl.min_value = -8.0
	wind_sl.max_value = 8.0
	wind_sl.step = 0.5
	wind_sl.value = 0.0
	wind_sl.custom_minimum_size = Vector2(400, 36)
	wind_sl.value_changed.connect(func(v: float) -> void:
		state["wind"] = v
		wind_lbl.text = "Wind Speed: %.1f" % v
	)
	pv.add_child(wind_sl)

	var grav_lbl := UiHelpers.make_label("Gravity Scale: 1.00x", 18, JugaadTheme.COL_CREAM)
	pv.add_child(grav_lbl)
	var grav_sl := HSlider.new()
	grav_sl.min_value = 0.4
	grav_sl.max_value = 1.6
	grav_sl.step = 0.1
	grav_sl.value = 1.0
	grav_sl.custom_minimum_size = Vector2(400, 36)
	grav_sl.value_changed.connect(func(v: float) -> void:
		state["gravity"] = v
		grav_lbl.text = "Gravity Scale: %.2fx" % v
	)
	pv.add_child(grav_sl)

	var rain_chk := CheckButton.new()
	rain_chk.text = "Enable Monsoon Rain"
	rain_chk.custom_minimum_size = Vector2(260, 48)
	rain_chk.toggled.connect(func(on: bool) -> void: state["rain"] = on)
	pv.add_child(rain_chk)

	var launch_btn := UiHelpers.make_button("Launch Sandbox Workshop →", Vector2(280, 56), JugaadTheme.COL_NEEM)
	launch_btn.pressed.connect(func() -> void:
		var sb_chal := ChallengeModel.default_sandbox_challenge(String(state["theme"]), float(state["wind"]), bool(state["rain"]), float(state["gravity"]))
		GameState.start_challenge(sb_chal, "sandbox")
	)
	pv.add_child(launch_btn)
	return root
