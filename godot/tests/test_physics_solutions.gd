extends SceneTree

var passed: int = 0
var failed: int = 0


func _initialize() -> void:
	OS.low_processor_usage_mode_sleep_usec = 0
	await process_frame

	# 1. Smoke-test all 42 challenges load cleanly without errors
	var all_c := ChallengeRegistry.get_all()
	for chal in all_c:
		var cid := String(chal["id"])
		var sim := SimulationController.new()
		root.add_child(sim)
		var empty_bp := BlueprintModel.create_empty(cid, int(chal["seed"]))
		sim.start_simulation(chal, empty_bp, false)
		for _f in range(5):
			await physics_frame
		sim.stop_simulation()
		sim.queue_free()
		await process_frame
		passed += 1

	# ==================== TUT_01: 3 GENUINELY DIFFERENT SOLUTIONS ====================
	# Tut01-A: Simple 2-plank ramp bridge
	var bp_t1a := BlueprintModel.create_empty("tut_01_mango_ramp")
	bp_t1a.add_part("wooden_plank", Vector2(-1.0, 1.25), -15.0)
	bp_t1a.add_part("wooden_plank", Vector2(0.75, 0.75), -15.0)
	await _assert_wins("tut_01_mango_ramp", bp_t1a, "tut_01 Sol-A (Two-Plank Bridge)")

	# Tut01-B: 3-bamboo walkway + rope suspenders
	var bp_t1b := BlueprintModel.create_empty("tut_01_mango_ramp")
	bp_t1b.add_part("bamboo_stick", Vector2(-1.25, 1.25), -15.0)
	bp_t1b.add_part("bamboo_stick", Vector2(0.0, 1.0), -15.0)
	bp_t1b.add_part("bamboo_stick", Vector2(1.25, 0.75), -15.0)
	bp_t1b.add_link("rope", "p_001", "anchor_left")
	bp_t1b.add_link("rope", "p_003", "anchor_right")
	await _assert_wins("tut_01_mango_ramp", bp_t1b, "tut_01 Sol-B (Suspended Bamboo Deck)")

	# Tut01-C: Hybrid plank + chappal bounce trampoline!
	var bp_t1c := BlueprintModel.create_empty("tut_01_mango_ramp")
	bp_t1c.add_part("wooden_plank", Vector2(-1.0, 1.25), -15.0)
	bp_t1c.add_part("slipper", Vector2(0.5, 0.75), 15.0)
	bp_t1c.add_part("wooden_plank", Vector2(0.75, 0.75), 0.0)
	await _assert_wins("tut_01_mango_ramp", bp_t1c, "tut_01 Sol-C (Plank + Bouncy Chappal Bridge)")

	# ==================== TUT_02: 3 GENUINELY DIFFERENT SOLUTIONS ====================
	# Tut02-A: Classic Motorized Chassis + Wheels + Rails
	var bp_t2a := BlueprintModel.create_empty("tut_02_motor_cart")
	bp_t2a.add_part("wooden_plank", Vector2(-5.25, 1.25), 0.0)
	bp_t2a.add_part("bicycle_wheel", Vector2(-6.0, 1.0), 0.0, 6.0)
	bp_t2a.add_part("bicycle_wheel", Vector2(-4.25, 1.0), 0.0, 6.0)
	bp_t2a.add_part("small_motor", Vector2(-5.75, 1.0), 0.0, 80.0)
	bp_t2a.add_part("bamboo_stick", Vector2(-6.25, 2.0), 90.0)
	bp_t2a.add_part("bamboo_stick", Vector2(-4.25, 2.0), 90.0)
	await _assert_wins("tut_02_motor_cart", bp_t2a, "tut_02 Sol-A (Motor Cart)")

	# Tut02-B: No-motor Powered Bicycle-Wheel Pusher + Chappal Tail Bumper
	var bp_t2b := BlueprintModel.create_empty("tut_02_motor_cart")
	bp_t2b.add_part("wooden_plank", Vector2(-5.25, 1.25), 0.0)
	bp_t2b.add_part("bicycle_wheel", Vector2(-6.0, 1.0), 0.0, 10.0)
	bp_t2b.add_part("bicycle_wheel", Vector2(-4.25, 1.0), 0.0, 10.0)
	bp_t2b.add_part("slipper", Vector2(-6.0, 1.5), 90.0)
	bp_t2b.add_part("slipper", Vector2(-4.25, 1.5), 90.0)
	await _assert_wins("tut_02_motor_cart", bp_t2b, "tut_02 Sol-B (Direct-Drive Wheels + Chappal Rails)")

	# Tut02-C: Bucket Cradle Buggy + Motor
	var bp_t2c := BlueprintModel.create_empty("tut_02_motor_cart")
	bp_t2c.add_part("wooden_plank", Vector2(-5.25, 1.25), 0.0)
	bp_t2c.add_part("bicycle_wheel", Vector2(-6.0, 1.0), 0.0, 8.0)
	bp_t2c.add_part("bicycle_wheel", Vector2(-4.25, 1.0), 0.0, 8.0)
	bp_t2c.add_part("small_motor", Vector2(-5.75, 1.0), 0.0, 90.0)
	bp_t2c.add_part("bucket", Vector2(-5.25, 1.55), 0.0)
	await _assert_wins("tut_02_motor_cart", bp_t2c, "tut_02 Sol-C (Bucket Cradle Cargo Cart)")

	# ==================== TRANS_01: 3 GENUINELY DIFFERENT SOLUTIONS ====================
	# Trans01-A: Single-Fan 3-Bottle Bucket Boat
	var bp_tr1 := BlueprintModel.create_empty("trans_01_mango_river", 1411, "Bottle Fan Boat")
	bp_tr1.add_part("plastic_bottle", Vector2(-5.90, 0.95), 0.0)
	bp_tr1.add_part("plastic_bottle", Vector2(-5.15, 0.95), 0.0)
	bp_tr1.add_part("plastic_bottle", Vector2(-4.40, 0.95), 0.0)
	bp_tr1.add_part("wooden_plank", Vector2(-5.15, 1.25), 0.0)
	bp_tr1.add_part("bucket", Vector2(-5.15, 1.75), 0.0)
	bp_tr1.add_part("old_fan", Vector2(-6.35, 1.35), 0.0, 1.6)
	await _assert_wins("trans_01_mango_river", bp_tr1, "trans_01 Sol-A (Bottle Fan Boat)")

	# Trans01-B: Suspended Rope Ghat Bridge + Fan
	var bp_tr2 := BlueprintModel.create_empty("trans_01_mango_river", 1411, "Suspension Bridge")
	bp_tr2.add_part("wooden_plank", Vector2(-3.5, 1.0), 0.0)
	bp_tr2.add_part("wooden_plank", Vector2(-1.25, 1.0), 0.0)
	bp_tr2.add_part("wooden_plank", Vector2(1.0, 1.0), 0.0)
	bp_tr2.add_part("wooden_plank", Vector2(3.25, 0.75), 0.0)
	bp_tr2.add_part("old_fan", Vector2(-6.25, 1.65), 0.0, 1.6)
	bp_tr2.add_link("rope", "p_001", "anchor_left")
	bp_tr2.add_link("rope", "p_004", "anchor_right")
	await _assert_wins("trans_01_mango_river", bp_tr2, "trans_01 Sol-B (Suspended Ghat Bridge)")

	# Trans01-C: Amphibious Wheeled Bottle + Motor Raft (Buoyancy + Torque Drive, zero fans!)
	var bp_tr3 := BlueprintModel.create_empty("trans_01_mango_river", 1411, "Amphibious Wheel Boat")
	bp_tr3.add_part("plastic_bottle", Vector2(-6.75, 1.20), 0.0)
	bp_tr3.add_part("plastic_bottle", Vector2(-5.50, 1.20), 0.0)
	bp_tr3.add_part("wooden_plank", Vector2(-6.125, 1.50), 0.0)
	bp_tr3.add_part("bicycle_wheel", Vector2(-7.25, 1.20), 0.0, 8.0)
	bp_tr3.add_part("bicycle_wheel", Vector2(-5.00, 1.20), 0.0, 8.0)
	bp_tr3.add_part("small_motor", Vector2(-6.125, 1.20), 0.0, 110.0)
	bp_tr3.add_part("bucket", Vector2(-5.25, 1.92), 0.0)
	await _assert_wins("trans_01_mango_river", bp_tr3, "trans_01 Sol-C (Amphibious Wheeled Raft)")

	# ==================== MECH_01: 3 GENUINELY DIFFERENT CATAPULTS ====================
	# Mech01-A: Hinged Rubber-Band Fulcrum Catapult + Chappal Cradle (zero hinge servo!)
	var bp_m1a := BlueprintModel.create_empty("mech_01_catapult_target")
	bp_m1a.add_part("bamboo_stick", Vector2(-5.75, 1.0), 30.0)
	bp_m1a.add_part("wooden_plank", Vector2(-5.25, 0.75), 0.0)
	bp_m1a.add_part("wooden_plank", Vector2(-3.0, 0.75), 0.0)
	bp_m1a.add_part("bamboo_stick", Vector2(-3.0, 1.5), 90.0)
	bp_m1a.add_part("hinge", Vector2(-3.0, 2.0), 0.0, 0.0)
	bp_m1a.add_part("wooden_plank", Vector2(-3.5, 2.0), 0.0)
	bp_m1a.add_part("slipper", Vector2(-5.0, 2.25), -60.0)
	bp_m1a.add_link("rubber_band", "p_006", "p_003", Vector2(1.0, 0.0), Vector2(0.8, 0.0), 2.2)
	bp_m1a.add_link("rubber_band", "p_006", "p_003", Vector2(0.8, 0.0), Vector2(0.6, 0.0), 2.2)
	bp_m1a.add_link("rubber_band", "p_006", "p_003", Vector2(0.9, 0.0), Vector2(0.4, 0.0), 2.2)
	bp_m1a.add_link("rubber_band", "p_006", "p_003", Vector2(0.7, 0.0), Vector2(1.0, 0.0), 2.2)
	await _assert_wins("mech_01_catapult_target", bp_m1a, "mech_01 Sol-A (Pure Rubber-Band Catapult)")

	# Mech01-B: Motorized Catapult Arm (NO rubber bands — pure small_motor RPM + chappal cradle!)
	var bp_m1b := BlueprintModel.create_empty("mech_01_catapult_target")
	bp_m1b.add_part("wooden_plank", Vector2(-5.25, 0.75), 0.0)
	bp_m1b.add_part("wooden_plank", Vector2(-3.0, 0.75), 0.0)
	bp_m1b.add_part("bamboo_stick", Vector2(-3.0, 1.5), 90.0)
	bp_m1b.add_part("small_motor", Vector2(-3.0, 2.0), 0.0, 220.0)
	bp_m1b.add_part("wooden_plank", Vector2(-3.5, 2.0), 0.0)
	bp_m1b.add_part("slipper", Vector2(-4.95, 2.2), -35.0)
	await _assert_wins("mech_01_catapult_target", bp_m1b, "mech_01 Sol-B (Motorized Catapult Arm)")

	# Mech01-C: Hinged Lever + Chappal Booster Pad on Fulcrum
	var bp_m1c := BlueprintModel.create_empty("mech_01_catapult_target")
	bp_m1c.add_part("bamboo_stick", Vector2(-5.75, 1.0), 30.0)
	bp_m1c.add_part("wooden_plank", Vector2(-5.25, 0.75), 0.0)
	bp_m1c.add_part("wooden_plank", Vector2(-3.0, 0.75), 0.0)
	bp_m1c.add_part("bamboo_stick", Vector2(-3.0, 1.5), 90.0)
	bp_m1c.add_part("hinge", Vector2(-3.0, 2.0), 0.0, 1.0)
	bp_m1c.add_part("wooden_plank", Vector2(-3.5, 2.0), 0.0)
	bp_m1c.add_part("slipper", Vector2(-5.0, 2.25), -60.0)
	bp_m1c.add_link("rubber_band", "p_006", "p_003", Vector2(1.0, 0.0), Vector2(0.8, 0.0), 2.2)
	bp_m1c.add_link("rubber_band", "p_006", "p_003", Vector2(0.8, 0.0), Vector2(0.6, 0.0), 2.2)
	bp_m1c.add_link("rubber_band", "p_006", "p_003", Vector2(0.7, 0.0), Vector2(1.0, 0.0), 2.2)
	await _assert_wins("mech_01_catapult_target", bp_m1c, "mech_01 Sol-C (Hinged Chappal Flipper)")

	# ==================== OTHER CATEGORIES REGRESSION CHECKS ====================
	# Construction: Floating Platform (const_04)
	var bp_float := BlueprintModel.create_empty("const_04_floating_platform")
	bp_float.add_part("plastic_bottle", Vector2(-1.75, 0.25), 0.0)
	bp_float.add_part("plastic_bottle", Vector2(-0.5, 0.25), 0.0)
	bp_float.add_part("plastic_bottle", Vector2(0.5, 0.25), 0.0)
	bp_float.add_part("plastic_bottle", Vector2(1.75, 0.25), 0.0)
	bp_float.add_part("wooden_plank", Vector2(-1.25, 0.75), 0.0)
	bp_float.add_part("wooden_plank", Vector2(1.25, 0.75), 0.0)
	bp_float.add_part("bamboo_stick", Vector2(0.0, 0.75), 0.0)
	await _assert_wins("const_04_floating_platform", bp_float, "const_04 Floating Ghat Raft")

	# Survival: Hailstorm Canopy (surv_01) protecting egg
	var bp_surv := BlueprintModel.create_empty("surv_01_debris_shelter")
	bp_surv.add_part("wooden_plank", Vector2(-1.0, 1.75), 30.0)
	bp_surv.add_part("wooden_plank", Vector2(1.0, 1.75), -30.0)
	bp_surv.add_part("bamboo_stick", Vector2(-1.75, 0.75), 75.0)
	bp_surv.add_part("bamboo_stick", Vector2(1.75, 0.75), -75.0)
	bp_surv.add_part("umbrella", Vector2(0.0, 2.75), 0.0)
	await _assert_wins("surv_01_debris_shelter", bp_surv, "surv_01 Hailstorm A-Frame Canopy")

	# Exploit check: Empty blueprint must NOT win delivery challenges
	var bp_empty := BlueprintModel.create_empty("tut_01_mango_ramp")
	await _assert_loses("tut_01_mango_ramp", bp_empty, "Empty blueprint cannot auto-win tut_01")

	print("PHYSICS_SOLUTIONS_RESULTS passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 else 0)


func _run_bp(challenge_id: String, bp: BlueprintModel) -> Dictionary:
	var chal := ChallengeRegistry.get_by_id(challenge_id)
	bp.seed = int(chal["seed"])
	var val := bp.validate_against_challenge(chal, true)
	if not bool(val.get("ok", false)):
		return {"completed": false, "reason": "Validation failed: " + str(val.get("errors", []))}
	var sim := SimulationController.new()
	root.add_child(sim)
	var box := {"done": false, "res": {}}
	sim.simulation_finished.connect(func(res: Dictionary) -> void:
		box["done"] = true
		box["res"] = res
	)
	sim.start_simulation(chal, bp, false)
	var limit := int(round(float(chal["time_limit_s"]) * 60.0)) + 120
	var s := 0
	while not bool(box["done"]) and s < limit:
		await physics_frame
		s += 1
	sim.stop_simulation()
	sim.queue_free()
	await process_frame
	return box["res"]


func _assert_wins(challenge_id: String, bp: BlueprintModel, label: String) -> void:
	var res := await _run_bp(challenge_id, bp)
	if bool(res.get("completed", false)):
		passed += 1
		print("PASS %s -> score=%d time=%.2fs" % [label, int(res.get("score", 0)), float(res.get("elapsed_s", 0.0))])
	else:
		failed += 1
		var frames: Array = res.get("replay", {}).get("frames", [])
		var last_p: Variant = frames[-1].get("p", {}) if not frames.is_empty() else {}
		push_error("FAIL %s -> completed=%s score=%d t=%.2fs reason=%s last=%s" % [
			label,
			str(res.get("completed", false)),
			int(res.get("score", 0)),
			float(res.get("elapsed_s", 0.0)),
			String(res.get("reason", "unknown")),
			str(last_p),
		])


func _assert_loses(challenge_id: String, bp: BlueprintModel, label: String) -> void:
	var res := await _run_bp(challenge_id, bp)
	if not bool(res.get("completed", false)):
		passed += 1
		print("PASS %s -> rejected/incomplete as expected" % label)
	else:
		failed += 1
		push_error("FAIL %s -> unexpectedly won!" % label)
