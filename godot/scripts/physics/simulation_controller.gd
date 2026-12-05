class_name SimulationController
extends Node3D

signal simulation_started
signal simulation_tick(tick: int, elapsed_s: float, progress: float)
signal simulation_finished(result: Dictionary)
signal feedback_event(tier: String, sfx_key: String, world_pos: Vector3)

const GRAVITY_ACCEL := 9.81
const FIXED_DT := 1.0 / 60.0
const REPLAY_SAMPLE_INTERVAL := 3

var is_running: bool = false
var is_replay_mode: bool = false
var current_tick: int = 0
var max_ticks: int = 1800
var challenge: Dictionary = {}
var blueprint: BlueprintModel = null
var rng: RandomNumberGenerator = RandomNumberGenerator.new()

var world_container: Node3D
var debris_container: Node3D
var contraption_container: Node3D
var debris_pool: ObjectPool

var anchor_bodies: Dictionary = {}
var payload_bodies: Array[Dictionary] = []
var water_rects: Array[Rect2] = []
var target_zones: Array[Dictionary] = []
var switch_states: Dictionary = {}
var debris_spawners: Array[Dictionary] = []
var spike_rects: Array[Rect2] = []

var built_data: Dictionary = {}
var _prev_velocities: Dictionary = {}
var _control_timeline: Array[Dictionary] = []
var _control_cursor: int = 0
var _live_motor_dir: float = 1.0
var _live_fans_enabled: bool = true

var _hold_timer_s: float = 0.0
var _survive_timer_s: float = 0.0
var _broken_joints_count: int = 0
var _payload_broken: bool = false
var _water_splashed_ids: Dictionary = {}
var _water_surfaces: Array[Node3D] = []
var _water_anim_t: float = 0.0
var _replay_frames: Array[Dictionary] = []
var _last_hit_sfx_tick: int = -10


func _ready() -> void:
	set_physics_process(false)
	world_container = Node3D.new()
	world_container.name = "WorldContainer"
	add_child(world_container)
	debris_container = Node3D.new()
	debris_container.name = "DebrisContainer"
	add_child(debris_container)
	contraption_container = Node3D.new()
	contraption_container.name = "ContraptionContainer"
	add_child(contraption_container)
	debris_pool = ObjectPool.new(debris_container, _create_debris_body, 8, 28)


func _create_debris_body() -> RigidBody3D:
	var rb := RigidBody3D.new()
	rb.name = "DebrisStone"
	rb.axis_lock_linear_z = true
	rb.axis_lock_angular_x = true
	rb.axis_lock_angular_y = true
	rb.collision_layer = ContraptionBuilder3D.LAYER_HAZARD
	rb.collision_mask = ContraptionBuilder3D.LAYER_WORLD | ContraptionBuilder3D.LAYER_STRUCTURE | ContraptionBuilder3D.LAYER_WHEEL | ContraptionBuilder3D.LAYER_PAYLOAD
	rb.continuous_cd = true
	var cs := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 0.24
	cs.shape = sph
	rb.add_child(cs)
	var m := SphereMesh.new()
	m.radius = 0.24
	m.height = 0.48
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = MeshFactory.get_mat(Color(0.45, 0.42, 0.40), 0.9, 0.1)
	rb.add_child(mi)
	rb.freeze = true
	return rb


func load_environment_only(p_challenge: Dictionary) -> void:
	stop_simulation()
	challenge = p_challenge.duplicate(true)
	_clear_containers()
	_build_environment(challenge)


func start_simulation(p_challenge: Dictionary, p_blueprint: BlueprintModel, record_replay: bool = true) -> void:
	stop_simulation()
	challenge = p_challenge.duplicate(true)
	blueprint = p_blueprint.clone()
	is_replay_mode = false
	_clear_containers()
	_build_environment(challenge)

	rng.seed = int(challenge.get("seed", 1))
	current_tick = 0
	max_ticks = maxi(180, int(round(float(challenge.get("time_limit_s", 25.0)) * 60.0)))
	_hold_timer_s = 0.0
	_survive_timer_s = 0.0
	_broken_joints_count = 0
	_payload_broken = false
	_water_splashed_ids.clear()
	_prev_velocities.clear()
	_replay_frames.clear()
	_live_motor_dir = 1.0
	_live_fans_enabled = true

	_control_timeline = blueprint.controls.duplicate(true)
	_control_timeline.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a.get("tick", 0)) < int(b.get("tick", 0))
	)
	_control_cursor = 0

	built_data = ContraptionBuilder3D.build_contraption(contraption_container, blueprint, anchor_bodies)
	for pid in built_data.get("part_bodies", {}).keys():
		var rb: RigidBody3D = built_data["part_bodies"][pid]
		rb.gravity_scale = float(challenge.get("gravity_scale", 1.0))
		_prev_velocities[rb.get_instance_id()] = Vector3.ZERO
	for pb in payload_bodies:
		var prb: RigidBody3D = pb["body"]
		prb.gravity_scale = float(challenge.get("gravity_scale", 1.0))
		_prev_velocities[prb.get_instance_id()] = Vector3.ZERO

	is_running = true
	set_physics_process(true)
	simulation_started.emit()
	if record_replay:
		_capture_replay_frame()


func record_live_control(action: String, value: float, part_id: String = "__all__") -> void:
	if not is_running or is_replay_mode:
		return
	var evt := {"tick": current_tick, "part_id": part_id, "action": action, "value": value}
	if blueprint != null:
		blueprint.controls.append(evt)
	_apply_control_event(evt)


