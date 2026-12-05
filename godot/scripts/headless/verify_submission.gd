extends SceneTree

func _initialize() -> void:
	OS.low_processor_usage_mode_sleep_usec = 0
	var args := OS.get_cmdline_user_args()
	var job_path := ""
	var out_path := ""
	var i := 0
	while i < args.size():
		if args[i] == "--job" and i + 1 < args.size():
			job_path = args[i + 1]
			i += 2
		elif args[i] == "--out" and i + 1 < args.size():
			out_path = args[i + 1]
			i += 2
		else:
			if job_path.is_empty():
				job_path = args[i]
			i += 1

	if job_path.is_empty() or not FileAccess.file_exists(job_path):
		_emit_result(out_path, {"ok": false, "error": "Missing or unreadable job file"}, 1)
		return

	var raw := FileAccess.get_file_as_string(job_path)
	var parsed: Variant = JSON.parse_string(raw)
	if not (parsed is Dictionary):
		_emit_result(out_path, {"ok": false, "error": "Invalid job JSON"}, 1)
		return

	var job: Dictionary = parsed
	var req_ver := String(job.get("ruleset_version", ScoringEngine.RULESET_VERSION))
	if req_ver != ScoringEngine.RULESET_VERSION:
		_emit_result(out_path, {"ok": false, "error": "Ruleset version mismatch: %s" % req_ver}, 1)
		return

	var bp_dict: Variant = job.get("blueprint", {})
	if not (bp_dict is Dictionary):
		_emit_result(out_path, {"ok": false, "error": "Missing blueprint"}, 1)
		return
	var bp := BlueprintModel.from_dict(bp_dict)
	if job.has("seed"):
		bp.seed = int(job["seed"])

	var chal: Dictionary = {}
	if job.has("challenge") and job["challenge"] is Dictionary:
		chal = (job["challenge"] as Dictionary).duplicate(true)
	else:
		chal = ChallengeRegistry.get_by_id(bp.challenge_id)
	if chal.is_empty():
		_emit_result(out_path, {"ok": false, "error": "Unknown challenge_id: %s" % bp.challenge_id}, 1)
		return
	if job.has("seed"):
		chal["seed"] = int(job["seed"])

	var enforce_inv := bool(job.get("enforce_inventory", true))
	var val_res := bp.validate_against_challenge(chal, enforce_inv)
	if not bool(val_res.get("ok", false)):
		_emit_result(out_path, {"ok": false, "error": "Validation failed", "validation_errors": val_res.get("errors", [])}, 1)
		return

	await process_frame
	var sim := SimulationController.new()
	root.add_child(sim)

	var done_box := {"finished": false, "result": {}}
	sim.simulation_finished.connect(func(res: Dictionary) -> void:
		done_box["finished"] = true
		done_box["result"] = res
	)
	sim.start_simulation(chal, bp, true)

	var safety_ticks := maxi(300, int(round(float(chal.get("time_limit_s", 25.0)) * 60.0)) + 120)
	var step := 0
	while not bool(done_box["finished"]) and step < safety_ticks:
		await physics_frame
		step += 1

	sim.stop_simulation()
	sim.queue_free()
	await process_frame

	if not bool(done_box["finished"]):
		_emit_result(out_path, {"ok": false, "error": "Simulation timed out"}, 1)
		return

	var final_res: Dictionary = done_box["result"]
	var replay_dict: Dictionary = final_res.get("replay", {})
	var replay_hash := JSON.stringify(replay_dict.get("frames", [])).sha256_text()
	_emit_result(out_path, {
		"ok": true,
		"verified": true,
		"challenge_id": bp.challenge_id,
		"blueprint_hash": bp.canonical_hash(),
		"replay_hash": replay_hash,
		"score_result": {
			"completed": bool(final_res.get("completed", false)),
			"score": int(final_res.get("score", 0)),
			"stars": int(final_res.get("stars", 0)),
			"medal": String(final_res.get("medal", "Incomplete")),
			"elapsed_s": float(final_res.get("elapsed_s", 0.0)),
			"cost": int(final_res.get("cost", 0)),
			"parts_used": int(final_res.get("parts_used", 0)),
			"efficiency_bonus": int(final_res.get("efficiency_bonus", 0)),
			"speed_bonus": int(final_res.get("speed_bonus", 0)),
			"integrity_bonus": int(final_res.get("integrity_bonus", 0)),
			"reason": String(final_res.get("reason", "")),
			"ruleset_version": ScoringEngine.RULESET_VERSION,
		},
		"replay": replay_dict,
	}, 0)


func _emit_result(out_path: String, payload: Dictionary, exit_code: int) -> void:
	var txt := JSON.stringify(payload)
	if not out_path.is_empty():
		var f := FileAccess.open(out_path, FileAccess.WRITE)
		if f != null:
			f.store_string(txt)
			f.close()
	print("VERIFY_JSON:" + txt)
	quit(exit_code)
