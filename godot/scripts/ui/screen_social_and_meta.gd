class_name ScreenSocialAndMeta
extends RefCounted


static func build_multiplayer_lobby(host_node: Node) -> Control:
	var root := UiHelpers.make_root_control("MultiplayerLobbyScreen")
	UiHelpers.make_backdrop(root, Color(0.08, 0.11, 0.19, 0.94))
	var mc := UiHelpers.make_safe_margin(root)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	mc.add_child(vbox)

	UiHelpers.make_header(vbox, "Competitive Jugaad, Creator Rooms & Workshop", func() -> void: GameState.navigate_to("main_menu"))

	var status_lbl := UiHelpers.make_label("Connect to the Authoritative Server for 1v1 matches, Creator Rooms, and Community Workshop.", 17, JugaadTheme.COL_SAFFRON)
	vbox.add_child(status_lbl)

	var tabs := TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(tabs)

	# TAB 1: Competitive 1v1 & Group Rooms
	var comp_tab := VBoxContainer.new()
	comp_tab.name = "Competitive & Creator Rooms"
	comp_tab.add_theme_constant_override("separation", 12)
	tabs.add_child(comp_tab)

	var create_row := HBoxContainer.new()
	create_row.add_theme_constant_override("separation", 10)
	comp_tab.add_child(create_row)

	var challenge_pick := OptionButton.new()
	challenge_pick.custom_minimum_size = Vector2(280, 48)
	for c in ChallengeRegistry.get_all():
		if String(c["category"]) != "tutorial":
			challenge_pick.add_item(String(c["title"]))
			challenge_pick.set_item_metadata(challenge_pick.item_count - 1, String(c["id"]))
	create_row.add_child(challenge_pick)

	var room_info_lbl := UiHelpers.make_label("No active room yet.", 17, JugaadTheme.COL_CREAM)

	var create_1v1 := UiHelpers.make_button("Create 1v1 / Group Match", Vector2(240, 48), JugaadTheme.COL_TERRACOTTA)
	create_1v1.pressed.connect(func() -> void:
		var cid := String(challenge_pick.get_selected_metadata())
		room_info_lbl.text = "Creating room..."
		var res: Dictionary = await ApiClient.create_room("competitive", cid, 120, {"max_players": 4})
		if bool(res.get("ok", false)):
			var rm: Dictionary = res["data"]
			GameState.active_room_id = String(rm.get("room_id", ""))
			GameState.active_room_state = rm
			room_info_lbl.text = "Room Code: %s | Challenge: %s | Phase: %s" % [String(rm.get("code", "")), cid, String(rm.get("phase", "lobby"))]
			ApiClient.connect_room_ws(GameState.active_room_id)
		else:
			room_info_lbl.text = "Offline or server unavailable: %s (Local practice still works!)" % String(res.get("error", ""))
	)
	create_row.add_child(create_1v1)

	var create_creator := UiHelpers.make_button("Host Creator Room", Vector2(220, 48), JugaadTheme.COL_NEEM)
	create_creator.pressed.connect(func() -> void:
		var cid := String(challenge_pick.get_selected_metadata())
		var res: Dictionary = await ApiClient.create_room("creator", cid, 180, {"allow_spectators": true, "max_players": 12})
		if bool(res.get("ok", false)):
			var rm: Dictionary = res["data"]
			GameState.active_room_id = String(rm.get("room_id", ""))
			GameState.active_room_state = rm
			room_info_lbl.text = "Creator Room Code: %s | Spectators Enabled | Challenge: %s" % [String(rm.get("code", "")), cid]
			ApiClient.connect_room_ws(GameState.active_room_id)
		else:
			room_info_lbl.text = "Server error: %s" % String(res.get("error", ""))
	)
	create_row.add_child(create_creator)

	var join_row := HBoxContainer.new()
	join_row.add_theme_constant_override("separation", 10)
	comp_tab.add_child(join_row)
	var code_input := LineEdit.new()
	code_input.placeholder_text = "Enter Room Code (e.g. JGD402)"
	code_input.custom_minimum_size = Vector2(260, 48)
	join_row.add_child(code_input)

	var join_btn := UiHelpers.make_button("Join Room", Vector2(150, 48))
	join_btn.pressed.connect(func() -> void:
		var code := code_input.text.strip_edges().to_upper()
		if code.is_empty():
			return
		var res: Dictionary = await ApiClient.join_room(code, false)
		if bool(res.get("ok", false)):
			var rm: Dictionary = res["data"]
			GameState.active_room_id = String(rm.get("room_id", ""))
			GameState.active_room_state = rm
			room_info_lbl.text = "Joined Room %s | Challenge: %s" % [code, String(rm.get("challenge_id", ""))]
		else:
			room_info_lbl.text = "Join failed: %s" % String(res.get("error", ""))
	)
	join_row.add_child(join_btn)

	var spec_btn := UiHelpers.make_button("Spectate Room", Vector2(170, 48))
	spec_btn.pressed.connect(func() -> void:
		var code := code_input.text.strip_edges().to_upper()
		if code.is_empty():
			return
		var res: Dictionary = await ApiClient.join_room(code, true)
		if bool(res.get("ok", false)):
			var rm: Dictionary = res["data"]
			GameState.active_room_id = String(rm.get("room_id", ""))
			GameState.active_room_state = rm
			room_info_lbl.text = "Spectating Room %s | Players: %d" % [code, (rm.get("players", []) as Array).size()]
		else:
			room_info_lbl.text = "Spectate failed: %s" % String(res.get("error", ""))
	)
	join_row.add_child(spec_btn)

	var enter_build := UiHelpers.make_button("Enter Active Room Build Phase →", Vector2(300, 52), JugaadTheme.COL_SAFFRON)
	enter_build.pressed.connect(func() -> void:
		var cid := String(GameState.active_room_state.get("challenge_id", challenge_pick.get_selected_metadata()))
		var ch := ChallengeRegistry.get_by_id(cid)
		if ch.is_empty():
			ch = ChallengeRegistry.get_by_id("trans_01_mango_river")
		GameState.start_challenge(ch, "competitive")
	)
	comp_tab.add_child(room_info_lbl)

	var room_act_row := HBoxContainer.new()
	room_act_row.add_theme_constant_override("separation", 10)
	comp_tab.add_child(room_act_row)
	room_act_row.add_child(enter_build)

	var copy_code_btn := UiHelpers.make_button("Copy Room Code", Vector2(180, 52))
	copy_code_btn.pressed.connect(func() -> void:
		var rcode := String(GameState.active_room_state.get("code", ""))
		if rcode.is_empty():
			GameState.show_toast("Create or join a room first!", true)
		else:
			DisplayServer.clipboard_set(rcode)
			GameState.show_toast("Copied room code: " + rcode, false)
	)
	room_act_row.add_child(copy_code_btn)

	comp_tab.add_child(UiHelpers.make_label("Live Creator Room Scoreboard & Replays:", 18, JugaadTheme.COL_SAFFRON))
	var room_scroll := ScrollContainer.new()
	room_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	comp_tab.add_child(room_scroll)
	var room_board := VBoxContainer.new()
	room_board.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	room_board.add_theme_constant_override("separation", 8)
	room_scroll.add_child(room_board)

	var refresh_room_board := func(rm_state: Dictionary) -> void:
		if not is_instance_valid(room_board):
			return
		for c in room_board.get_children():
			c.queue_free()
		var players: Array = rm_state.get("players", [])
		if players.is_empty():
			room_board.add_child(UiHelpers.make_label("Join or create a room to see live submissions & watch replays.", 16, JugaadTheme.COL_MUTED))
			return
		var rid := String(rm_state.get("room_id", GameState.active_room_id))
		var rcid := String(rm_state.get("challenge_id", "trans_01_mango_river"))
		for pl in players:
			if not (pl is Dictionary):
				continue
			var pcard := PanelContainer.new()
			var prow := HBoxContainer.new()
			prow.add_theme_constant_override("separation", 10)
			pcard.add_child(prow)
			var pname := String(pl.get("display_name", "Maker"))
			var role := String(pl.get("role", "player"))
			var sc: Variant = pl.get("verified_score", null)
			var stat_txt := "%s (%s) — %s" % [pname, role, ("%d pts • %s • %.2fs" % [int(sc), String(pl.get("medal", "")), float(pl.get("elapsed_s", 0.0))]) if sc != null else "Building..."]
			var lbl := UiHelpers.make_label(stat_txt, 17, JugaadTheme.COL_CREAM)
			lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			prow.add_child(lbl)
			if sc != null:
				var watch_b := UiHelpers.make_button("Watch", Vector2(105, 42), JugaadTheme.COL_NEEM)
				var uid := String(pl.get("user_id", ""))
				watch_b.pressed.connect(func() -> void:
					var rr: Dictionary = await ApiClient.fetch_room_replay(rid, uid)
					if bool(rr.get("ok", false)) and is_instance_valid(host_node) and host_node.get("workspace") != null:
						var rdata: Dictionary = rr["data"]
						var ch := ChallengeRegistry.get_by_id(String(rdata.get("challenge_id", rcid)))
						if not ch.is_empty():
							GameState.start_challenge(ch, "competitive")
							(host_node.get("workspace") as ConstructionWorkspace).start_replay_playback(rdata.get("replay", {}))
					else:
						GameState.show_toast("Replay unavailable: %s" % String(rr.get("error", "")), true)
				)
				prow.add_child(watch_b)
			room_board.add_child(pcard)

	var on_room_ws := func(evt: Dictionary) -> void:
		if not is_instance_valid(room_board):
			return
		if evt.has("room") and evt["room"] is Dictionary:
			GameState.active_room_state = evt["room"]
			refresh_room_board.call(GameState.active_room_state)
	ApiClient.room_event_received.connect(on_room_ws)
	refresh_room_board.call(GameState.active_room_state)

	# TAB 2: Community Workshop
	var ws_tab := VBoxContainer.new()
	ws_tab.name = "Community Workshop"
	ws_tab.add_theme_constant_override("separation", 10)
	tabs.add_child(ws_tab)

	var code_imp_row := HBoxContainer.new()
	code_imp_row.add_theme_constant_override("separation", 10)
	ws_tab.add_child(code_imp_row)
	var share_code_in := LineEdit.new()
	share_code_in.placeholder_text = "Paste friend's JGD1:... blueprint code..."
	share_code_in.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	share_code_in.custom_minimum_size = Vector2(280, 44)
	code_imp_row.add_child(share_code_in)
	var load_code_btn := UiHelpers.make_button("Load Share Code", Vector2(180, 44), JugaadTheme.COL_SAFFRON)
	load_code_btn.pressed.connect(func() -> void:
		var bp := BlueprintModel.from_share_code(share_code_in.text)
		if bp == null:
			GameState.show_toast("Invalid JGD1 share code!", true)
			return
		var ch := ChallengeRegistry.get_by_id(bp.challenge_id)
		if ch.is_empty():
			ch = ChallengeModel.default_sandbox_challenge()
		GameState.start_challenge(ch, "workshop", bp)
	)
	code_imp_row.add_child(load_code_btn)

	var ws_bar := HBoxContainer.new()
	ws_bar.add_theme_constant_override("separation", 10)
	ws_tab.add_child(ws_bar)
	var search_in := LineEdit.new()
	search_in.placeholder_text = "Search moderated workshop inventions..."
	search_in.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	search_in.custom_minimum_size = Vector2(280, 48)
	ws_bar.add_child(search_in)
	var refresh_ws := UiHelpers.make_button("Refresh", Vector2(140, 48))
	ws_bar.add_child(refresh_ws)

	var ws_scroll := ScrollContainer.new()
	ws_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	ws_tab.add_child(ws_scroll)
	var ws_list := VBoxContainer.new()
	ws_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ws_list.add_theme_constant_override("separation", 10)
	ws_scroll.add_child(ws_list)

	var load_ws := func() -> void:
		for ch in ws_list.get_children():
			ch.queue_free()
		var res: Dictionary = await ApiClient.list_workshop(search_in.text.strip_edges())
		if not bool(res.get("ok", false)):
			ws_list.add_child(UiHelpers.make_label("Workshop offline or unreachable (%s). Local saved inventions remain available in Profile." % String(res.get("error", "")), 17, JugaadTheme.COL_MUTED))
			return
		var items: Array = res["data"].get("items", [])
		if items.is_empty():
			ws_list.add_child(UiHelpers.make_label("No workshop blueprints published yet. Save & publish one from Results!", 17, JugaadTheme.COL_MUTED))
			return
		for it in items:
			if not (it is Dictionary):
				continue
			var card := PanelContainer.new()
			var cv := HBoxContainer.new()
			cv.add_theme_constant_override("separation", 12)
			card.add_child(cv)
			var info_v := VBoxContainer.new()
			info_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			info_v.add_child(UiHelpers.make_label("%s (v%d) by %s" % [String(it.get("title", "Invention")), int(it.get("version", 1)), String(it.get("author_name", "Maker"))], 19, JugaadTheme.COL_MANGO))
			info_v.add_child(UiHelpers.make_label(String(it.get("description", "")), 15, JugaadTheme.COL_CREAM))
			cv.add_child(info_v)

			var imp_btn := UiHelpers.make_button("Import", Vector2(120, 46), JugaadTheme.COL_NEEM)
			var item_copy: Dictionary = it.duplicate(true)
			imp_btn.pressed.connect(func() -> void:
				var payload: Dictionary = item_copy.get("payload", {})
				var bp := BlueprintModel.from_dict(payload)
				var ch := ChallengeRegistry.get_by_id(bp.challenge_id)
				if ch.is_empty():
					ch = ChallengeModel.default_sandbox_challenge()
				GameState.start_challenge(ch, "workshop", bp)
			)
			cv.add_child(imp_btn)

			var rep_btn := UiHelpers.make_button("Report", Vector2(110, 46), JugaadTheme.COL_TERRACOTTA)
			var iid := String(it.get("id", ""))
			rep_btn.pressed.connect(func() -> void:
				await ApiClient.report_workshop_item(iid, "inappropriate_or_broken")
				GameState.show_toast("Reported for moderator review.", false)
			)
			cv.add_child(rep_btn)
			ws_list.add_child(card)

	refresh_ws.pressed.connect(load_ws)
	host_node.call_deferred("add_child", Timer.new()) # keeps callable alive cleanly
	load_ws.call()
	return root