func _apply_control_event(evt: Dictionary) -> void:
	var action := String(evt.get("action", ""))
	var val := float(evt.get("value", 0.0))
	var pid := String(evt.get("part_id", "__all__"))
	if action == "motor_dir":
		_live_motor_dir = clampf(val, -1.0, 1.0)
	elif action == "fan_toggle":
		_live_fans_enabled = val >= 0.5
		for f in built_data.get("fan_bodies", []):
			if pid == "__all__" or String(f.get("id", "")) == pid:
				f["active"] = _live_fans_enabled
	elif action == "release_links":
		for l in built_data.get("link_entries", []):
			if (pid == "__all__" or String(l.get("id", "")) == pid) and String(l.get("type", "")) == "rope":
				l["broken"] = true
				if is_instance_valid(l.get("visual")):
					(l["visual"] as Node3D).visible = false
	elif action == "pop_balloons":
		for b in built_data.get("balloon_bodies", []):
			if not bool(b.get("popped", false)):
				b["popped"] = true
				var rb: RigidBody3D = b["body"]
				rb.visible = false
				rb.collision_layer = 0
				rb.collision_mask = 0
				feedback_event.emit("small", "balloon_pop", rb.global_position)


func stop_simulation() -> void:
	is_running = false
	set_physics_process(false)
	var am := Services.audio()
	if is_instance_valid(am):
		am.set_motor_active(false)
	debris_pool.release_all()


func _clear_containers() -> void:
	debris_pool.release_all()
	for child in world_container.get_children():
		child.queue_free()
	for child in contraption_container.get_children():
		child.queue_free()
	anchor_bodies.clear()
	payload_bodies.clear()
	water_rects.clear()
	target_zones.clear()
	switch_states.clear()
	debris_spawners.clear()
	spike_rects.clear()
	_water_surfaces.clear()
	built_data.clear()


