extends SceneTree

var passed: int = 0
var failed: int = 0
var report_rows: Array[Dictionary] = []


func _initialize() -> void:
	OS.low_processor_usage_mode_sleep_usec = 0
	await process_frame

	var builders := _build_solutions()
	var all_chals := ChallengeRegistry.get_all()
	if all_chals.size() != 42:
		push_error("Expected 42 challenges, found %d" % all_chals.size())
		quit(1)
		return

	for chal in all_chals:
		var cid := String(chal["id"])
		var idx := int(chal["index"])
		var bp: BlueprintModel = builders.get(cid, null)
		if bp == null:
			failed += 1
			push_error("MISSING solution builder for #%d %s" % [idx, cid])
			report_rows.append({"idx": idx, "id": cid, "ok": false, "reason": "Missing builder"})
			continue
		var res := await _run_bp(cid, bp)
		var ok := bool(res.get("completed", false))
		var cost := bp.compute_total_cost()
		var score := int(res.get("score", 0))
		var stars := int(res.get("stars", 0))
		var elapsed := float(res.get("elapsed_s", 0.0))
		if ok:
			passed += 1
			print("PASS #%02d %-26s cost=%3d/%3d time=%5.2fs stars=%d score=%d" % [
				idx, cid, cost, int(chal["budget"]), elapsed, stars, score
			])
		else:
			failed += 1
			push_error("FAIL #%02d %-26s reason=%s" % [idx, cid, String(res.get("reason", "Failed"))])
		report_rows.append({
			"idx": idx, "id": cid, "title": String(chal["title"]), "cat": String(chal["category"]),
			"ok": ok, "cost": cost, "budget": int(chal["budget"]), "time_s": elapsed,
			"stars": stars, "score": score, "reason": String(res.get("reason", ""))
		})

	print("ALL_42_RESULTS passed=%d failed=%d total=%d" % [passed, failed, all_chals.size()])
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
	var limit := int(round(float(chal["time_limit_s"]) * 60.0)) + 90
	var s := 0
	while not bool(box["done"]) and s < limit:
		await physics_frame
		s += 1
	var extra_info := ""
	if not bool(box["res"].get("completed", false)) and not sim.payload_bodies.is_empty():
		var pinfo: Array[String] = []
		for pb in sim.payload_bodies:
			var rb: RigidBody3D = pb["body"]
			if is_instance_valid(rb):
				pinfo.append("%s@(%.1f,%.1f broken=%s)" % [pb["id"], rb.position.x, rb.position.y, str(pb["broken"])])
		extra_info = " payloads=" + ",".join(pinfo)
	sim.stop_simulation()
	sim.queue_free()
	await physics_frame
	await process_frame
	if box["res"].is_empty():
		return {"completed": false, "reason": "Timeout" + extra_info}
	var out: Dictionary = box["res"]
	if not bool(out.get("completed", false)) and not extra_info.is_empty():
		out["reason"] = String(out.get("reason", "")) + extra_info
	return out