static func build_rankings() -> Control:
	var root := UiHelpers.make_root_control("RankingsScreen")
	UiHelpers.make_backdrop(root, Color(0.08, 0.11, 0.19, 0.94))
	var mc := UiHelpers.make_safe_margin(root)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	mc.add_child(vbox)

	UiHelpers.make_header(vbox, "Rankings — Daily & Seasonal Jugaad", func() -> void:
		if not GameState.pop_screen():
			GameState.navigate_to("main_menu")
	)

	var mode_row := HBoxContainer.new()
	mode_row.add_theme_constant_override("separation", 10)
	vbox.add_child(mode_row)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 8)
	scroll.add_child(list)

	var load_board := func(scope: String) -> void:
		for ch in list.get_children():
			ch.queue_free()
		var res: Dictionary = await ApiClient.fetch_leaderboard(scope)
		if bool(res.get("ok", false)):
			var rows: Array = res["data"].get("entries", [])
			if rows.is_empty():
				list.add_child(UiHelpers.make_label("No verified entries on %s board yet." % scope, 18, JugaadTheme.COL_MUTED))
			else:
				var rank := 1
				for r in rows:
					var pc := PanelContainer.new()
					var rrow := HBoxContainer.new()
					rrow.add_theme_constant_override("separation", 10)
					pc.add_child(rrow)
					var rl := UiHelpers.make_label("#%d   %s   —   %d pts   (%.2fs, Cost %d, %s)" % [
						rank,
						String(r.get("display_name", "Maker")),
						int(r.get("score", 0)),
						float(r.get("elapsed_s", 0.0)),
						int(r.get("cost", 0)),
						String(r.get("medal", "Gold"))
					], 18, JugaadTheme.COL_CREAM)
					rl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
					rrow.add_child(rl)
					var eid := String(r.get("id", ""))
					var rscope := scope
					var watch_lb := UiHelpers.make_button("Watch", Vector2(100, 40), JugaadTheme.COL_SAFFRON)
					watch_lb.pressed.connect(func() -> void:
						var rr: Dictionary = await ApiClient.fetch_leaderboard_replay(rscope, eid)
						if bool(rr.get("ok", false)):
							var d: Dictionary = rr["data"]
							var bp := BlueprintModel.from_dict(d.get("blueprint", {}))
							var ch := ChallengeRegistry.get_by_id(String(d.get("challenge_id", bp.challenge_id)))
							if not ch.is_empty():
								GameState.start_challenge(ch, "campaign", bp)
								GameState.show_toast("Loaded winning blueprint!", false)
						else:
							GameState.show_toast("Replay unavailable.", true)
					)
					rrow.add_child(watch_lb)
					list.add_child(pc)
					rank += 1
		else:
			list.add_child(UiHelpers.make_label("Offline mode — showing your local Personal Records:", 18, JugaadTheme.COL_SAFFRON))
			var comp: Dictionary = SaveManager.profile.get("completed_challenges", {})
			for cid in comp.keys():
				var rec: Dictionary = comp[cid]
				list.add_child(UiHelpers.make_label("%s: %d pts | %s | %.2fs" % [cid, int(rec.get("best_score", 0)), String(rec.get("medal", "")), float(rec.get("best_time_s", 0.0))], 17, JugaadTheme.COL_CREAM))

	var b_daily := UiHelpers.make_button("Daily Jugaad Board", Vector2(210, 46))
	b_daily.pressed.connect(func() -> void: load_board.call("daily"))
	mode_row.add_child(b_daily)
	var b_season := UiHelpers.make_button("Seasonal Competitive", Vector2(220, 46))
	b_season.pressed.connect(func() -> void: load_board.call("seasonal"))
	mode_row.add_child(b_season)

	load_board.call("daily")
	return root