func _build_environment(chal: Dictionary) -> void:
	var theme := String(chal.get("theme", "rooftop"))
	# 1. Terrain Blocks
	for tb in chal.get("terrain_blocks", []):
		if not (tb is Dictionary):
			continue
		var pos: Array = tb.get("pos", [0.0, 0.0])
		var sz: Array = tb.get("size", [4.0, 1.0])
		var rot_deg := float(tb.get("rot_deg", 0.0))
		var kind := String(tb.get("kind", "terracotta"))

		var sb := StaticBody3D.new()
		sb.position = Vector3(float(pos[0]), float(pos[1]), 0.0)
		sb.rotation_degrees = Vector3(0, 0, rot_deg)
		sb.collision_layer = ContraptionBuilder3D.LAYER_WORLD
		sb.collision_mask = 0
		var pm := PhysicsMaterial.new()
		pm.friction = 0.82
		pm.bounce = 0.08
		sb.physics_material_override = pm

		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(float(sz[0]), float(sz[1]), 2.2)
		cs.shape = box
		sb.add_child(cs)

		var bm := BoxMesh.new()
		bm.size = Vector3(float(sz[0]), float(sz[1]), 2.2)
		var mi := MeshInstance3D.new()
		mi.mesh = bm
		mi.material_override = MeshFactory.get_terrain_mat(kind, _terrain_color(kind, theme))
		sb.add_child(mi)
		# Handcrafted non-colliding top coping rim (whitewashed plaster on terracotta/stone, warm plank trim on wood)
		if float(sz[1]) >= 0.35:
			var trim := BoxMesh.new()
			trim.size = Vector3(float(sz[0]) + 0.08, 0.12, 2.28)
			var tmi := MeshInstance3D.new()
			tmi.mesh = trim
			tmi.position = Vector3(0.0, float(sz[1]) * 0.5 - 0.04, 0.0)
			var trim_col := Color(0.95, 0.91, 0.82) if (kind == "terracotta" or kind == "stone") else Color(0.72, 0.48, 0.26)
			tmi.material_override = MeshFactory.get_mat(trim_col, 0.72, 0.04)
			sb.add_child(tmi)
		world_container.add_child(sb)

	# 2. World Anchors
	for anc in chal.get("anchors", []):
		if not (anc is Dictionary):
			continue
		var aid := String(anc.get("id", ""))
		var pos: Array = anc.get("pos", [0.0, 0.0])
		var sb := StaticBody3D.new()
		sb.name = "Anchor_" + aid
		sb.position = Vector3(float(pos[0]), float(pos[1]), 0.0)
		sb.collision_layer = 0
		sb.collision_mask = 0
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.18
		cyl.bottom_radius = 0.18
		cyl.height = 0.55
		var mi := MeshInstance3D.new()
		mi.mesh = cyl
		mi.rotation_degrees = Vector3(90, 0, 0)
		mi.material_override = MeshFactory.get_mat(Color(0.92, 0.72, 0.22), 0.3, 0.85, 1.0, 0.2)
		sb.add_child(mi)
		var plate := CylinderMesh.new()
		plate.top_radius = 0.28
		plate.bottom_radius = 0.30
		plate.height = 0.14
		var pmi := MeshInstance3D.new()
		pmi.mesh = plate
		pmi.position = Vector3(0.0, 0.0, -0.22)
		pmi.rotation_degrees = Vector3(90, 0, 0)
		pmi.material_override = MeshFactory.get_mat(Color(0.32, 0.22, 0.14), 0.78, 0.1)
		sb.add_child(pmi)
		world_container.add_child(sb)
		anchor_bodies[aid] = sb

	# 3. Water Zones
	for wz in chal.get("water_zones", []):
		if not (wz is Dictionary):
			continue
		var pos: Array = wz.get("pos", [0.0, 0.0])
		var sz: Array = wz.get("size", [6.0, 2.0])
		var rect := Rect2(float(pos[0]) - float(sz[0]) * 0.5, float(pos[1]) - float(sz[1]) * 0.5, float(sz[0]), float(sz[1]))
		water_rects.append(rect)
		var wm := BoxMesh.new()
		wm.size = Vector3(float(sz[0]), float(sz[1]), 2.4)
		var wmi := MeshInstance3D.new()
		wmi.mesh = wm
		wmi.position = Vector3(float(pos[0]), float(pos[1]), 0.0)
		wmi.material_override = MeshFactory.get_mat(Color(0.12, 0.60, 0.84), 0.10, 0.08, 0.56)
		world_container.add_child(wmi)
		# Glistening surface foam crest
		var crest_root := Node3D.new()
		crest_root.position = Vector3(float(pos[0]), float(pos[1]) + float(sz[1]) * 0.5 - 0.04, 0.0)
		crest_root.set_meta("base_y", crest_root.position.y)
		var cm := BoxMesh.new()
		cm.size = Vector3(float(sz[0]), 0.09, 2.44)
		var cmi := MeshInstance3D.new()
		cmi.mesh = cm
		cmi.material_override = MeshFactory.get_mat(Color(0.76, 0.95, 1.0), 0.15, 0.0, 0.72, 0.25)
		crest_root.add_child(cmi)
		world_container.add_child(crest_root)
		_water_surfaces.append(crest_root)

	# 4. Hazards (spikes + debris spawners)
	for hz in chal.get("hazards", []):
		if not (hz is Dictionary):
			continue
		var hkind := String(hz.get("kind", "spikes"))
		var pos: Array = hz.get("pos", [0.0, 0.0])
		if hkind == "spikes":
			var sz: Array = hz.get("size", [2.0, 0.5])
			var rect := Rect2(float(pos[0]) - float(sz[0]) * 0.5, float(pos[1]) - float(sz[1]) * 0.5, float(sz[0]), float(sz[1]))
			spike_rects.append(rect)
			var count := maxi(2, int(float(sz[0]) / 0.45))
			for s_i in range(count):
				var cone := CylinderMesh.new()
				cone.top_radius = 0.02
				cone.bottom_radius = 0.16
				cone.height = float(sz[1])
				var sm := MeshInstance3D.new()
				sm.mesh = cone
				var sx := rect.position.x + (float(s_i) + 0.5) * (float(sz[0]) / float(count))
				sm.position = Vector3(sx, float(pos[1]), 0.0)
				sm.material_override = MeshFactory.get_mat(Color(0.86, 0.20, 0.22), 0.4, 0.4, 1.0, 0.15)
				world_container.add_child(sm)
		elif hkind == "debris_spawner":
			debris_spawners.append({
				"pos": Vector2(float(pos[0]), float(pos[1])),
				"width": float(hz.get("width", 4.0)),
				"interval_ticks": maxi(12, int(round(float(hz.get("interval_s", 0.7)) * 60.0))),
				"mass": float(hz.get("mass", 1.0)),
				"next_tick": 25,
			})

	# 5. Targets
	for tgt in chal.get("targets", []):
		if not (tgt is Dictionary):
			continue
		var tkind := String(tgt.get("kind", "goal_zone"))
		var pos: Array = tgt.get("pos", [0.0, 0.0])
		var sz: Array = tgt.get("size", [2.5, 2.0])
		var tid := String(tgt.get("id", "goal"))
		var entry := {
			"id": tid,
			"kind": tkind,
			"rect": Rect2(float(pos[0]) - float(sz[0]) * 0.5, float(pos[1]) - float(sz[1]) * 0.5, float(sz[0]), float(sz[1])),
			"min_y": float(tgt.get("min_y", float(pos[1]))),
			"duration_s": float(tgt.get("duration_s", tgt.get("hold_seconds", 4.5))),
			"required_count": int(tgt.get("required_count", 1)),
			"visual": null,
		}
		if tkind == "goal_zone" or tkind == "survive_duration":
			var gm := BoxMesh.new()
			gm.size = Vector3(float(sz[0]), float(sz[1]), 1.6)
			var gmi := MeshInstance3D.new()
			gmi.mesh = gm
			gmi.position = Vector3(float(pos[0]), float(pos[1]), 0.0)
			var col := Color(0.22, 0.84, 0.46) if tkind == "goal_zone" else Color(0.32, 0.72, 0.96)
			gmi.material_override = MeshFactory.get_mat(col, 0.4, 0.0, 0.22, 0.22)
			world_container.add_child(gmi)
			entry["visual"] = gmi
			# Handcrafted woven cane goal frame posts + glowing floor mat so goal stands out clearly
			var mat_col := Color(0.86, 0.66, 0.32) if tkind == "goal_zone" else Color(0.26, 0.70, 0.92)
			var pad := BoxMesh.new()
			pad.size = Vector3(float(sz[0]), 0.10, 1.72)
			var pad_mi := MeshInstance3D.new()
			pad_mi.mesh = pad
			pad_mi.position = Vector3(float(pos[0]), float(pos[1]) - float(sz[1]) * 0.5 + 0.05, 0.0)
			pad_mi.material_override = MeshFactory.get_mat(col.lightened(0.2), 0.4, 0.0, 0.92, 0.35)
			world_container.add_child(pad_mi)
			for side_sign in [-1.0, 1.0]:
				var post := CylinderMesh.new()
				post.top_radius = 0.07
				post.bottom_radius = 0.08
				post.height = float(sz[1])
				var pnode := MeshInstance3D.new()
				pnode.mesh = post
				pnode.position = Vector3(float(pos[0]) + side_sign * (float(sz[0]) * 0.5 - 0.06), float(pos[1]), 0.72)
				pnode.material_override = MeshFactory.get_mat(mat_col, 0.72, 0.0)
				world_container.add_child(pnode)
				var finial := SphereMesh.new()
				finial.radius = 0.12
				finial.height = 0.24
				var fnode := MeshInstance3D.new()
				fnode.mesh = finial
				fnode.position = Vector3(float(pos[0]) + side_sign * (float(sz[0]) * 0.5 - 0.06), float(pos[1]) + float(sz[1]) * 0.5 + 0.06, 0.72)
				fnode.material_override = MeshFactory.get_mat(Color(0.98, 0.76, 0.14), 0.35, 0.25, 1.0, 0.25)
				world_container.add_child(fnode)
		elif tkind == "height_hold":
			var line := BoxMesh.new()
			line.size = Vector3(float(sz[0]), 0.10, 0.6)
			var lmi := MeshInstance3D.new()
			lmi.mesh = line
			lmi.position = Vector3(float(pos[0]), float(entry["min_y"]), 0.0)
			lmi.material_override = MeshFactory.get_mat(Color(0.98, 0.78, 0.16), 0.3, 0.0, 0.75, 0.4)
			world_container.add_child(lmi)
			entry["visual"] = lmi
		elif tkind == "switch_a" or tkind == "switch_b":
			switch_states[tid] = false
			var sw := CylinderMesh.new()
			sw.top_radius = float(sz[0]) * 0.38
			sw.bottom_radius = float(sz[0]) * 0.45
			sw.height = 0.42
			var smi := MeshInstance3D.new()
			smi.mesh = sw
			smi.position = Vector3(float(pos[0]), float(pos[1]), 0.0)
			smi.material_override = MeshFactory.get_mat(Color(0.96, 0.32, 0.24), 0.3, 0.5, 1.0, 0.2)
			world_container.add_child(smi)
			entry["visual"] = smi
		target_zones.append(entry)

	# 6. Payloads
	for pl in chal.get("payloads", []):
		if not (pl is Dictionary):
			continue
		var pkind := String(pl.get("kind", "mango"))
		var pos: Array = pl.get("pos", [0.0, 1.0])
		var rb := RigidBody3D.new()
		rb.name = "Payload_" + String(pl.get("id", "p"))
		rb.position = Vector3(float(pos[0]), float(pos[1]), 0.0)
		rb.mass = float(pl.get("mass", 1.0))
		rb.linear_damp = 0.06
		rb.angular_damp = 0.10
		rb.axis_lock_linear_z = true
		rb.axis_lock_angular_x = true
		rb.axis_lock_angular_y = true
		rb.continuous_cd = true
		rb.contact_monitor = true
		rb.max_contacts_reported = 4
		rb.collision_layer = ContraptionBuilder3D.LAYER_PAYLOAD
		rb.collision_mask = ContraptionBuilder3D.LAYER_WORLD | ContraptionBuilder3D.LAYER_STRUCTURE | ContraptionBuilder3D.LAYER_WHEEL | ContraptionBuilder3D.LAYER_PAYLOAD | ContraptionBuilder3D.LAYER_HAZARD

		var pm := PhysicsMaterial.new()
		pm.friction = 0.62 if pkind != "water_drop" else 0.05
		pm.bounce = 0.18 if pkind != "egg" else 0.06
		rb.physics_material_override = pm

		var cs := CollisionShape3D.new()
		if pkind == "parcel" or pkind == "heavy_crate":
			var bx := BoxShape3D.new()
			bx.size = Vector3(0.64, 0.52, 0.52) if pkind == "parcel" else Vector3(0.76, 0.76, 0.76)
			cs.shape = bx
		else:
			var sph := SphereShape3D.new()
			sph.radius = 0.21 if pkind == "water_drop" else 0.30
			cs.shape = sph
		rb.add_child(cs)
		rb.add_child(MeshFactory.build_payload_visual(pkind))
		world_container.add_child(rb)

		payload_bodies.append({
			"id": String(pl.get("id", "")),
			"kind": pkind,
			"body": rb,
			"fragile_impulse": float(pl.get("fragile_impulse", 999.0)),
			"broken": false,
		})


