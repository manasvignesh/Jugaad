extends SceneTree

var passed: int = 0
var failed: int = 0


func _initialize() -> void:
	OS.low_processor_usage_mode_sleep_usec = 0
	await process_frame

	await _test_slipper_bounce_and_egg_cushion()
	await _test_balloon_lift()
	await _test_umbrella_and_cardboard_parachute()
	await _test_old_fan_thrust_and_orientation()
	await _test_plastic_bottle_buoyancy()
	await _test_wheel_motor_climb()
	await _test_hinge_and_small_motor_isolation()
	await _test_pulley_winch_assist()
	await _test_rubber_band_vs_spring_link()
	await _test_goal_basket_fast_capture()

	print("COMPONENT_AUDIT_RESULTS passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 else 0)


func _spawn_custom_sim(
	terrain: Array,
	parts: Array,
	links: Array = [],
	payloads: Array = [],
	targets: Array = [],
	opts: Dictionary = {}
) -> SimulationController:
	var chal := {
		"id": "audit_sandbox",
		"title": "Audit Sandbox",
		"category": "tutorial",
		"theme": "rooftop",
		"seed": 4242,
		"win_condition": String(opts.get("win_condition", ChallengeModel.WIN_DELIVER_PAYLOAD)),
		"inventory": {},
		"budget": 9999,
		"par_cost": 100,
		"par_time_s": 10.0,
		"time_limit_s": float(opts.get("time_limit_s", 12.0)),
		"gravity_scale": float(opts.get("gravity_scale", 1.0)),
		"wind_force": opts.get("wind_force", [0.0, 0.0]),
		"wind_gust": false,
		"rain_enabled": bool(opts.get("rain_enabled", false)),
		"build_zones": [],
		"anchors": opts.get("anchors", []),
		"terrain_blocks": terrain,
		"water_zones": opts.get("water_zones", []),
		"hazards": opts.get("hazards", []),
		"payloads": payloads,
		"targets": targets,
	}
	var bp := BlueprintModel.create_empty("audit_sandbox", 4242)
	for pt in parts:
		bp.add_part(pt[0], pt[1], pt[2], pt[3] if pt.size() > 3 else -99999.0, pt[4] if pt.size() > 4 else false)
	for lk in links:
		var aloc: Vector2 = lk[3] if lk.size() > 3 else Vector2.ZERO
		var bloc: Vector2 = lk[4] if lk.size() > 4 else Vector2.ZERO
		var pval: float = lk[5] if lk.size() > 5 else -99999.0
		bp.add_link(lk[0], lk[1], lk[2], aloc, bloc, pval)
	var sim := SimulationController.new()
	root.add_child(sim)
	sim.start_simulation(chal, bp, false)
	return sim


func _cleanup(sim: SimulationController) -> void:
	sim.stop_simulation()
	sim.queue_free()
	await process_frame


func _assert(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
		print("PASS %s" % msg)
	else:
		failed += 1
		push_error("FAIL %s" % msg)


func _test_slipper_bounce_and_egg_cushion() -> void:
	# Drop egg from 2.2m onto stone vs slipper cushion
	var sim_hard := _spawn_custom_sim(
		[{"pos": [0.0, -0.5], "size": [10.0, 1.0], "rot_deg": 0.0, "kind": "stone"}],
		[],
		[],
		[{"id": "egg_1", "kind": "egg", "pos": [0.0, 2.2], "mass": 0.75, "fragile_impulse": 4.2}]
	)
	for _i in range(70):
		await physics_frame
		if not sim_hard.is_running:
			break
	var hard_broke := bool(sim_hard.payload_bodies[0].get("broken", false))
	await _cleanup(sim_hard)

	var sim_pad := _spawn_custom_sim(
		[{"pos": [0.0, -0.5], "size": [10.0, 1.0], "rot_deg": 0.0, "kind": "stone"}],
		[["slipper", Vector2(0.0, 0.14), 0.0]],
		[],
		[{"id": "egg_1", "kind": "egg", "pos": [0.0, 2.2], "mass": 0.75, "fragile_impulse": 4.2}]
	)
	var peak_rebound := 0.0
	for i in range(95):
		await physics_frame
		if not sim_pad.is_running:
			break
		if i > 28:
			peak_rebound = maxf(peak_rebound, sim_pad.payload_bodies[0]["body"].position.y)
	var pad_survived := not bool(sim_pad.payload_bodies[0].get("broken", false))
	await _cleanup(sim_pad)
	_assert(hard_broke, "AUDIT_SLIPPER: Bare stone drop cracks fragile egg as expected")
	_assert(pad_survived and peak_rebound > 0.65, "AUDIT_SLIPPER: Cushioning slipper saves egg (rebound=%.2fm)" % peak_rebound)


func _test_balloon_lift() -> void:
	# Two default balloons tethered to a mango (1.0kg) should lift cleanly above y=2.0
	var sim := _spawn_custom_sim(
		[{"pos": [0.0, -0.5], "size": [12.0, 1.0], "rot_deg": 0.0, "kind": "stone"}],
		[
			["balloon", Vector2(-0.5, 2.5), 0.0, 1.2],
			["balloon", Vector2(0.5, 2.5), 0.0, 1.2],
			["bucket", Vector2(0.0, 1.0), 0.0]
		],
		[
			["rope", "p_001", "p_003", Vector2(0.0, -0.44), Vector2(-0.4, 0.3)],
			["rope", "p_002", "p_003", Vector2(0.0, -0.44), Vector2(0.4, 0.3)]
		]
	)
	for _i in range(90):
		await physics_frame
	var bucket_y := float(sim.built_data["part_bodies"]["p_003"].position.y)
	await _cleanup(sim)
	_assert(bucket_y > 1.8, "AUDIT_BALLOON: Twin balloons lift 1.1kg bucket to y=%.2fm" % bucket_y)


func _test_umbrella_and_cardboard_parachute() -> void:
	# Umbrella slowing freefall compared to bare brick-like bucket
	var sim_free := _spawn_custom_sim([], [["bucket", Vector2(0.0, 8.0), 0.0]])
	for _i in range(60):
		await physics_frame
	var free_vy := float(sim_free.built_data["part_bodies"]["p_001"].linear_velocity.y)
	await _cleanup(sim_free)

	var sim_chute := _spawn_custom_sim(
		[],
		[["bucket", Vector2(0.0, 8.0), 0.0], ["umbrella", Vector2(0.0, 9.2), 0.0]],
		[["rope", "p_002", "p_001", Vector2(0.0, -0.24), Vector2(0.0, 0.3)]]
	)
	for _i in range(60):
		await physics_frame
	var chute_vy := float(sim_chute.built_data["part_bodies"]["p_001"].linear_velocity.y)
	await _cleanup(sim_chute)

	# Tilted cardboard wing should glide measurably forward (+X) as it descends
	var sim_glide := _spawn_custom_sim([], [["cardboard_sheet", Vector2(0.0, 7.0), -18.0]])
	for _i in range(90):
		await physics_frame
	var glide_x := float(sim_glide.built_data["part_bodies"]["p_001"].position.x)
	await _cleanup(sim_glide)

	_assert(absf(chute_vy) < absf(free_vy) * 0.72, "AUDIT_UMBRELLA: Parachute slows descent (chute_vy=%.2f vs free=%.2f)" % [chute_vy, free_vy])
	_assert(glide_x > 0.65, "AUDIT_CARDBOARD_GLIDE: Tilted cardboard glides forward (x=%.2fm)" % glide_x)


func _test_old_fan_thrust_and_orientation() -> void:
	var sim := _spawn_custom_sim(
		[{"pos": [0.0, -0.5], "size": [20.0, 1.0], "rot_deg": 0.0, "kind": "stone"}],
		[["old_fan", Vector2(-3.0, 0.4), 0.0, 1.4]]
	)
	for _i in range(60):
		await physics_frame
	var x_end := float(sim.built_data["part_bodies"]["p_001"].position.x)
	await _cleanup(sim)
	_assert(x_end > 0.0, "AUDIT_FAN: Level fan thrusts smoothly right (+X=%.2fm)" % x_end)


func _test_plastic_bottle_buoyancy() -> void:
	var sim := _spawn_custom_sim(
		[{"pos": [0.0, -2.5], "size": [14.0, 1.0], "rot_deg": 0.0, "kind": "bed"}],
		[
			["plastic_bottle", Vector2(-0.8, 0.2), 0.0],
			["plastic_bottle", Vector2(0.8, 0.2), 0.0],
			["wooden_plank", Vector2(0.0, 0.5), 0.0]
		],
		[],
		[],
		[],
		{"water_zones": [{"pos": [0.0, -0.9], "size": [12.0, 2.2]}]}
	)
	for _i in range(90):
		await physics_frame
	var plank_y := float(sim.built_data["part_bodies"]["p_003"].position.y)
	await _cleanup(sim)
	_assert(plank_y > -0.15 and plank_y < 1.2, "AUDIT_BUOYANCY: Twin bottles float loaded plank cleanly at waterline (y=%.2fm)" % plank_y)


func _test_wheel_motor_climb() -> void:
	var sim := _spawn_custom_sim(
		[
			{"pos": [-4.0, -0.5], "size": [8.0, 1.0], "rot_deg": 0.0, "kind": "terracotta"},
			{"pos": [3.6, 1.1], "size": [8.5, 1.0], "rot_deg": 20.0, "kind": "terracotta"}
		],
		[
			["wooden_plank", Vector2(-4.0, 0.8), 0.0],
			["bicycle_wheel", Vector2(-4.9, 0.5), 0.0, 6.0],
			["bicycle_wheel", Vector2(-3.1, 0.5), 0.0, 6.0],
			["small_motor", Vector2(-4.0, 0.52), 0.0, 95.0]
		]
	)
	for _i in range(160):
		await physics_frame
	var p := Vector3(sim.built_data["part_bodies"]["p_001"].position)
	var rot := float(sim.built_data["part_bodies"]["p_001"].rotation.z)
	await _cleanup(sim)
	_assert(p.x > 2.5 and p.y > 1.5 and absf(rot) < 0.8, "AUDIT_MOTOR_CART: Climbs 20-deg slope upright (pos=%.2f,%.2f rot=%.2f)" % [p.x, p.y, rot])


func _test_hinge_and_small_motor_isolation() -> void:
	# Moving frame stand attached via small_motor to a swinging bamboo arm (even close together!) must spin freely!
	var sim := _spawn_custom_sim(
		[{"pos": [0.0, -0.5], "size": [10.0, 1.0], "rot_deg": 0.0, "kind": "stone"}],
		[
			["wooden_plank", Vector2(0.0, 0.15), 0.0],
			["bamboo_stick", Vector2(0.0, 0.95), 90.0],
			["small_motor", Vector2(0.0, 1.65), 0.0, 140.0],
			["bamboo_stick", Vector2(0.8, 1.65), 0.0]
		]
	)
	var joints: Array = sim.built_data.get("joints", [])
	var max_abs_rot := 0.0
	for _i in range(45):
		await physics_frame
		max_abs_rot = maxf(max_abs_rot, absf(float(sim.built_data["part_bodies"]["p_004"].rotation.z)))
	await _cleanup(sim)
	_assert(joints.size() >= 3 and max_abs_rot > 0.6, "AUDIT_MOTOR_ISOLATION: Frame->Motor->Arm spins cleanly without bypass weld (rot=%.2f)" % max_abs_rot)


func _test_pulley_winch_assist() -> void:
	# Overhead anchored pulley with Winch Assist = 1.0 reels a hanging bucket upward!
	var sim := _spawn_custom_sim(
		[{"pos": [0.0, -0.5], "size": [10.0, 1.0], "rot_deg": 0.0, "kind": "stone"}],
		[
			["pulley", Vector2(0.0, 4.5), 0.0, 1.0],
			["bucket", Vector2(0.0, 1.0), 0.0]
		],
		[["rope", "p_001", "p_002", Vector2.ZERO, Vector2(0.0, 0.3)]],
		[],
		[],
		{"anchors": [{"id": "anchor_top", "pos": [0.0, 4.5]}]}
	)
	for _i in range(90):
		await physics_frame
	var bucket_y := float(sim.built_data["part_bodies"]["p_002"].position.y)
	await _cleanup(sim)
	_assert(bucket_y > 2.0, "AUDIT_PULLEY_WINCH: Winch Assist=1.0 reels hanging bucket upward to y=%.2fm" % bucket_y)


func _test_rubber_band_vs_spring_link() -> void:
	# Anchored rubber band pulls bucket rapidly toward target; anchored spring holds weight elastically
	var sim := _spawn_custom_sim(
		[],
		[["bucket", Vector2(-3.0, 2.0), 0.0]],
		[["rubber_band", "p_001", "anc_r", Vector2.ZERO, Vector2.ZERO, 2.0]],
		[],
		[],
		{"anchors": [{"id": "anc_r", "pos": [2.0, 2.5]}]}
	)
	for _i in range(45):
		await physics_frame
	var bx := float(sim.built_data["part_bodies"]["p_001"].position.x)
	await _cleanup(sim)
	_assert(bx > -0.5, "AUDIT_RUBBER_BAND: Stretched rubber band slings bucket fast (x=%.2fm)" % bx)


func _test_goal_basket_fast_capture() -> void:
	# Fast moving mango fired into goal basket should register goal win reliably without tunneling/bouncing out too fast!
	var sim := _spawn_custom_sim(
		[{"pos": [6.0, 0.0], "size": [6.0, 1.0], "rot_deg": 0.0, "kind": "stone"}],
		[],
		[],
		[{"id": "mango_1", "kind": "mango", "pos": [5.5, 2.5], "mass": 1.0, "fragile_impulse": 999.0}],
		[{"id": "goal_1", "kind": "goal_zone", "pos": [6.0, 1.4], "size": [3.2, 2.2], "required_count": 1}]
	)
	# Give fast horizontal speed entering basket
	sim.payload_bodies[0]["body"].linear_velocity = Vector3(8.5, -2.0, 0.0)
	var won := false
	for _i in range(90):
		await physics_frame
		if not sim.is_running:
			won = true
			break
	await _cleanup(sim)
	_assert(won, "AUDIT_GOAL_CAPTURE: Fast parabolic mango entering goal basket wins reliably")