static func build_profile() -> Control:
	var root := UiHelpers.make_root_control("ProfileScreen")
	UiHelpers.make_backdrop(root, Color(0.08, 0.11, 0.19, 0.94))
	var mc := UiHelpers.make_safe_margin(root)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	mc.add_child(vbox)

	UiHelpers.make_header(vbox, "Maker Profile, Collection & Workshop Themes", func() -> void:
		if not GameState.pop_screen():
			GameState.navigate_to("main_menu")
	)

	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 10)
	vbox.add_child(name_row)
	var name_edit := LineEdit.new()
	name_edit.text = String(SaveManager.profile.get("player_name", "Maker"))
	name_edit.custom_minimum_size = Vector2(260, 48)
	name_row.add_child(name_edit)
	var save_name := UiHelpers.make_button("Save Name", Vector2(150, 48), JugaadTheme.COL_NEEM)
	save_name.pressed.connect(func() -> void:
		SaveManager.profile["player_name"] = name_edit.text.strip_edges().left(24)
		SaveManager.save_profile()
		GameState.show_toast("Profile name saved.", false)
	)
	name_row.add_child(save_name)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(scroll)
	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 14)
	scroll.add_child(body)

	# Cosmetic Workshop Themes
	body.add_child(UiHelpers.make_label("Workshop Customizations (Earned by Playing):", 22, JugaadTheme.COL_MANGO))
	var th_row := HBoxContainer.new()
	th_row.add_theme_constant_override("separation", 10)
	body.add_child(th_row)
	for tid in GameState.WORKSHOP_THEMES.keys():
		var info: Dictionary = GameState.WORKSHOP_THEMES[tid]
		var unlocked := GameState.is_theme_unlocked(String(tid))
		var b := UiHelpers.make_button(String(info["name"]) if unlocked else "%s (Clear %d)" % [String(info["name"]), int(info["unlock_req"])], Vector2(210, 48))
		b.disabled = not unlocked
		var th_key := String(tid)
		b.pressed.connect(func() -> void:
			SaveManager.profile["workshop_theme"] = th_key
			SaveManager.save_profile()
			GameState.show_toast("Workshop theme equipped: " + String(info["name"]), false)
		)
		th_row.add_child(b)

	# Achievements
	body.add_child(UiHelpers.make_label("Achievements:", 22, JugaadTheme.COL_MANGO))
	var earned: Array = SaveManager.profile.get("achievements", [])
	for aid in GameState.ACHIEVEMENTS_META.keys():
		var meta: Dictionary = GameState.ACHIEVEMENTS_META[aid]
		var ok := earned.has(aid)
		body.add_child(UiHelpers.make_label("%s %s — %s" % ["[UNLOCKED]" if ok else "[LOCKED]", String(meta["title"]), String(meta["desc"])], 16, JugaadTheme.COL_NEEM if ok else JugaadTheme.COL_MUTED))

	# Saved Inventions
	body.add_child(UiHelpers.make_label("Saved Inventions:", 22, JugaadTheme.COL_MANGO))
	var invs := SaveManager.list_inventions()
	if invs.is_empty():
		body.add_child(UiHelpers.make_label("No saved inventions yet. Save one from Results or the Workspace!", 16, JugaadTheme.COL_MUTED))
	else:
		for inv in invs:
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 10)
			row.add_child(UiHelpers.make_label("%s (%s)" % [String(inv.get("title", "Invention")), String(inv.get("challenge_id", ""))], 17, JugaadTheme.COL_CREAM))
			var load_btn := UiHelpers.make_button("Open", Vector2(110, 42), JugaadTheme.COL_SAFFRON)
			var inv_copy := inv.duplicate(true)
			load_btn.pressed.connect(func() -> void:
				var bp := BlueprintModel.from_dict(inv_copy)
				var ch := ChallengeRegistry.get_by_id(bp.challenge_id)
				if ch.is_empty():
					ch = ChallengeModel.default_sandbox_challenge()
				GameState.start_challenge(ch, "campaign", bp)
			)
			row.add_child(load_btn)
			body.add_child(row)
	return root