func _terrain_color(kind: String, theme: String) -> Color:
	match kind:
		"terracotta": return Color(0.78, 0.38, 0.25)
		"stone": return Color(0.56, 0.54, 0.50)
		"cobble": return Color(0.42, 0.44, 0.48)
		"wood": return Color(0.58, 0.38, 0.22)
		"bed": return Color(0.32, 0.34, 0.30)
		_:
			return Color(0.68, 0.44, 0.30) if theme == "rooftop" else Color(0.48, 0.46, 0.42)


func _process(delta: float) -> void:
	if _water_surfaces.is_empty():
		return
	var mp := Services.mobile()
	if is_instance_valid(mp) and mp.is_reduced_motion():
		return
	_water_anim_t += delta
	for i in range(_water_surfaces.size()):
		var ws := _water_surfaces[i]
		if is_instance_valid(ws):
			ws.position.y = float(ws.get_meta("base_y", ws.position.y)) + sin(_water_anim_t * 2.6 + float(i) * 1.1) * 0.035


func _physics_process(_delta: float) -> void:
	if not is_running:
		return
	current_tick += 1

	# 1. Process deterministic recorded control timeline events
	while _control_cursor < _control_timeline.size():
		var evt: Dictionary = _control_timeline[_control_cursor]
		if int(evt.get("tick", 0)) <= current_tick:
			_apply_control_event(evt)
			_control_cursor += 1
		else:
			break

	# 2. Apply wind, monsoon rain weakening, buoyancy, motor torque, fan thrust, balloon lift
	var base_wind_arr: Array = challenge.get("wind_force", [0.0, 0.0])
	var wind_x := float(base_wind_arr[0])
	if bool(challenge.get("wind_gust", false)):
		wind_x *= 0.65 + 0.55 * sin(float(current_tick) * FIXED_DT * 2.1)
	var rain_on := bool(challenge.get("rain_enabled", false))

	var any_motor_spinning := false
	for mb in built_data.get("motor_bindings", []):
		var wheel_rb: RigidBody3D = mb["wheel"]
		var chassis_node: Node3D = mb["chassis"]
		if not is_instance_valid(wheel_rb):
			continue
		var target_rad_s := -(float(mb.get("rpm", 120.0)) * _live_motor_dir) * TAU / 60.0
		if absf(target_rad_s) > 0.1:
			any_motor_spinning = true
			var delta_w := target_rad_s - wheel_rb.angular_velocity.z
			var is_wheel: bool = String(wheel_rb.get_meta("part_type", "")) == "bicycle_wheel"
			var is_anchored_shaft := chassis_node is StaticBody3D
			var max_t := 145.0 if is_anchored_shaft else (22.0 if is_wheel else 128.0)
			var gain_k := 15.0 if is_anchored_shaft else (4.2 if is_wheel else 13.5)
			var torque_z := clampf(delta_w * gain_k, -max_t, max_t)
			wheel_rb.apply_torque(Vector3(0.0, 0.0, torque_z))
			if chassis_node is RigidBody3D and not is_anchored_shaft:
				(chassis_node as RigidBody3D).apply_torque(Vector3(0.0, 0.0, -torque_z * (0.02 if is_wheel else 0.12)))
	var am := Services.audio()
	if is_instance_valid(am) and not is_replay_mode:
		am.set_motor_active(any_motor_spinning, _live_motor_dir)

	for fb in built_data.get("fan_bodies", []):
		if not bool(fb.get("active", true)):
			continue
		var rb: RigidBody3D = fb["body"]
		if not is_instance_valid(rb):
			continue
		var dir := rb.global_transform.basis.x.normalized()
		var mag := float(fb.get("thrust", 28.0)) * float(fb.get("power", 1.0))
		rb.apply_central_force(dir * mag)
		var blades := rb.find_child("FanBlades", true, false)
		if blades is Node3D:
			(blades as Node3D).rotate_x(FIXED_DT * 28.0)

	for bb in built_data.get("balloon_bodies", []):
		if bool(bb.get("popped", false)):
			continue
		var rb: RigidBody3D = bb["body"]
		if not is_instance_valid(rb):
			continue
		var lift := float(bb.get("lift", 19.5))
		rb.apply_central_force(Vector3(0.0, lift, 0.0))
		var p2 := Vector2(rb.position.x, rb.position.y)
		for sr in spike_rects:
			if sr.grow(0.35).has_point(p2):
				bb["popped"] = true
				rb.visible = false
				rb.collision_layer = 0
				rb.collision_mask = 0
				feedback_event.emit("small", "balloon_pop", rb.global_position)
				break

	# Apply wind, water buoyancy, and impact checks to all contraption parts
	for pid in built_data.get("part_bodies", {}).keys():
		var rb: RigidBody3D = built_data["part_bodies"][pid]
		if not is_instance_valid(rb) or rb.freeze:
			continue
		_apply_env_forces(rb, wind_x, rain_on)
		_check_impact_damage(rb, String(rb.get_meta("part_type", "")))

	# 3. Link forces (rope, rubber_band, spring)
	for link in built_data.get("link_entries", []):
		if bool(link.get("broken", false)):
			continue
		_step_link_force(link)

	# 4. Debris spawners
	for sp in debris_spawners:
		if current_tick >= int(sp["next_tick"]):
			sp["next_tick"] = current_tick + int(sp["interval_ticks"])
			var d_node := debris_pool.acquire()
			if d_node is RigidBody3D:
				var drb := d_node as RigidBody3D
				var base_pos: Vector2 = sp["pos"]
				var ox := rng.randf_range(-float(sp["width"]) * 0.5, float(sp["width"]) * 0.5)
				drb.position = Vector3(base_pos.x + ox, base_pos.y, 0.0)
				drb.mass = float(sp["mass"])
				drb.linear_velocity = Vector3(wind_x * 0.15, -1.8, 0.0)
				drb.angular_velocity = Vector3.ZERO
				drb.freeze = false

	# 5. Payloads (env forces, fragility, switches)
	for pb in payload_bodies:
		var rb: RigidBody3D = pb["body"]
		if not is_instance_valid(rb) or bool(pb.get("broken", false)):
			continue
		_apply_env_forces(rb, wind_x * 0.45, false)
		var prev_v: Vector3 = _prev_velocities.get(rb.get_instance_id(), rb.linear_velocity)
		var impulse := rb.mass * (rb.linear_velocity - prev_v).length()
		_prev_velocities[rb.get_instance_id()] = rb.linear_velocity
		var p2 := Vector2(rb.position.x, rb.position.y)
		var cushion_factor := 1.0
		for cb in rb.get_colliding_bodies():
			if cb is Node and cb.has_meta("part_type"):
				var ctype := String(cb.get_meta("part_type", ""))
				if ctype == "slipper" or ctype == "balloon":
					cushion_factor = minf(cushion_factor, 0.18)
				elif ctype == "cardboard_sheet" or ctype == "plastic_bottle" or ctype == "umbrella":
					cushion_factor = minf(cushion_factor, 0.36)
		# Also check immediate proximity (<0.72m) so high-bounce separation ticks never drop cushion credit
		if cushion_factor > 0.25:
			for part_rb in built_data.get("part_bodies", {}).values():
				if is_instance_valid(part_rb) and (part_rb as Node3D).position.distance_to(rb.position) <= 0.72:
					var pt := String((part_rb as Node).get_meta("part_type", ""))
					if pt == "slipper" or pt == "balloon":
						cushion_factor = minf(cushion_factor, 0.18)
					elif pt == "cardboard_sheet" or pt == "plastic_bottle" or pt == "umbrella":
						cushion_factor = minf(cushion_factor, 0.36)
		var eff_impulse := impulse * cushion_factor
		var hit_spike := false
		for sr in spike_rects:
			if sr.grow(0.22).has_point(p2):
				hit_spike = true
				break
		if hit_spike or (eff_impulse > float(pb.get("fragile_impulse", 999.0)) and current_tick > 8):
			pb["broken"] = true
			_payload_broken = true
			rb.visible = false
			rb.freeze = true
			feedback_event.emit("large", "fail_comedy", rb.global_position)
		if rb.position.y < -10.0:
			pb["broken"] = true
			_payload_broken = true
			feedback_event.emit("medium", "fail_comedy", rb.global_position)

	# 6. Check win conditions & replay capture
	if current_tick % REPLAY_SAMPLE_INTERVAL == 0:
		_capture_replay_frame()

	var eval := _evaluate_win_condition()
	var elapsed := float(current_tick) * FIXED_DT
	simulation_tick.emit(current_tick, elapsed, float(eval.get("progress", 0.0)))

	if _payload_broken:
		_finish_sim(false, "Payload broke or fell out of bounds!")
	elif bool(eval.get("won", false)):
		_finish_sim(true, String(eval.get("reason", "Objective complete!")))
	elif current_tick >= max_ticks:
		_finish_sim(false, "Time limit reached!")


