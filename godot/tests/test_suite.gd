extends SceneTree

var passed: int = 0
var failed: int = 0


func _initialize() -> void:
	OS.low_processor_usage_mode_sleep_usec = 0
	await process_frame

	var tests := [
		"test_catalog_and_challenges",
		"test_blueprint_construction_and_validation",
		"test_save_manager_atomic_and_migration",
		"test_scoring_engine",
		"test_tunnel_ccd_physics",
		"test_buoyancy_physics",
		"test_fragile_egg_physics",
		"test_android_lifecycle_and_back_navigation",
	]
	for t in tests:
		var ok: Variant = await call(t)
		if ok != true:
			failed += 1
			push_error("TEST CRASHED OR RETURNED FALSE: %s" % t)

	print("UNIT_RESULTS passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 else 0)


func assert_true(cond: bool, label: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		push_error("FAIL %s" % label)


func assert_eq(actual, expected, label: String) -> void:
	if actual == expected:
		passed += 1
	else:
		failed += 1
		push_error("FAIL %s: expected %s, got %s" % [label, str(expected), str(actual)])


func test_catalog_and_challenges() -> bool:
	var ids := ComponentCatalog.get_ordered_ids()
	assert_eq(ids.size(), 16, "16 modular components exist")
	var all_c := ChallengeRegistry.get_all()
	assert_true(all_c.size() >= 40, "At least 40 launch challenges exist (%d)" % all_c.size())
	var seen_ids := {}
	for c in all_c:
		var cid := String(c["id"])
		assert_true(not seen_ids.has(cid), "Unique challenge id: " + cid)
		seen_ids[cid] = true
		var errs := ChallengeModel.validate_challenge_def(c)
		assert_eq(errs.size(), 0, "Challenge %s valid schema (%s)" % [cid, str(errs)])
	return true


func test_blueprint_construction_and_validation() -> bool:
	var chal := ChallengeRegistry.get_by_id("tut_01_mango_ramp")
	var bp := BlueprintModel.create_empty("tut_01_mango_ramp", int(chal["seed"]), "Test Ramp")
	var p1 := bp.add_part("wooden_plank", Vector2(-1.5, 1.4), -10.0)
	var p2 := bp.add_part("bamboo_stick", Vector2(1.2, 0.8), 0.0)
	var valid_res := bp.validate_against_challenge(chal, true)
	assert_true(bool(valid_res["ok"]), "Valid blueprint passes: " + str(valid_res["errors"]))

	# Duplicate + remove test
	var hash_before := bp.canonical_hash()
	var cloned := bp.clone()
	assert_eq(cloned.canonical_hash(), hash_before, "Cloned blueprint canonical hash matches")
	bp.remove_part(String(p2["id"]))
	assert_eq(bp.parts.size(), 1, "Part removed cleanly")

	# Impossible overlap check
	bp.add_part("wooden_plank", Vector2(-1.5, 1.4), 0.0)
	var overlap_res := bp.validate_against_challenge(chal, true)
	assert_true(not bool(overlap_res["ok"]), "Impossible same-lane overlap rejected")

	# Material limit check
	var bp_over := BlueprintModel.create_empty("tut_01_mango_ramp")
	for i in range(6):
		bp_over.add_part("wooden_plank", Vector2(-4.0 + i * 1.4, 2.0), 0.0)
	var limit_res := bp_over.validate_against_challenge(chal, true)
	assert_true(not bool(limit_res["ok"]), "Inventory overflow rejected")

	# Out-of-bounds placement check
	var bp_oob := BlueprintModel.create_empty("tut_01_mango_ramp")
	bp_oob.add_part("wooden_plank", Vector2(50.0, 50.0), 0.0)
	var oob_res := bp_oob.validate_against_challenge(chal, true)
	assert_true(not bool(oob_res["ok"]), "Out-of-build-zone placement rejected")

	# Invalid link self-loop & excessive span
	var bp_link := BlueprintModel.create_empty("tut_01_mango_ramp")
	var a := bp_link.add_part("wooden_plank", Vector2(-5.0, 2.0))
	bp_link.add_link("rope", String(a["id"]), String(a["id"]))
	assert_true(not bool(bp_link.validate_against_challenge(chal, true)["ok"]), "Self-loop link rejected")
	return true


func test_save_manager_atomic_and_migration() -> bool:
	var sm: Node = root.get_node("SaveManager")
	var path := "user://test_atomic_save.json"
	var first := {"version": 1, "player_name": "Raju", "completed_challenges": {"tut_01": {"best_score": 1100}}}
	var second := {"version": 2, "player_name": "Asha", "workshop_theme": "village_ghat"}
	assert_eq(sm.save_atomic(path, first), OK, "Atomic save 1 succeeds")
	assert_eq(sm.save_atomic(path, second), OK, "Atomic save 2 creates .bak")

	var loaded: Dictionary = sm.load_json_safe(path)
	assert_eq(String(loaded.get("player_name", "")), "Asha", "Latest atomic save loads")

	# Simulate truncated primary file -> should recover from .bak
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string("{\"version\": 2, \"player_name\": \"CORRUPT")
	f.close()
	var fallback: Dictionary = sm.load_json_safe(path)
	assert_eq(String(fallback.get("player_name", "")), "Raju", "Corrupt primary falls back to .bak")

	# Migration v1 -> v2
	var migrated: Dictionary = sm.migrate_profile(first)
	assert_eq(int(migrated.get("version", 0)), 2, "Profile migrated v1 -> v2")
	assert_true(migrated.has("privacy"), "Migrated profile contains privacy dict")

	# Save & list invention
	var bp := BlueprintModel.create_empty("tut_01_mango_ramp", 1, "TestInvention")
	bp.add_part("wooden_plank", Vector2(0.0, 1.5))
	assert_eq(sm.save_invention("unit_test_slot", bp), OK, "Invention saved cleanly")
	var invs: Array = sm.list_inventions()
	assert_true(invs.size() >= 1, "Saved invention appears in list")

	for p in [path, path + ".bak", path + ".tmp", "user://inventions/unit_test_slot.json"]:
		var gp := ProjectSettings.globalize_path(p)
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(gp)
	return true


func test_scoring_engine() -> bool:
	var chal := ChallengeRegistry.get_by_id("tut_01_mango_ramp")
	var fail_score := ScoringEngine.evaluate_run(chal, {"completed": false, "elapsed_s": 10.0, "intact_ratio": 0.0, "broken_joints": 0, "parts_used": 2}, 20)
	assert_eq(int(fail_score["score"]), 0, "Incomplete run scores 0")

	var gold_score := ScoringEngine.evaluate_run(chal, {"completed": true, "elapsed_s": 5.0, "intact_ratio": 1.0, "broken_joints": 0, "parts_used": 2}, 28)
	assert_true(int(gold_score["score"]) >= 1800, "Fast frugal run earns high score (%d)" % int(gold_score["score"]))
	assert_eq(int(gold_score["stars"]), 3, "Under par time & cost earns 3 stars")

	var bp := BlueprintModel.create_empty("tut_01_mango_ramp")
	var share := ScoringEngine.format_share_summary(chal, bp, gold_score)
	assert_true(share.contains("JUGAAD"), "Share summary formatted")
	return true


func test_tunnel_ccd_physics() -> bool:
	var wall := StaticBody3D.new()
	var wcs := CollisionShape3D.new()
	var wb := BoxShape3D.new()
	wb.size = Vector3(0.25, 6.0, 2.0)
	wcs.shape = wb
	wall.add_child(wcs)
	wall.position = Vector3(5.0, 0.0, 0.0)
	root.add_child(wall)

	var ball := RigidBody3D.new()
	var bcs := CollisionShape3D.new()
	var bs := SphereShape3D.new()
	bs.radius = 0.20
	bcs.shape = bs
	ball.add_child(bcs)
	ball.gravity_scale = 0.0
	ball.continuous_cd = true
	ball.position = Vector3(0.3, 0.0, 0.0)
	ball.linear_velocity = Vector3(65.0, 0.0, 0.0)
	root.add_child(ball)

	for _i in range(25):
		await physics_frame
	var stayed_left := ball.position.x < wall.position.x + 0.1
	assert_true(stayed_left, "Fast CCD body did not tunnel thin wall (x=%.2f)" % ball.position.x)
	wall.queue_free()
	ball.queue_free()
	await process_frame
	return true


func test_buoyancy_physics() -> bool:
	var chal := ChallengeRegistry.get_by_id("const_04_floating_platform")
	var bp := BlueprintModel.create_empty("const_04_floating_platform", int(chal["seed"]))
	bp.add_part("plastic_bottle", Vector2(-1.6, 0.2), 0.0)
	bp.add_part("plastic_bottle", Vector2(0.0, 0.2), 0.0)
	bp.add_part("plastic_bottle", Vector2(1.6, 0.2), 0.0)
	bp.add_part("wooden_plank", Vector2(-1.0, 0.65), 0.0)
	bp.add_part("wooden_plank", Vector2(1.0, 0.65), 0.0)

	var sim := SimulationController.new()
	root.add_child(sim)
	sim.start_simulation(chal, bp, false)
	for _i in range(180):
		await physics_frame
	var bodies: Dictionary = sim.built_data.get("part_bodies", {})
	var afloat := true
	for rb in bodies.values():
		if (rb as RigidBody3D).position.y < -1.2:
			afloat = false
	assert_true(afloat, "Plastic bottle raft stays afloat above water bed")
	sim.stop_simulation()
	sim.queue_free()
	await process_frame
	return true


func test_fragile_egg_physics() -> bool:
	var chal := {
		"id": "test_egg",
		"title": "Egg Drop",
		"category": "survival",
		"theme": "rooftop",
		"seed": 1,
		"win_condition": ChallengeModel.WIN_SURVIVE_DURATION,
		"inventory": {"slipper": 2},
		"budget": 50,
		"time_limit_s": 5.0,
		"terrain_blocks": [{"pos": [0.0, 0.0], "size": [10.0, 1.0], "rot_deg": 0.0, "kind": "stone"}],
		"payloads": [{"id": "egg_1", "kind": "egg", "pos": [0.0, 6.0], "mass": 0.8, "fragile_impulse": 5.5}],
		"targets": [{"id": "s1", "kind": "survive_duration", "pos": [0.0, 1.5], "size": [6.0, 3.0], "duration_s": 3.0}],
	}
	var bp := BlueprintModel.create_empty("test_egg", 1)
	var sim := SimulationController.new()
	root.add_child(sim)
	var finished_box := {"done": false, "won": false}
	sim.simulation_finished.connect(func(res: Dictionary) -> void:
		finished_box["done"] = true
		finished_box["won"] = bool(res.get("completed", false))
	)
	sim.start_simulation(chal, bp, false)
	var step := 0
	while not bool(finished_box["done"]) and step < 240:
		await physics_frame
		step += 1
	assert_true(bool(finished_box["done"]) and not bool(finished_box["won"]), "Unprotected egg shatters when dropped from 6m")
	sim.stop_simulation()
	sim.queue_free()
	await process_frame
	return true


func test_android_lifecycle_and_back_navigation() -> bool:
	var mp: Node = root.get_node("MobilePlatform")
	var gs: Node = root.get_node("GameState")
	mp.apply_performance_settings()
	mp.update_safe_area()
	assert_true(mp.safe_margins.has("left"), "Safe margins initialized")

	gs.navigate_to("main_menu", {}, false)
	gs.navigate_to("challenge_select", {}, true)
	assert_eq(gs.current_screen, "challenge_select", "Navigated to challenge_select")
	var popped: bool = gs.pop_screen()
	assert_true(popped, "Back navigation popped screen stack")
	assert_eq(gs.current_screen, "main_menu", "Returned to main_menu on back")
	mp._notification(NOTIFICATION_APPLICATION_PAUSED)
	return true