static func build_settings() -> Control:
	var root := UiHelpers.make_root_control("SettingsScreen")
	UiHelpers.make_backdrop(root, Color(0.08, 0.11, 0.19, 0.94))
	var mc := UiHelpers.make_safe_margin(root)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	mc.add_child(vbox)

	UiHelpers.make_header(vbox, "Settings — Audio, Graphics & Server", func() -> void:
		if not GameState.pop_screen():
			GameState.navigate_to("main_menu")
	)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(scroll)

	var pc := PanelContainer.new()
	pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 12)
	pc.add_child(pv)
	scroll.add_child(pc)

	for pair in [
		["Music Volume", "music_volume"],
		["SFX Volume", "sfx_volume"],
		["Ambience Volume", "ambience_volume"],
		["UI Sounds Volume", "ui_volume"]
	]:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		var lbl := UiHelpers.make_label(pair[0], 18, JugaadTheme.COL_CREAM, false)
		lbl.custom_minimum_size = Vector2(220, 0)
		row.add_child(lbl)
		var sl := HSlider.new()
		sl.min_value = 0.0
		sl.max_value = 1.0
		sl.step = 0.05
		sl.value = float(SaveManager.settings.get(pair[1], 0.8))
		sl.custom_minimum_size = Vector2(300, 34)
		var skey: String = pair[1]
		sl.value_changed.connect(func(v: float) -> void:
			SaveManager.settings[skey] = v
			AudioManager.apply_settings()
			SaveManager.save_settings()
		)
		row.add_child(sl)
		pv.add_child(row)

	pv.add_child(UiHelpers.make_label("Graphics & Frame Rate Target:", 20, JugaadTheme.COL_MANGO))
	var qrow := HBoxContainer.new()
	qrow.add_theme_constant_override("separation", 10)
	pv.add_child(qrow)
	for q in [["Eco (30 FPS)", "eco", 30], ["Balanced (60 FPS)", "balanced", 60], ["High (60 FPS + MSAA)", "high", 60]]:
		var qb := UiHelpers.make_button(q[0], Vector2(210, 48))
		var qid: String = q[1]
		var fps: int = q[2]
		qb.pressed.connect(func() -> void:
			SaveManager.settings["quality_preset"] = qid
			SaveManager.settings["target_fps"] = fps
			SaveManager.save_settings()
			MobilePlatform.apply_performance_settings()
			GameState.show_toast("Applied %s quality" % qid.capitalize(), false)
		)
		qrow.add_child(qb)

	var hap_chk := CheckButton.new()
	hap_chk.text = "Touch Haptics (subtle vibration on snap & victory)"
	hap_chk.button_pressed = bool(SaveManager.settings.get("haptics_enabled", true))
	hap_chk.custom_minimum_size = Vector2(400, 48)
	hap_chk.toggled.connect(func(on: bool) -> void:
		SaveManager.settings["haptics_enabled"] = on
		SaveManager.save_settings()
	)
	pv.add_child(hap_chk)

	var url_row := HBoxContainer.new()
	url_row.add_theme_constant_override("separation", 10)
	pv.add_child(url_row)
	var url_lbl := UiHelpers.make_label("Backend Server URL:", 18, JugaadTheme.COL_CREAM, false)
	url_lbl.custom_minimum_size = Vector2(220, 0)
	url_row.add_child(url_lbl)
	var url_in := LineEdit.new()
	url_in.text = String(SaveManager.settings.get("server_url", "http://127.0.0.1:8787"))
	url_in.custom_minimum_size = Vector2(360, 46)
	url_row.add_child(url_in)
	var url_save := UiHelpers.make_button("Save URL", Vector2(140, 46))
	url_save.pressed.connect(func() -> void:
		SaveManager.settings["server_url"] = url_in.text.strip_edges()
		SaveManager.save_settings()
		GameState.show_toast("Server URL updated.", false)
	)
	url_row.add_child(url_save)
	return root