func _apply_env_forces(rb: RigidBody3D, wind_x: float, rain_on: bool) -> void:
	var p2 := Vector2(rb.position.x, rb.position.y)
	var drag_area := float(rb.get_meta("drag_area", 0.3))
	if absf(wind_x) > 0.05:
		rb.apply_central_force(Vector3(wind_x * drag_area * 1.4, 0.0, 0.0))

	# Aerodynamic wing lift / canopy drag for cardboard gliders & umbrellas
	if drag_area > 1.2:
		var v := rb.linear_velocity
		var p_type := String(rb.get_meta("part_type", ""))
		var wing_normal := rb.global_transform.basis.y.normalized()
		var v_norm := v.dot(wing_normal)
		# Normal resistance creates glide deflecting downward fall along the tilted board chord!
		rb.apply_central_force(-wing_normal * v_norm * absf(v_norm) * drag_area * 1.35)
		rb.apply_central_force(-v * v.length() * drag_area * 0.08)
		if p_type == "cardboard_sheet" and v.y < -0.5:
			var chord := rb.global_transform.basis.x.normalized()
			rb.apply_central_force(chord * clampf(-v_norm, 0.0, 6.0) * 1.4)
		elif p_type == "umbrella":
			# Keep open canopy passively upright like a real chute
			rb.apply_torque(Vector3(0.0, 0.0, -rb.rotation.z * 3.5 - rb.angular_velocity.z * 1.6))

	# Water buoyancy
	var in_water := false
	var sub_depth := 0.0
	for wr in water_rects:
		if wr.grow(0.18).has_point(p2):
			in_water = true
			sub_depth = clampf((wr.end.y - p2.y) / 0.75 + 0.35, 0.15, 1.35)
			break
	if in_water:
		var bid := rb.get_instance_id()
		if not _water_splashed_ids.has(bid):
			_water_splashed_ids[bid] = true
			if rb.linear_velocity.y < -1.0:
				feedback_event.emit("small", "splash", rb.global_position)
		var buoy := float(rb.get_meta("buoyancy", 0.6))
		rb.apply_central_force(Vector3(0.0, rb.mass * GRAVITY_ACCEL * buoy * sub_depth, 0.0))
		if String(rb.get_meta("part_type", "")) == "bicycle_wheel" and absf(rb.angular_velocity.z) > 0.8:
			# Spinning spoked wheel acts as a paddle-wheel in water (CW negative omega drives +X)
			rb.apply_central_force(Vector3(clampf(-rb.angular_velocity.z * 2.8, -32.0, 32.0), 0.0, 0.0))
		rb.linear_velocity *= (1.0 - 1.45 * FIXED_DT)
		rb.angular_velocity *= (1.0 - 1.8 * FIXED_DT)
		if String(rb.get_meta("part_type", "")) == "cardboard_sheet":
			rb.set_meta("durability", maxf(8.0, float(rb.get_meta("durability", 32.0)) - FIXED_DT * 10.0))
	elif rain_on and String(rb.get_meta("part_type", "")) == "cardboard_sheet":
		rb.set_meta("durability", maxf(10.0, float(rb.get_meta("durability", 32.0)) - FIXED_DT * 4.0))


