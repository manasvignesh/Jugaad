extends SceneTree


func _initialize() -> void:
	OS.low_processor_usage_mode_sleep_usec = 0
	await process_frame
	var main_packed := load("res://scenes/main.tscn") as PackedScene
	var main_scene := main_packed.instantiate()
	root.add_child(main_scene)
	await process_frame

	var ws: Node = main_scene.get_node("ConstructionWorkspace")
	var chal := ChallengeRegistry.get_by_id("surv_10_grand_jugaad_finale")
	var bp := BlueprintModel.create_empty("surv_10_grand_jugaad_finale", int(chal["seed"]))
	bp.add_part("wooden_plank", Vector2(-7.0, 1.5), 0.0)
	bp.add_part("plastic_bottle", Vector2(-7.6, 1.15), 0.0)
	bp.add_part("plastic_bottle", Vector2(-6.4, 1.15), 0.0)
	bp.add_part("bicycle_wheel", Vector2(-7.8, 1.15), 0.0)
	bp.add_part("bicycle_wheel", Vector2(-6.2, 1.15), 0.0)
	bp.add_part("small_motor", Vector2(-7.0, 1.8), 0.0, 160.0)
	bp.add_part("umbrella", Vector2(-7.0, 2.7), 0.0)
	ws.setup_challenge(chal, bp)
	ws.start_play_simulation()
	# Uncap FPS after MobilePlatform initializes so benchmark measures true CPU/render frame time
	Engine.max_fps = 0

	for _w in range(20):
		await process_frame

	var samples := PackedFloat64Array()
	var prev := Time.get_ticks_usec()
	for _f in range(240):
		await process_frame
		var now := Time.get_ticks_usec()
		samples.append(float(now - prev) / 1000.0)
		prev = now

	samples.sort()
	var avg := 0.0
	for v in samples:
		avg += v / float(samples.size())
	var p95 := samples[int(samples.size() * 0.95)]
	var p99 := samples[int(samples.size() * 0.99)]
	print("PERF_FRAME_BUDGET avg_ms=%.2f p95_ms=%.2f p99_ms=%.2f max_ms=%.2f" % [avg, p95, p99, samples[-1]])
	main_scene.queue_free()
	await process_frame
	quit(1 if p95 > 16.6 else 0)