static func build_accessibility(on_theme_refresh: Callable) -> Control:
	var root := UiHelpers.make_root_control("AccessibilityScreen")
	UiHelpers.make_backdrop(root, Color(0.08, 0.11, 0.19, 0.94))
	var mc := UiHelpers.make_safe_margin(root)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	mc.add_child(vbox)

	UiHelpers.make_header(vbox, "Accessibility", func() -> void:
		if not GameState.pop_screen():
			GameState.navigate_to("main_menu")
	)

	var pc := PanelContainer.new()
	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 14)
	pc.add_child(pv)
	vbox.add_child(pc)

	var red_chk := CheckButton.new()
	red_chk.text = "Reduced Motion (disables camera shake and background particle motion)"
	red_chk.button_pressed = bool(SaveManager.settings.get("reduced_motion", false))
	red_chk.custom_minimum_size = Vector2(400, 48)
	red_chk.toggled.connect(func(on: bool) -> void:
		SaveManager.settings["reduced_motion"] = on
		SaveManager.save_settings()
	)
	pv.add_child(red_chk)

	var cb_chk := CheckButton.new()
	cb_chk.text = "Color-Independent Shape & Label Cues (shows material type tags everywhere)"
	cb_chk.button_pressed = bool(SaveManager.settings.get("colorblind_cues", false))
	cb_chk.custom_minimum_size = Vector2(400, 48)
	cb_chk.toggled.connect(func(on: bool) -> void:
		SaveManager.settings["colorblind_cues"] = on
		SaveManager.save_settings()
	)
	pv.add_child(cb_chk)

	var shake_lbl := UiHelpers.make_label("Screen Shake Intensity: %d%%" % int(round(float(SaveManager.settings.get("shake_strength", 1.0)) * 100.0)), 18, JugaadTheme.COL_CREAM)
	pv.add_child(shake_lbl)
	var shake_sl := HSlider.new()
	shake_sl.min_value = 0.0
	shake_sl.max_value = 1.0
	shake_sl.step = 0.1
	shake_sl.value = float(SaveManager.settings.get("shake_strength", 1.0))
	shake_sl.custom_minimum_size = Vector2(360, 34)
	shake_sl.value_changed.connect(func(v: float) -> void:
		SaveManager.settings["shake_strength"] = v
		shake_lbl.text = "Screen Shake Intensity: %d%%" % int(round(v * 100.0))
		SaveManager.save_settings()
	)
	pv.add_child(shake_sl)

	var scale_lbl := UiHelpers.make_label("UI Text Scale: %.2fx" % float(SaveManager.settings.get("ui_scale", 1.0)), 18, JugaadTheme.COL_CREAM)
	pv.add_child(scale_lbl)
	var scale_sl := HSlider.new()
	scale_sl.min_value = 0.85
	scale_sl.max_value = 1.30
	scale_sl.step = 0.05
	scale_sl.value = float(SaveManager.settings.get("ui_scale", 1.0))
	scale_sl.custom_minimum_size = Vector2(360, 34)
	scale_sl.value_changed.connect(func(v: float) -> void:
		SaveManager.settings["ui_scale"] = v
		scale_lbl.text = "UI Text Scale: %.2fx" % v
		SaveManager.save_settings()
		on_theme_refresh.call()
	)
	pv.add_child(scale_sl)
	return root