func _check_impact_damage(rb: RigidBody3D, p_type: String) -> void:
	var id := rb.get_instance_id()
	var prev_v: Vector3 = _prev_velocities.get(id, rb.linear_velocity)
	var dv := (rb.linear_velocity - prev_v).length()
	_prev_velocities[id] = rb.linear_velocity
	if dv > 3.6 and current_tick - _last_hit_sfx_tick >= 6:
		_last_hit_sfx_tick = current_tick
		var sfx := "hit_wood"
		if p_type == "plastic_bottle" or p_type == "bucket":
			sfx = "hit_plastic"
		elif p_type == "small_motor" or p_type == "hinge" or p_type == "pulley":
			sfx = "hit_metal"
		elif p_type == "spring":
			sfx = "boing"
		feedback_event.emit("small", sfx, rb.global_position)


func _step_link_force(link: Dictionary) -> void:
	var ba: PhysicsBody3D = link["body_a"]
	var bb: PhysicsBody3D = link["body_b"]
	if not is_instance_valid(ba) or not is_instance_valid(bb):
		return
	var l_type := String(link["type"])
	var wa := ba.to_global(link["a_local"])
	var wb := bb.to_global(link["b_local"])
	var diff := wb - wa
	var dist := diff.length()
	if dist < 0.001:
		return
	var dir := diff / dist
	var rest_len := float(link["rest_len"])
	var param_val := float(link["param"])
	var force_mag := 0.0

	if l_type == "rope":
		var winch_speed := 0.0
		if ba.has_meta("part_type") and String(ba.get_meta("part_type", "")) == "pulley":
			winch_speed += float(ba.get_meta("param", 0.0))
		if bb.has_meta("part_type") and String(bb.get_meta("part_type", "")) == "pulley":
			winch_speed += float(bb.get_meta("param", 0.0))
		if absf(winch_speed) > 0.05:
			rest_len = clampf(rest_len - winch_speed * 2.1 * FIXED_DT, 0.45, 9.5)
			link["rest_len"] = rest_len
		if dist > rest_len:
			force_mag = minf(220.0, (dist - rest_len) * 180.0)
	elif l_type == "rubber_band":
		if dist > rest_len:
			force_mag = minf(280.0, (dist - rest_len) * 85.0 * param_val)
	elif l_type == "spring":
		force_mag = clampf((dist - rest_len) * 75.0 * param_val, -160.0, 160.0)

	if absf(force_mag) > 0.01:
		var vel_a: Vector3 = (ba as RigidBody3D).linear_velocity if ba is RigidBody3D else Vector3.ZERO
		var vel_b: Vector3 = (bb as RigidBody3D).linear_velocity if bb is RigidBody3D else Vector3.ZERO
		var rel_v: float = (vel_b - vel_a).dot(dir)
		var damp: float = rel_v * (12.0 if l_type == "rope" else 4.5)
		var total_f: Vector3 = dir * (force_mag + damp)
		if ba is RigidBody3D and not (ba as RigidBody3D).freeze:
			(ba as RigidBody3D).apply_force(total_f, wa - ba.global_position)
		if bb is RigidBody3D and not (bb as RigidBody3D).freeze:
			(bb as RigidBody3D).apply_force(-total_f, wb - bb.global_position)

	# Update link visual cylinder & color dynamically by stretch strain
	var vis: MeshInstance3D = link.get("visual")
	if is_instance_valid(vis):
		vis.position = (wa + wb) * 0.5
		vis.scale = Vector3(1.0, maxf(0.05, dist), 1.0)
		var ang := atan2(diff.y, diff.x) - PI * 0.5
		vis.rotation = Vector3(0.0, 0.0, ang)
		var strain := clampf(absf(force_mag) / 220.0, 0.0, 1.0)
		if strain > 0.15:
			var base_col := Color(0.28, 0.85, 0.44)
			var hot_col := Color(0.98, 0.25, 0.16)
			vis.material_override = MeshFactory.get_mat(base_col.lerp(hot_col, strain), 0.4, 0.2, 1.0, strain * 0.35)