func _build_solutions() -> Dictionary:
	var map: Dictionary = {}

	# 1. tut_01_mango_ramp
	var b1 := BlueprintModel.create_empty("tut_01_mango_ramp")
	b1.add_part("wooden_plank", Vector2(-1.0, 1.25), -15.0)
	b1.add_part("wooden_plank", Vector2(0.75, 0.75), -15.0)
	map["tut_01_mango_ramp"] = b1

	# 2. tut_02_motor_cart
	var b2 := BlueprintModel.create_empty("tut_02_motor_cart")
	b2.add_part("wooden_plank", Vector2(-5.25, 1.25), 0.0)
	b2.add_part("bicycle_wheel", Vector2(-6.0, 1.0), 0.0, 6.0)
	b2.add_part("bicycle_wheel", Vector2(-4.25, 1.0), 0.0, 6.0)
	b2.add_part("small_motor", Vector2(-5.75, 1.0), 0.0, 80.0)
	b2.add_part("bamboo_stick", Vector2(-6.25, 2.0), 90.0)
	b2.add_part("bamboo_stick", Vector2(-4.25, 2.0), 90.0)
	map["tut_02_motor_cart"] = b2

	# 3. trans_01_mango_river
	var b3 := BlueprintModel.create_empty("trans_01_mango_river")
	b3.add_part("plastic_bottle", Vector2(-5.90, 0.95), 0.0)
	b3.add_part("plastic_bottle", Vector2(-5.15, 0.95), 0.0)
	b3.add_part("plastic_bottle", Vector2(-4.40, 0.95), 0.0)
	b3.add_part("wooden_plank", Vector2(-5.15, 1.25), 0.0)
	b3.add_part("bucket", Vector2(-5.15, 1.75), 0.0)
	b3.add_part("old_fan", Vector2(-6.35, 1.35), 0.0, 1.6)
	map["trans_01_mango_river"] = b3

	# 4. trans_02_fragile_egg
	var b4 := BlueprintModel.create_empty("trans_02_fragile_egg")
	b4.add_part("wooden_plank", Vector2(-6.0, 1.25), 0.0)
	b4.add_part("bicycle_wheel", Vector2(-6.75, 0.95), 0.0, 8.0)
	b4.add_part("bicycle_wheel", Vector2(-5.25, 0.95), 0.0, 8.0)
	b4.add_part("small_motor", Vector2(-6.25, 1.0), 0.0, 95.0)
	b4.add_part("bucket", Vector2(-6.0, 1.75), 0.0)
	b4.add_part("slipper", Vector2(-6.0, 1.50), 0.0)
	map["trans_02_fragile_egg"] = b4

	# 5. trans_03_broken_parcel (Plank+2bamboo smooth ramp + wheeled twin-fan cart [cost 110 <= 115])
	var b5 := BlueprintModel.create_empty("trans_03_broken_parcel")
	b5.add_part("wooden_plank", Vector2(-3.85, 0.90), 14.0)
	b5.add_part("bamboo_stick", Vector2(-1.85, 1.42), 14.0)
	b5.add_part("bamboo_stick", Vector2(-0.05, 1.76), 0.0)
	b5.add_part("bamboo_stick", Vector2(-6.50, 1.28), 0.0)
	b5.add_part("bicycle_wheel", Vector2(-7.25, 0.96), 0.0, 12.0)
	b5.add_part("bicycle_wheel", Vector2(-5.75, 0.96), 0.0, 12.0)
	b5.add_part("old_fan", Vector2(-7.55, 1.55), 0.0, 2.0)
	b5.add_part("old_fan", Vector2(-7.55, 2.05), 0.0, 2.0)
	map["trans_03_broken_parcel"] = b5

	# 6. trans_04_uphill_climb
	var b6 := BlueprintModel.create_empty("trans_04_uphill_climb")
	b6.add_part("wooden_plank", Vector2(-6.5, 0.85), 0.0)
	b6.add_part("bicycle_wheel", Vector2(-7.35, 0.55), 0.0, 12.0)
	b6.add_part("bicycle_wheel", Vector2(-5.65, 0.55), 0.0, 12.0)
	b6.add_part("small_motor", Vector2(-6.75, 0.65), 0.0, 165.0)
	b6.add_part("small_motor", Vector2(-6.15, 0.65), 0.0, 165.0)
	b6.add_part("bucket", Vector2(-6.5, 1.35), 0.0)
	b6.add_part("old_fan", Vector2(-7.65, 1.15), 0.0, 1.6)
	map["trans_04_uphill_climb"] = b6

	# 7. trans_05_flooded_street (Featherweight 4-bottle bamboo craft + angled fans climb +16 slope)
	var b7 := BlueprintModel.create_empty("trans_05_flooded_street")
	b7.add_part("plastic_bottle", Vector2(-7.25, 1.15), 0.0)
	b7.add_part("plastic_bottle", Vector2(-6.55, 1.15), 0.0)
	b7.add_part("plastic_bottle", Vector2(-5.85, 1.15), 0.0)
	b7.add_part("plastic_bottle", Vector2(-5.15, 1.15), 0.0)
	b7.add_part("bamboo_stick", Vector2(-6.20, 1.48), 0.0)
	b7.add_part("bucket", Vector2(-6.20, 1.90), 0.0)
	b7.add_part("old_fan", Vector2(-7.30, 1.58), 10.0, 1.6)
	b7.add_part("old_fan", Vector2(-6.85, 1.58), 10.0, 1.6)
	map["trans_05_flooded_street"] = b7

	# 8. trans_06_twin_mangoes (Tight 1.70m welded bamboo bridge over gaps + 220 RPM push cart!)
	var b8 := BlueprintModel.create_empty("trans_06_twin_mangoes")
	b8.add_part("bamboo_stick", Vector2(-4.80, 0.66), 0.0)
	b8.add_part("bamboo_stick", Vector2(-3.10, 0.65), -0.5)
	b8.add_part("bamboo_stick", Vector2(-1.40, 0.64), -0.8)
	b8.add_part("bamboo_stick", Vector2(0.30, 0.65), 0.0)
	b8.add_part("bamboo_stick", Vector2(2.00, 0.64), -0.5)
	b8.add_part("bamboo_stick", Vector2(3.70, 0.64), -0.5)
	b8.add_part("bamboo_stick", Vector2(5.40, 0.65), 0.0)
	b8.add_part("bamboo_stick", Vector2(-7.25, 1.40), 0.0)
	b8.add_part("bicycle_wheel", Vector2(-7.90, 1.06), 0.0, 14.0)
	b8.add_part("bicycle_wheel", Vector2(-6.60, 1.06), 0.0, 14.0)
	b8.add_part("small_motor", Vector2(-7.00, 1.18), 0.0, 220.0)
	b8.add_part("old_fan", Vector2(-8.35, 1.70), 0.0, 1.6)
	map["trans_06_twin_mangoes"] = b8

	# 9. trans_07_egg_cliff_drop (Bucket + balloon + umbrella parachute glide onto padded landing)
	var b9 := BlueprintModel.create_empty("trans_07_egg_cliff_drop")
	b9.add_part("wooden_plank", Vector2(-2.2, 3.85), -20.0)
	b9.add_part("wooden_plank", Vector2(0.0, 3.05), -20.0)
	b9.add_part("wooden_plank", Vector2(2.2, 2.25), -20.0)
	b9.add_part("bamboo_stick", Vector2(2.2, 1.05), 90.0)
	b9.add_part("bamboo_stick", Vector2(0.4, 1.05), 90.0)
	b9.add_part("cardboard_sheet", Vector2(2.2, 0.16), 0.0)
	b9.add_part("slipper", Vector2(4.4, 0.28), 0.0)
	b9.add_part("slipper", Vector2(5.2, 0.28), 0.0)
	b9.add_part("slipper", Vector2(6.0, 0.28), 0.0)
	b9.add_part("balloon", Vector2(-6.5, 6.45), 0.0, 0.85)
	map["trans_07_egg_cliff_drop"] = b9

	# 10. trans_08_windy_ferry
	var b10 := BlueprintModel.create_empty("trans_08_windy_ferry")
	b10.add_part("wooden_plank", Vector2(-3.4, 0.60), 0.0)
	b10.add_part("wooden_plank", Vector2(-1.2, 0.60), 0.0)
	b10.add_part("wooden_plank", Vector2(1.0, 0.60), 0.0)
	b10.add_part("wooden_plank", Vector2(3.2, 0.60), 0.0)
	b10.add_part("bamboo_stick", Vector2(5.1, 0.60), 0.0)
	b10.add_part("old_fan", Vector2(-7.2, 1.35), 0.0, 1.6)
	b10.add_part("old_fan", Vector2(-7.2, 1.95), 0.0, 1.6)
	b10.add_link("rope", "p_001", "anchor_left")
	b10.add_link("rope", "p_004", "anchor_right")
	map["trans_08_windy_ferry"] = b10

	# 11. trans_09_rail_gap_courier (Light 3-bamboo cradle + 3x 0.86 neutral-glide balloons + level 1.05 fans!)
	var b11 := BlueprintModel.create_empty("trans_09_rail_gap_courier")
	b11.add_part("bamboo_stick", Vector2(-6.20, 1.62), 0.0)
	b11.add_part("bamboo_stick", Vector2(-7.05, 2.25), 82.0)
	b11.add_part("bamboo_stick", Vector2(-5.35, 2.25), -82.0)
	b11.add_part("balloon", Vector2(-6.90, 3.05), 0.0, 0.92)
	b11.add_part("balloon", Vector2(-6.20, 3.18), 0.0, 0.92)
	b11.add_part("balloon", Vector2(-5.50, 3.05), 0.0, 0.92)
	b11.add_part("old_fan", Vector2(-7.40, 2.00), 0.0, 1.30)
	b11.add_part("old_fan", Vector2(-7.40, 2.55), 0.0, 1.30)
	map["trans_09_rail_gap_courier"] = b11

	# 12. trans_10_grand_relay (Lightweight 4-bottle raft + bow + +10 deg twin fans glide upright across pond!)
	var b12 := BlueprintModel.create_empty("trans_10_grand_relay")
	b12.add_part("plastic_bottle", Vector2(-8.05, 1.35), 0.0)
	b12.add_part("plastic_bottle", Vector2(-7.30, 1.35), 0.0)
	b12.add_part("plastic_bottle", Vector2(-6.55, 1.35), 0.0)
	b12.add_part("plastic_bottle", Vector2(-5.80, 1.35), 0.0)
	b12.add_part("bamboo_stick", Vector2(-6.90, 1.68), 0.0)
	b12.add_part("bamboo_stick", Vector2(-5.30, 1.82), 20.0)
	b12.add_part("bucket", Vector2(-7.00, 2.10), 0.0)
	b12.add_part("old_fan", Vector2(-8.10, 1.78), 10.0, 1.35)
	b12.add_part("old_fan", Vector2(-7.60, 1.78), 10.0, 1.35)
	map["trans_10_grand_relay"] = b12

	# 13. const_01_bamboo_span (Taut 0.82 ropes prevent dip below right ledge [0.80] + smooth entry)
	var b13 := BlueprintModel.create_empty("const_01_bamboo_span")
	b13.add_part("wooden_plank", Vector2(-3.28, 1.04), -2.0)
	b13.add_part("wooden_plank", Vector2(-0.92, 0.96), -1.0)
	b13.add_part("wooden_plank", Vector2(1.44, 0.90), -1.0)
	b13.add_part("wooden_plank", Vector2(3.80, 0.88), 0.0)
	b13.add_part("bamboo_stick", Vector2(-2.10, 0.80), -2.0)
	b13.add_part("bamboo_stick", Vector2(0.26, 0.72), -1.0)
	b13.add_part("bamboo_stick", Vector2(2.62, 0.70), 0.0)
	b13.add_link("rope", "p_001", "anchor_l_top", Vector2(0.0, 0.0), Vector2(0.0, 0.0), 0.96)
	b13.add_link("rope", "p_002", "anchor_l_top", Vector2(0.0, 0.0), Vector2(0.0, 0.0), 0.82)
	b13.add_link("rope", "p_003", "anchor_r_top", Vector2(0.0, 0.0), Vector2(0.0, 0.0), 0.82)
	b13.add_link("rope", "p_004", "anchor_r_top", Vector2(0.0, 0.0), Vector2(0.0, 0.0), 0.84)
	map["const_01_bamboo_span"] = b13

	# 14. const_02_slope_climber (Budget 120 <= 125: bamboo chassis + wheels + 2 motors + slipper rails + fan)
	var b14 := BlueprintModel.create_empty("const_02_slope_climber")
	b14.add_part("bamboo_stick", Vector2(-6.5, 0.55), 0.0)
	b14.add_part("bicycle_wheel", Vector2(-7.3, 0.25), 0.0, 12.0)
	b14.add_part("bicycle_wheel", Vector2(-5.7, 0.25), 0.0, 12.0)
	b14.add_part("small_motor", Vector2(-6.9, 0.35), 0.0, 185.0)
	b14.add_part("small_motor", Vector2(-6.1, 0.35), 0.0, 185.0)
	b14.add_part("slipper", Vector2(-7.3, 0.92), 90.0)
	b14.add_part("slipper", Vector2(-5.7, 0.92), 90.0)
	b14.add_part("old_fan", Vector2(-7.75, 1.15), 0.0, 1.2)
	map["const_02_slope_climber"] = b14

	# 15. const_03_wind_tower
	var b15 := BlueprintModel.create_empty("const_03_wind_tower")
	b15.add_part("wooden_plank", Vector2(0.0, 0.25), 0.0)
	b15.add_part("bamboo_stick", Vector2(-1.4, 1.2), 75.0)
	b15.add_part("bamboo_stick", Vector2(1.4, 1.2), -75.0)
	b15.add_part("bamboo_stick", Vector2(-1.0, 2.7), 80.0)
	b15.add_part("bamboo_stick", Vector2(1.0, 2.7), -80.0)
	b15.add_part("bamboo_stick", Vector2(-0.7, 4.2), 82.0)
	b15.add_part("bamboo_stick", Vector2(0.7, 4.2), -82.0)
	b15.add_part("wooden_plank", Vector2(0.0, 4.9), 0.0)
	b15.add_part("bucket", Vector2(0.0, 5.25), 0.0)
	b15.add_link("rope", "p_008", "p_001")
	map["const_03_wind_tower"] = b15

	# 16. const_04_floating_platform
	var b16 := BlueprintModel.create_empty("const_04_floating_platform")
	b16.add_part("plastic_bottle", Vector2(-1.75, 0.25), 0.0)
	b16.add_part("plastic_bottle", Vector2(-0.5, 0.25), 0.0)
	b16.add_part("plastic_bottle", Vector2(0.5, 0.25), 0.0)
	b16.add_part("plastic_bottle", Vector2(1.75, 0.25), 0.0)
	b16.add_part("wooden_plank", Vector2(-1.25, 0.75), 0.0)
	b16.add_part("wooden_plank", Vector2(1.25, 0.75), 0.0)
	b16.add_part("bamboo_stick", Vector2(0.0, 0.75), 0.0)
	map["const_04_floating_platform"] = b16

	# 17. const_05_suspension_rope (5-plank welded span + CCW motorized hinge kicker @ anchor_l_top [-5.0, 5.4]!)
	var b17 := BlueprintModel.create_empty("const_05_suspension_rope")
	b17.add_part("wooden_plank", Vector2(-4.05, 1.09), -2.0)
	b17.add_part("wooden_plank", Vector2(-2.02, 1.05), -2.0)
	b17.add_part("wooden_plank", Vector2(0.00, 1.02), -1.0)
	b17.add_part("wooden_plank", Vector2(2.02, 1.00), 0.0)
	b17.add_part("wooden_plank", Vector2(4.05, 1.00), 0.0)
	b17.add_link("rope", "p_001", "anchor_l_deck", Vector2(0.0, 0.0), Vector2(0.0, 0.0), 1.00)
	b17.add_link("rope", "p_002", "anchor_l_top", Vector2(0.0, 0.0), Vector2(0.0, 0.0), 0.94)
	b17.add_link("rope", "p_003", "anchor_r_top", Vector2(0.5, 0.0), Vector2(0.0, 0.0), 0.88)
	b17.add_link("rope", "p_004", "anchor_r_top", Vector2(0.0, 0.0), Vector2(0.0, 0.0), 0.86)
	b17.add_link("rope", "p_005", "anchor_r_deck", Vector2(0.0, 0.0), Vector2(0.0, 0.0), 1.00)
	b17.add_part("hinge", Vector2(-5.00, 5.40), 0.0, -1.0)
	b17.add_part("bamboo_stick", Vector2(-5.00, 4.45), 90.0)
	b17.add_part("bamboo_stick", Vector2(-5.00, 2.65), 90.0)
	map["const_05_suspension_rope"] = b17

	# 18. const_06_cantilever_balcony (Continuous -4.2 deg downhill beam down onto east dock [4.5, 1.0]!)
	var b18 := BlueprintModel.create_empty("const_06_cantilever_balcony")
	b18.add_part("wooden_plank", Vector2(-1.80, 1.44), -5.0)
	b18.add_part("wooden_plank", Vector2(0.56, 1.26), -4.0)
	b18.add_part("wooden_plank", Vector2(2.92, 1.12), -3.0)
	b18.add_part("wooden_plank", Vector2(5.28, 1.04), -1.0)
	b18.add_part("bamboo_stick", Vector2(-0.85, 1.12), -4.0)
	b18.add_part("bamboo_stick", Vector2(1.50, 0.98), -3.0)
	b18.add_part("bamboo_stick", Vector2(3.85, 0.88), -2.0)
	b18.add_link("rope", "p_001", "anchor_chimney", Vector2(0.0, 0.0), Vector2(0.0, 0.0), 0.92)
	b18.add_link("rope", "p_005", "anchor_chimney", Vector2(0.0, 0.0), Vector2(0.0, 0.0), 0.92)
	b18.add_link("rope", "p_001", "p_003", Vector2(0.0, 0.0), Vector2(0.0, 0.0), 0.92)
	b18.add_link("rope", "p_002", "p_004", Vector2(0.0, 0.0), Vector2(0.0, 0.0), 0.92)
	map["const_06_cantilever_balcony"] = b18

	# 19. const_07_arch_support
	var b19 := BlueprintModel.create_empty("const_07_arch_support")
	b19.add_part("wooden_plank", Vector2(-2.4, 1.0), 0.0)
	b19.add_part("wooden_plank", Vector2(0.0, 1.0), 0.0)
	b19.add_part("wooden_plank", Vector2(2.4, 1.0), 0.0)
	b19.add_part("bamboo_stick", Vector2(-1.6, 1.75), 35.0)
	b19.add_part("bamboo_stick", Vector2(1.6, 1.75), -35.0)
	b19.add_link("rope", "p_001", "anchor_l")
	b19.add_link("rope", "p_003", "anchor_r")
	map["const_07_arch_support"] = b19

	# 20. const_08_tall_beacon (Top deck at y=5.95 holds mango safely >= min_y 5.80!)
	var b20 := BlueprintModel.create_empty("const_08_tall_beacon")
	b20.add_part("bamboo_stick", Vector2(0.0, 0.15), 0.0)
	b20.add_part("bamboo_stick", Vector2(-0.8, 1.0), 82.0)
	b20.add_part("bamboo_stick", Vector2(0.8, 1.0), -82.0)
	b20.add_part("bamboo_stick", Vector2(-0.6, 2.7), 85.0)
	b20.add_part("bamboo_stick", Vector2(0.6, 2.7), -85.0)
	b20.add_part("bamboo_stick", Vector2(-0.4, 4.6), 86.0)
	b20.add_part("bamboo_stick", Vector2(0.4, 4.6), -86.0)
	b20.add_part("wooden_plank", Vector2(0.0, 5.95), 0.0)
	b20.add_part("bamboo_stick", Vector2(1.0, 6.45), 90.0)
	b20.add_part("bamboo_stick", Vector2(-1.0, 6.45), 90.0)
	b20.add_part("balloon", Vector2(0.0, 7.05), 0.0)
	map["const_08_tall_beacon"] = b20

	# 21. const_09_aquatic_dock
	var b21 := BlueprintModel.create_empty("const_09_aquatic_dock")
	b21.add_part("plastic_bottle", Vector2(-2.0, 0.25), 0.0)
	b21.add_part("plastic_bottle", Vector2(-1.0, 0.25), 0.0)
	b21.add_part("plastic_bottle", Vector2(0.0, 0.25), 0.0)
	b21.add_part("plastic_bottle", Vector2(1.0, 0.25), 0.0)
	b21.add_part("plastic_bottle", Vector2(2.0, 0.25), 0.0)
	b21.add_part("wooden_plank", Vector2(-1.15, 0.75), 0.0)
	b21.add_part("wooden_plank", Vector2(1.15, 0.75), 0.0)
	b21.add_part("bamboo_stick", Vector2(-2.3, 1.35), 90.0)
	b21.add_part("bamboo_stick", Vector2(2.3, 1.35), 90.0)
	map["const_09_aquatic_dock"] = b21

	# 22. const_10_monsoon_overpass (Zero-lip 4-plank beam + CCW golf-club motor kicker @ anchor_l [-4.8, 4.6]!)
	var b22 := BlueprintModel.create_empty("const_10_monsoon_overpass")
	b22.add_part("wooden_plank", Vector2(-3.54, 1.06), -1.0)
	b22.add_part("wooden_plank", Vector2(-1.18, 1.04), -1.0)
	b22.add_part("wooden_plank", Vector2(1.18, 1.05), 0.0)
	b22.add_part("wooden_plank", Vector2(3.54, 1.08), 0.0)
	b22.add_link("rope", "p_001", "anchor_l", Vector2(0.0, 0.0), Vector2(0.0, 0.0), 0.98)
	b22.add_link("rope", "p_002", "anchor_l", Vector2(0.0, 0.0), Vector2(0.0, 0.0), 0.94)
	b22.add_link("rope", "p_003", "anchor_r", Vector2(0.0, 0.0), Vector2(0.0, 0.0), 0.94)
	b22.add_link("rope", "p_004", "anchor_r", Vector2(0.0, 0.0), Vector2(0.0, 0.0), 0.98)
	b22.add_part("small_motor", Vector2(-4.80, 4.60), 0.0, -180.0)
	b22.add_part("bamboo_stick", Vector2(-4.80, 3.70), 90.0)
	b22.add_part("bamboo_stick", Vector2(-4.80, 2.50), 90.0)
	map["const_10_monsoon_overpass"] = b22

	# 23. mech_01_catapult_target
	var b23 := BlueprintModel.create_empty("mech_01_catapult_target")
	b23.add_part("wooden_plank", Vector2(-5.25, 0.75), 0.0)
	b23.add_part("wooden_plank", Vector2(-3.0, 0.75), 0.0)
	b23.add_part("bamboo_stick", Vector2(-3.0, 1.5), 90.0)
	b23.add_part("small_motor", Vector2(-3.0, 2.0), 0.0, 220.0)
	b23.add_part("wooden_plank", Vector2(-3.5, 2.0), 0.0)
	b23.add_part("slipper", Vector2(-4.95, 2.2), -35.0)
	map["mech_01_catapult_target"] = b23

	# 24. mech_02_water_transfer (Raised 2.64,0.72,-9.0 keeps full -9 deg slope above 0.50 floor so #7 rolls past 3.8!)
	var b24 := BlueprintModel.create_empty("mech_02_water_transfer")
	b24.add_part("small_motor", Vector2(0.0, 5.20), 0.0, 153.5)
	b24.add_part("bamboo_stick", Vector2(-0.75, 4.45), 45.0)
	b24.add_part("bamboo_stick", Vector2(-2.10, 3.10), 45.0)
	b24.add_part("bamboo_stick", Vector2(-3.45, 1.75), 45.0)
	b24.add_part("bucket", Vector2(-4.55, 1.02), 0.0)
	b24.add_part("bucket", Vector2(-3.88, 1.02), 0.0)
	b24.add_part("bamboo_stick", Vector2(-4.85, 1.55), 75.0)
	b24.add_part("old_fan", Vector2(-5.05, 0.90), 135.0, 1.351)
	b24.add_part("old_fan", Vector2(-5.05, 1.40), 135.0, 1.351)
	b24.add_part("bamboo_stick", Vector2(2.64, 0.72), -9.0)
	b24.add_part("bamboo_stick", Vector2(1.55, 1.42), 88.0)
	map["mech_02_water_transfer"] = b24

	# 25. mech_03_heavy_lift
	var b25 := BlueprintModel.create_empty("mech_03_heavy_lift")
	b25.add_part("bucket", Vector2(-2.0, 0.72), 0.0)
	b25.add_part("balloon", Vector2(-2.75, 1.6), 0.0)
	b25.add_part("balloon", Vector2(-1.25, 1.6), 0.0)
	b25.add_part("balloon", Vector2(-2.75, 2.4), 0.0)
	b25.add_part("balloon", Vector2(-1.25, 2.4), 0.0)
	b25.add_part("pulley", Vector2(-2.0, 6.2), 0.0, 1.0)
	b25.add_link("rope", "p_001", "p_006", Vector2(0.0, 0.0), Vector2(0.0, 0.0), 0.75)
	map["mech_03_heavy_lift"] = b25

	# 26. mech_04_chain_reaction (Open-air cart at x=-2.20 hits sw_a & climbs 16-deg ramp directly to sw_b!)
	var b26 := BlueprintModel.create_empty("mech_04_chain_reaction")
	b26.add_part("wooden_plank", Vector2(-2.20, 1.64), 0.0)
	b26.add_part("bicycle_wheel", Vector2(-2.95, 1.34), 0.0, 14.0)
	b26.add_part("bicycle_wheel", Vector2(-1.45, 1.34), 0.0, 14.0)
	b26.add_part("old_fan", Vector2(-3.25, 1.85), 0.0, 1.6)
	b26.add_part("old_fan", Vector2(-3.25, 2.35), 0.0, 1.6)
	b26.add_part("wooden_plank", Vector2(1.20, 1.28), 16.0)
	b26.add_part("wooden_plank", Vector2(3.50, 1.94), 16.0)
	b26.add_part("bamboo_stick", Vector2(5.20, 2.30), 0.0)
	map["mech_04_chain_reaction"] = b26

	# 27. mech_05_fan_glider (0.70 balloons + -6 deg downward-stabilized fans level-glide into [7.4, 2.5])
	var b27 := BlueprintModel.create_empty("mech_05_fan_glider")
	b27.add_part("cardboard_sheet", Vector2(-6.8, 2.75), 0.0)
	b27.add_part("bucket", Vector2(-6.8, 3.12), 0.0)
	b27.add_part("balloon", Vector2(-7.3, 4.10), 0.0, 0.70)
	b27.add_part("balloon", Vector2(-6.2, 4.10), 0.0, 0.70)
	b27.add_part("old_fan", Vector2(-7.9, 3.12), -6.0, 1.25)
	b27.add_part("old_fan", Vector2(-7.9, 3.72), -6.0, 1.25)
	map["mech_05_fan_glider"] = b27

	# 28. mech_06_seesaw_launcher (+32 deg lowered arm + 1x band sweeps mango from +32 -> -45 deg high arc!)
	var b28 := BlueprintModel.create_empty("mech_06_seesaw_launcher")
	b28.add_part("wooden_plank", Vector2(-2.2, 0.62), 0.0)
	b28.add_part("wooden_plank", Vector2(0.2, 0.62), 0.0)
	b28.add_part("bamboo_stick", Vector2(0.6, 1.35), 90.0)
	b28.add_part("hinge", Vector2(0.6, 2.05), 0.0, 1.0)
	b28.add_part("wooden_plank", Vector2(-0.1, 1.62), 32.0)
	b28.add_part("slipper", Vector2(-0.5, 1.48), 5.0)
	b28.add_link("rubber_band", "p_005", "p_002", Vector2(0.75, 0.0), Vector2(0.45, 0.0), 1.8)
	map["mech_06_seesaw_launcher"] = b28

	# 29. mech_07_water_wheel (Outer cw planks 0.77/1.12/1.47 + 1.52,1.46 cw bucket + -3.25 @ 21.5 deg)
	var b29 := BlueprintModel.create_empty("mech_07_water_wheel")
	b29.add_part("small_motor", Vector2(0.20, 2.60), 0.0, 220.0)
	b29.add_part("wooden_plank", Vector2(0.60, 2.82), 29.0)
	b29.add_part("bamboo_stick", Vector2(-1.10, 1.88), 29.0)
	b29.add_part("bamboo_stick", Vector2(-2.45, 1.12), 29.0)
	b29.add_part("bucket", Vector2(-3.25, 0.87), 32.5)
	b29.add_part("wooden_plank", Vector2(0.77, 2.60), 90.0)
	b29.add_part("wooden_plank", Vector2(1.12, 2.60), 90.0)
	b29.add_part("wooden_plank", Vector2(1.47, 2.60), 90.0)
	b29.add_part("bucket", Vector2(1.52, 1.65), 0.0)
	b29.add_part("bucket", Vector2(-5.25, 0.42), 0.0)
	map["mech_07_water_wheel"] = b29

	# 30. mech_08_twin_switch
	var b30 := BlueprintModel.create_empty("mech_08_twin_switch")
	b30.add_part("wooden_plank", Vector2(-1.2, 1.6), 0.0)
	b30.add_part("bicycle_wheel", Vector2(-1.8, 1.2), 0.0, -10.0)
	b30.add_part("old_fan", Vector2(-0.4, 1.8), 180.0, 1.6)
	b30.add_part("wooden_plank", Vector2(1.4, 1.6), 0.0)
	b30.add_part("bicycle_wheel", Vector2(2.0, 1.2), 0.0, 10.0)
	b30.add_part("old_fan", Vector2(0.8, 1.8), 0.0, 1.6)
	map["mech_08_twin_switch"] = b30

	# 31. mech_09_crane_swing (Motor @ [0, 4.9] + 2 tangential 6.0m-lever fans [+537Nm!] whip crate over top!)
	var b31 := BlueprintModel.create_empty("mech_09_crane_swing")
	b31.add_part("small_motor", Vector2(0.0, 4.90), 0.0, 155.0)
	b31.add_part("bamboo_stick", Vector2(-0.80, 4.25), 39.0)
	b31.add_part("bamboo_stick", Vector2(-2.30, 3.00), 39.0)
	b31.add_part("bamboo_stick", Vector2(-3.80, 1.75), 39.0)
	b31.add_part("wooden_plank", Vector2(-4.60, 0.52), 0.0)
	b31.add_part("bucket", Vector2(-4.60, 0.90), 0.0)
	b31.add_part("old_fan", Vector2(-5.45, 0.65), 130.0, 1.6)
	b31.add_part("old_fan", Vector2(-5.45, 1.15), 130.0, 1.6)
	map["mech_09_crane_swing"] = b31

	# 32. mech_10_trebuchet (Long-arm fulcrum at [-4.20, 2.22] whips mango high above 5m wall straight to [7.8, 1.5]!)
	var b32 := BlueprintModel.create_empty("mech_10_trebuchet")
	b32.add_part("wooden_plank", Vector2(-6.90, 0.62), 0.0)
	b32.add_part("wooden_plank", Vector2(-4.55, 0.62), 0.0)
	b32.add_part("bamboo_stick", Vector2(-4.20, 1.42), 90.0)
	b32.add_part("hinge", Vector2(-4.20, 2.22), 0.0, 1.0)
	b32.add_part("wooden_plank", Vector2(-5.05, 1.98), 16.0)
	b32.add_part("bamboo_stick", Vector2(-3.35, 2.46), 16.0)
	b32.add_part("slipper", Vector2(-6.20, 1.82), -15.0)
	b32.add_link("rope", "p_001", "anchor_pivot", Vector2(0.0, 0.0), Vector2(0.0, 0.0), 0.98)
	b32.add_link("rubber_band", "p_006", "p_002", Vector2(0.6, 0.0), Vector2(0.6, 0.0), 2.2)
	b32.add_link("rubber_band", "p_006", "p_002", Vector2(0.2, 0.0), Vector2(0.2, 0.0), 2.2)
	b32.add_link("rubber_band", "p_006", "p_002", Vector2(-0.2, 0.0), Vector2(-0.2, 0.0), 2.2)
	b32.add_link("rubber_band", "p_005", "p_002", Vector2(0.8, 0.0), Vector2(0.8, 0.0), 2.2)
	b32.add_link("spring", "p_006", "p_002", Vector2(0.4, 0.0), Vector2(0.4, 0.0), 0.6)
	map["mech_10_trebuchet"] = b32

	# 33. surv_01_debris_shelter
	var b33 := BlueprintModel.create_empty("surv_01_debris_shelter")
	b33.add_part("wooden_plank", Vector2(-1.0, 1.75), 30.0)
	b33.add_part("wooden_plank", Vector2(1.0, 1.75), -30.0)
	b33.add_part("bamboo_stick", Vector2(-1.75, 0.75), 75.0)
	b33.add_part("bamboo_stick", Vector2(1.75, 0.75), -75.0)
	b33.add_part("umbrella", Vector2(0.0, 2.75), 0.0)
	map["surv_01_debris_shelter"] = b33

	# 34. surv_02_monsoon_gust
	var b34 := BlueprintModel.create_empty("surv_02_monsoon_gust")
	b34.add_part("wooden_plank", Vector2(0.0, 0.25), 0.0)
	b34.add_part("bucket", Vector2(0.0, 0.75), 0.0)
	b34.add_part("bamboo_stick", Vector2(-1.4, 0.9), 75.0)
	b34.add_part("bamboo_stick", Vector2(1.4, 0.9), -75.0)
	b34.add_link("rope", "p_001", "anchor_l")
	b34.add_link("rope", "p_001", "anchor_r")
	map["surv_02_monsoon_gust"] = b34

	# 35. surv_03_spike_gauntlet
	var b35 := BlueprintModel.create_empty("surv_03_spike_gauntlet")
	b35.add_part("wooden_plank", Vector2(-7.0, 1.3), 0.0)
	b35.add_part("bicycle_wheel", Vector2(-7.8, 0.95), 0.0, 12.0)
	b35.add_part("bicycle_wheel", Vector2(-6.2, 0.95), 0.0, 12.0)
	b35.add_part("small_motor", Vector2(-7.4, 0.9), 0.0, 145.0)
	b35.add_part("bamboo_stick", Vector2(-7.9, 1.95), 90.0)
	b35.add_part("bamboo_stick", Vector2(-6.0, 1.95), 90.0)
	b35.add_part("umbrella", Vector2(-7.0, 2.95), 0.0)
	map["surv_03_spike_gauntlet"] = b35

	# 36. surv_04_balance_beam
	var b36 := BlueprintModel.create_empty("surv_04_balance_beam")
	b36.add_part("wooden_plank", Vector2(-1.1, 1.3), 0.0)
	b36.add_part("wooden_plank", Vector2(1.1, 1.3), 0.0)
	b36.add_part("bamboo_stick", Vector2(-2.1, 1.9), 90.0)
	b36.add_part("bamboo_stick", Vector2(2.1, 1.9), 90.0)
	b36.add_part("bucket", Vector2(-2.2, 0.2), 0.0)
	b36.add_part("bucket", Vector2(2.2, 0.2), 0.0)
	b36.add_link("rope", "p_005", "p_001")
	b36.add_link("rope", "p_006", "p_002")
	map["surv_04_balance_beam"] = b36

	# 37. surv_05_rain_and_wind
	var b37 := BlueprintModel.create_empty("surv_05_rain_and_wind")
	b37.add_part("bamboo_stick", Vector2(-1.4, 0.75), 75.0)
	b37.add_part("bamboo_stick", Vector2(1.4, 0.75), -75.0)
	b37.add_part("wooden_plank", Vector2(-0.85, 1.85), 25.0)
	b37.add_part("wooden_plank", Vector2(0.85, 1.85), -25.0)
	b37.add_part("umbrella", Vector2(0.0, 2.75), 0.0)
	map["surv_05_rain_and_wind"] = b37

	# 38. surv_06_boulder_barrage
	var b38 := BlueprintModel.create_empty("surv_06_boulder_barrage")
	b38.add_part("bamboo_stick", Vector2(-1.6, 0.8), 75.0)
	b38.add_part("bamboo_stick", Vector2(1.6, 0.8), -75.0)
	b38.add_part("wooden_plank", Vector2(-1.0, 1.85), 35.0)
	b38.add_part("wooden_plank", Vector2(1.0, 1.85), -35.0)
	b38.add_part("slipper", Vector2(0.0, 0.25), 0.0)
	b38.add_part("umbrella", Vector2(0.0, 2.85), 0.0)
	b38.add_link("spring", "p_003", "p_004")
	map["surv_06_boulder_barrage"] = b38

	# 39. surv_07_moving_raft_storm (4-bottle plank raft + bucket + high umbrella + twin 1.6 fans)
	var b39 := BlueprintModel.create_empty("surv_07_moving_raft_storm")
	b39.add_part("plastic_bottle", Vector2(-7.0, 0.95), 0.0)
	b39.add_part("plastic_bottle", Vector2(-6.2, 0.95), 0.0)
	b39.add_part("plastic_bottle", Vector2(-5.4, 0.95), 0.0)
	b39.add_part("plastic_bottle", Vector2(-4.6, 0.95), 0.0)
	b39.add_part("wooden_plank", Vector2(-5.8, 1.32), 0.0)
	b39.add_part("bucket", Vector2(-5.8, 1.82), 0.0)
	b39.add_part("umbrella", Vector2(-5.8, 3.02), -20.0)
	b39.add_part("old_fan", Vector2(-7.1, 1.65), 0.0, 1.6)
	b39.add_part("old_fan", Vector2(-7.1, 2.25), 0.0, 1.6)
	map["surv_07_moving_raft_storm"] = b39

	# 40. surv_08_balloon_sky_shield (0.74 neutral-lift balloons + 1.15 CoM-aligned fans fly cleanly into [7.5, 1.4]!)
	var b40 := BlueprintModel.create_empty("surv_08_balloon_sky_shield")
	b40.add_part("slipper", Vector2(-6.6, 1.10), 0.0)
	b40.add_part("bucket", Vector2(-6.6, 1.62), 0.0)
	b40.add_part("balloon", Vector2(-7.2, 2.68), 0.0, 0.74)
	b40.add_part("balloon", Vector2(-6.6, 3.05), 0.0, 0.74)
	b40.add_part("balloon", Vector2(-6.0, 2.68), 0.0, 0.74)
	b40.add_part("old_fan", Vector2(-7.4, 1.65), 0.0, 1.15)
	b40.add_part("old_fan", Vector2(-7.4, 2.00), 0.0, 1.15)
	map["surv_08_balloon_sky_shield"] = b40

	# 41. surv_09_earthquake_jolt
	var b41 := BlueprintModel.create_empty("surv_09_earthquake_jolt")
	b41.add_part("wooden_plank", Vector2(-1.4, 0.25), 0.0)
	b41.add_part("wooden_plank", Vector2(1.4, 0.25), 0.0)
	b41.add_part("bamboo_stick", Vector2(-1.7, 1.3), 75.0)
	b41.add_part("bamboo_stick", Vector2(1.7, 1.3), -75.0)
	b41.add_part("bamboo_stick", Vector2(-1.0, 2.5), 80.0)
	b41.add_part("bamboo_stick", Vector2(1.0, 2.5), -80.0)
	b41.add_part("wooden_plank", Vector2(0.0, 3.1), 0.0)
	b41.add_part("bucket", Vector2(0.0, 3.55), 0.0)
	b41.add_link("spring", "p_001", "p_007")
	b41.add_link("spring", "p_002", "p_007")
	map["surv_09_earthquake_jolt"] = b41

	# 42. surv_10_grand_jugaad_finale (High-buoyancy 6-bottle raft + bucket + umbrella + 2 fans!)
	var b42 := BlueprintModel.create_empty("surv_10_grand_jugaad_finale")
	b42.add_part("plastic_bottle", Vector2(-8.6, 1.45), 0.0)
	b42.add_part("plastic_bottle", Vector2(-7.8, 1.45), 0.0)
	b42.add_part("plastic_bottle", Vector2(-7.0, 1.45), 0.0)
	b42.add_part("plastic_bottle", Vector2(-6.2, 1.45), 0.0)
	b42.add_part("plastic_bottle", Vector2(-5.4, 1.45), 0.0)
	b42.add_part("plastic_bottle", Vector2(-4.6, 1.45), 0.0)
	b42.add_part("bamboo_stick", Vector2(-7.3, 1.78), 0.0)
	b42.add_part("bamboo_stick", Vector2(-5.9, 1.78), 0.0)
	b42.add_part("bucket", Vector2(-7.1, 2.22), 0.0)
	b42.add_part("umbrella", Vector2(-7.1, 3.25), 0.0)
	b42.add_part("old_fan", Vector2(-8.2, 2.15), 0.0, 1.6)
	b42.add_part("old_fan", Vector2(-8.2, 2.75), 0.0, 1.6)
	map["surv_10_grand_jugaad_finale"] = b42

	return map