static func build_privacy() -> Control:
	var root := UiHelpers.make_root_control("PrivacyScreen")
	UiHelpers.make_backdrop(root, Color(0.08, 0.11, 0.19, 0.94))
	var mc := UiHelpers.make_safe_margin(root)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	mc.add_child(vbox)

	UiHelpers.make_header(vbox, "Privacy & Account Controls", func() -> void:
		if not GameState.pop_screen():
			GameState.navigate_to("main_menu")
	)

	var pc := PanelContainer.new()
	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 12)
	pc.add_child(pv)
	vbox.add_child(pc)

	pv.add_child(UiHelpers.make_label("Offline Play Guarantee: Campaign, Sandbox, and Local Saves work 100% offline with zero account or personal telemetry.", 17, JugaadTheme.COL_CREAM))
	var priv: Dictionary = SaveManager.profile.get("privacy", {})
	var off_chk := CheckButton.new()
	off_chk.text = "Strict Offline Mode (blocks all network calls to leaderboards & multiplayer)"
	off_chk.button_pressed = bool(priv.get("offline_only", false))
	off_chk.custom_minimum_size = Vector2(400, 48)
	off_chk.toggled.connect(func(on: bool) -> void:
		SaveManager.profile["privacy"]["offline_only"] = on
		SaveManager.save_profile()
	)
	pv.add_child(off_chk)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 12)
	pv.add_child(btn_row)

	var sync_btn := UiHelpers.make_button("Sync Profile to Cloud", Vector2(220, 48), JugaadTheme.COL_NEEM)
	sync_btn.pressed.connect(func() -> void:
		var res: Dictionary = await ApiClient.sync_profile_cloud(SaveManager.profile)
		GameState.show_toast("Cloud sync complete." if bool(res.get("ok", false)) else "Sync failed: %s" % String(res.get("error", "")), not bool(res.get("ok", false)))
	)
	btn_row.add_child(sync_btn)

	var del_btn := UiHelpers.make_button("Reset Local & Cloud Account Data", Vector2(280, 48), JugaadTheme.COL_TERRACOTTA)
	del_btn.pressed.connect(func() -> void:
		await ApiClient.delete_cloud_account()
		SaveManager.reset_all_local_data()
		GameState.show_toast("All local and cloud profile data cleared.", false)
	)
	btn_row.add_child(del_btn)
	return root