func _evaluate_win_condition() -> Dictionary:
	var cond := String(challenge.get("win_condition", ChallengeModel.WIN_DELIVER_PAYLOAD))
	match cond:
		ChallengeModel.WIN_DELIVER_PAYLOAD, ChallengeModel.WIN_BRIDGE_CROSS, ChallengeModel.WIN_WATER_TRANSFER:
			if target_zones.is_empty():
				return {"won": false, "progress": 0.0}
			var tgt: Dictionary = target_zones[0]
			var rect: Rect2 = tgt["rect"]
			var req := int(tgt["required_count"])
			var inside := 0
			for pb in payload_bodies:
				var rb: RigidBody3D = pb["body"]
				if is_instance_valid(rb) and not bool(pb["broken"]):
					if rect.has_point(Vector2(rb.position.x, rb.position.y)):
						inside += 1
						# Forgiving arcade basket capture damping so catapult arcs stay in basket
						rb.linear_velocity *= (1.0 - 6.5 * FIXED_DT)
			var prog := clampf(float(inside) / float(maxi(1, req)), 0.0, 1.0)
			if inside >= req:
				_hold_timer_s += FIXED_DT
				if _hold_timer_s >= 0.18:
					return {"won": true, "progress": 1.0, "reason": "Delivered into target!"}
			else:
				_hold_timer_s = 0.0
			return {"won": false, "progress": prog}

		ChallengeModel.WIN_HEIGHT_HOLD, ChallengeModel.WIN_LIFT_HEIGHT:
			if target_zones.is_empty():
				return {"won": false, "progress": 0.0}
			var tgt: Dictionary = target_zones[0]
			var min_y := float(tgt["min_y"])
			var need_s := float(tgt["duration_s"])
			var all_above := not payload_bodies.is_empty()
			for pb in payload_bodies:
				var rb: RigidBody3D = pb["body"]
				if not is_instance_valid(rb) or bool(pb["broken"]) or rb.position.y < min_y:
					all_above = false
					break
			if all_above:
				_hold_timer_s += FIXED_DT
			else:
				_hold_timer_s = maxf(0.0, _hold_timer_s - FIXED_DT * 0.5)
			return {"won": _hold_timer_s >= need_s, "progress": clampf(_hold_timer_s / need_s, 0.0, 1.0), "reason": "Elevation held!"}

		ChallengeModel.WIN_SURVIVE_DURATION:
			if target_zones.is_empty():
				return {"won": false, "progress": 0.0}
			var tgt: Dictionary = target_zones[0]
			var rect: Rect2 = tgt["rect"]
			var need_s := float(tgt["duration_s"])
			var safe := not payload_bodies.is_empty()
			for pb in payload_bodies:
				var rb: RigidBody3D = pb["body"]
				if not is_instance_valid(rb) or bool(pb["broken"]) or not rect.has_point(Vector2(rb.position.x, rb.position.y)):
					safe = false
					break
			if safe:
				_survive_timer_s += FIXED_DT
			return {"won": _survive_timer_s >= need_s, "progress": clampf(_survive_timer_s / need_s, 0.0, 1.0), "reason": "Survived the storm!"}

		ChallengeModel.WIN_CHAIN_REACTION:
			for tgt in target_zones:
				var tid := String(tgt["id"])
				if bool(switch_states.get(tid, false)):
					continue
				var rect: Rect2 = tgt["rect"]
				var hit := false
				for pb in payload_bodies:
					var rb: RigidBody3D = pb["body"]
					if is_instance_valid(rb) and rect.has_point(Vector2(rb.position.x, rb.position.y)):
						hit = true
						break
				if not hit:
					for pid in built_data.get("part_bodies", {}).keys():
						var prb: RigidBody3D = built_data["part_bodies"][pid]
						if is_instance_valid(prb) and rect.has_point(Vector2(prb.position.x, prb.position.y)):
							hit = true
							break
				if hit:
					switch_states[tid] = true
					if is_instance_valid(tgt.get("visual")):
						(tgt["visual"] as MeshInstance3D).material_override = MeshFactory.get_mat(Color(0.22, 0.88, 0.42), 0.3, 0.4, 1.0, 0.4)
					feedback_event.emit("medium", "hit_metal", Vector3(rect.get_center().x, rect.get_center().y, 0.0))
			var triggered := 0
			for val in switch_states.values():
				if bool(val):
					triggered += 1
			var total := maxi(1, switch_states.size())
			return {"won": triggered >= total, "progress": float(triggered) / float(total), "reason": "All switches triggered!"}

	return {"won": false, "progress": 0.0}