static func build_credits() -> Control:
	var root := UiHelpers.make_root_control("CreditsScreen")
	UiHelpers.make_backdrop(root, Color(0.08, 0.11, 0.19, 0.94))
	var mc := UiHelpers.make_safe_margin(root)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	mc.add_child(vbox)

	UiHelpers.make_header(vbox, "Credits, Licensing & Support", func() -> void:
		if not GameState.pop_screen():
			GameState.navigate_to("main_menu")
	)

	var pc := PanelContainer.new()
	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 10)
	pc.add_child(pv)
	vbox.add_child(pc)

	pv.add_child(UiHelpers.make_label("JUGAAD — Make It Work (v1.0.0)", 26, JugaadTheme.COL_MANGO))
	pv.add_child(UiHelpers.make_label("Ruleset Version: " + ScoringEngine.RULESET_VERSION, 17, JugaadTheme.COL_SAFFRON))
	pv.add_child(UiHelpers.make_label("Built with Godot Engine 4.7.2 & Jolt Physics (MIT License).", 17, JugaadTheme.COL_CREAM))
	pv.add_child(UiHelpers.make_label("All 3D diorama props, 16 modular contraption meshes, icons, and Indian-percussion music/Foley audio are 100% original project assets.", 17, JugaadTheme.COL_CREAM))
	pv.add_child(UiHelpers.make_label("Support & Bug Reports: https://github.com/manasvignesh/Jugaad/issues", 17, JugaadTheme.COL_MUTED))
	return root