func _capture_replay_frame() -> void:
	var frame: Dictionary = {"t": current_tick, "p": {}}
	for pid in built_data.get("part_bodies", {}).keys():
		var rb: RigidBody3D = built_data["part_bodies"][pid]
		if is_instance_valid(rb):
			frame["p"][pid] = [snappedf(rb.position.x, 0.01), snappedf(rb.position.y, 0.01), snappedf(rb.rotation.z, 0.01)]
	for pb in payload_bodies:
		var rb: RigidBody3D = pb["body"]
		if is_instance_valid(rb):
			frame["p"][pb["id"]] = [snappedf(rb.position.x, 0.01), snappedf(rb.position.y, 0.01), snappedf(rb.rotation.z, 0.01)]
	_replay_frames.append(frame)


func _finish_sim(completed: bool, reason: String) -> void:
	stop_simulation()
	var intact_cnt := 0
	for pb in payload_bodies:
		if not bool(pb.get("broken", false)):
			intact_cnt += 1
	var intact_ratio := float(intact_cnt) / float(maxi(1, payload_bodies.size()))
	var sim_res := {
		"completed": completed,
		"reason": reason,
		"elapsed_s": snappedf(float(current_tick) * FIXED_DT, 0.01),
		"ticks": current_tick,
		"intact_ratio": intact_ratio,
		"broken_joints": _broken_joints_count,
		"parts_used": blueprint.parts.size() + blueprint.links.size() if blueprint else 0,
	}
	var total_cost := blueprint.compute_total_cost() if blueprint else 0
	var score_res := ScoringEngine.evaluate_run(challenge, sim_res, total_cost)
	score_res["reason"] = reason
	score_res["ticks"] = current_tick
	var score_summary := score_res.duplicate(true)
	score_res["replay"] = {
		"challenge_id": String(challenge.get("id", "")),
		"seed": int(challenge.get("seed", 1)),
		"frames": _replay_frames,
		"score": score_summary,
	}
	if completed:
		feedback_event.emit("medium", "victory", Vector3.ZERO)
	simulation_finished.emit(score_res)
