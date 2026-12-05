class_name ContraptionBuilder3D
extends RefCounted

const LAYER_WORLD := 1 << 0
const LAYER_STRUCTURE := 1 << 1
const LAYER_WHEEL := 1 << 2
const LAYER_PAYLOAD := 1 << 3
const LAYER_WATER := 1 << 4
const LAYER_HAZARD := 1 << 5
const LAYER_TRIGGER := 1 << 6

const SNAP_CONNECT_RADIUS := 0.42
const ANCHOR_SNAP_RADIUS := 0.34


static func build_contraption(root_node: Node3D, bp: BlueprintModel, anchor_bodies: Dictionary) -> Dictionary:
	var part_bodies: Dictionary = {}
	var part_meta: Dictionary = {}
	var motor_bindings: Array[Dictionary] = []
	var fan_bodies: Array[Dictionary] = []
	var balloon_bodies: Array[Dictionary] = []
	var link_entries: Array[Dictionary] = []
	var joints: Array[Joint3D] = []

	var sorted_parts := bp.parts.duplicate(true)
	sorted_parts.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return String(a.get("id", "")) < String(b.get("id", ""))
	)

	# 1. Create RigidBody3D for every part in canonical order
	for p in sorted_parts:
		var pid := String(p.get("id", ""))
		var p_type := String(p.get("type", ""))
		if not ComponentCatalog.has_component(p_type) or ComponentCatalog.is_link_component(p_type):
			continue
		var def := ComponentCatalog.get_def(p_type)
		var pos_arr: Array = p.get("pos", [0.0, 0.0])
		var pos2 := Vector2(float(pos_arr[0]), float(pos_arr[1]))
		var rot_deg := float(p.get("rot_deg", 0.0))
		var param_val := float(p.get("param", def.get("default_param", 1.0)))
		var is_pinned := bool(p.get("pinned", false))

		var rb := RigidBody3D.new()
		rb.name = "Part_" + pid
		rb.position = Vector3(pos2.x, pos2.y, 0.0)
		rb.rotation_degrees = Vector3(0.0, 0.0, rot_deg)
		rb.mass = float(def.get("mass", 1.0))
		rb.linear_damp = 0.08
		rb.angular_damp = 0.12
		rb.axis_lock_linear_z = true
		rb.axis_lock_angular_x = true
		rb.axis_lock_angular_y = true
		rb.contact_monitor = true
		rb.max_contacts_reported = 4
		rb.freeze = is_pinned
		rb.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC

		var pmat := PhysicsMaterial.new()
		pmat.friction = float(def.get("friction", 0.6))
		pmat.bounce = float(def.get("bounce", 0.15))
		rb.physics_material_override = pmat

		var z_lane := int(def.get("z_lane", 0))
		if z_lane == 1:
			rb.collision_layer = LAYER_WHEEL
			rb.collision_mask = LAYER_WORLD | LAYER_PAYLOAD
		else:
			rb.collision_layer = LAYER_STRUCTURE
			rb.collision_mask = LAYER_WORLD | LAYER_STRUCTURE | LAYER_PAYLOAD

		_attach_collision_shape(rb, p_type, def)

		var visual := MeshFactory.build_component_visual(p_type)
		if z_lane == 1:
			visual.position.z = 0.24
		rb.add_child(visual)

		rb.set_meta("part_id", pid)
		rb.set_meta("part_type", p_type)
		rb.set_meta("buoyancy", float(def.get("buoyancy", 0.5)))
		rb.set_meta("durability", float(def.get("durability", 80.0)))
		rb.set_meta("drag_area", float(def.get("drag_area", 0.3)))
		rb.set_meta("param", param_val)
		rb.set_meta("popped", false)
		rb.set_meta("soaked_time", 0.0)

		root_node.add_child(rb)
		part_bodies[pid] = rb
		part_meta[pid] = p

		if p_type == "old_fan":
			fan_bodies.append({"id": pid, "body": rb, "power": param_val, "thrust": float(def.get("thrust", 28.0)), "active": true})
		elif p_type == "balloon":
			balloon_bodies.append({"id": pid, "body": rb, "lift": float(def.get("lift", 19.5)) * param_val, "popped": false})

	# 2. Auto-join parts whose snap points touch or overlap, and wire motors
	var hinged_wheels: Dictionary = {}
	var hinge_base_mounted: Dictionary = {}
	var motor_base_mounted: Dictionary = {}
	var rot_hub_types := ["hinge", "pulley", "small_motor", "bicycle_wheel"]
	var part_ids := sorted_parts.map(func(item: Dictionary) -> String: return String(item.get("id", "")))
	for i in range(part_ids.size()):
		var id_a: String = part_ids[i]
		if not part_bodies.has(id_a):
			continue
		var rb_a: RigidBody3D = part_bodies[id_a]
		var type_a := String(part_meta[id_a].get("type", ""))

		# Check snap against fixed world anchors (e.g. hinge or motor placed over anchor pin).
		# Skip welding non-rotational structure parts directly onto an anchor that already hosts a hub part.
		for anc_id in anchor_bodies.keys():
			var anc_body: StaticBody3D = anchor_bodies[anc_id]
			var anc_pos := Vector2(anc_body.position.x, anc_body.position.y)
			var is_rot := (type_a == "hinge" or type_a == "pulley" or type_a == "small_motor" or type_a == "bicycle_wheel")
			if not is_rot and _anchor_has_rot_hub(part_meta, anc_pos):
				continue
			if _snap_distance_point(part_meta[id_a], anc_pos) <= ANCHOR_SNAP_RADIUS:
				var j := _create_joint(root_node, anc_body, rb_a, Vector3(anc_pos.x, anc_pos.y, 0.0), is_rot, id_a + "_" + anc_id)
				joints.append(j)
				if type_a == "small_motor" or type_a == "hinge":
					motor_bindings.append({"motor_id": id_a, "chassis": anc_body, "wheel": rb_a, "rpm": float(part_meta[id_a].get("param", 0.0)), "dir": 1.0})

		for j_idx in range(i + 1, part_ids.size()):
			var id_b: String = part_ids[j_idx]
			if not part_bodies.has(id_b):
				continue
			var rb_b: RigidBody3D = part_bodies[id_b]
			var type_b := String(part_meta[id_b].get("type", ""))

			var pair_res := _closest_snap_pair(part_meta[id_a], part_meta[id_b])
			if float(pair_res.get("dist", 99.0)) <= SNAP_CONNECT_RADIUS:
				rb_a.add_collision_exception_with(rb_b)
				if not rot_hub_types.has(type_a) and not rot_hub_types.has(type_b):
					if not _shared_hinge_hub(part_meta, id_a, id_b).is_empty():
						# Two arms/links meeting at a hinge or pulley must swing instead of welding shut
						continue
				var mid: Vector2 = pair_res["mid"]
				var motor_pair := (type_a == "small_motor" or type_b == "small_motor")
				var wheel_pair := (type_a == "bicycle_wheel" or type_b == "bicycle_wheel")
				var has_wheel := wheel_pair
				if motor_pair and not wheel_pair:
					var m_pos := Vector2(rb_a.position.x, rb_a.position.y) if type_a == "small_motor" else Vector2(rb_b.position.x, rb_b.position.y)
					has_wheel = _has_nearby_wheel(part_meta, m_pos)
				var motor_anchored := false
				if motor_pair:
					var m_id_chk := id_a if type_a == "small_motor" else id_b
					for anc_id in anchor_bodies.keys():
						var ab: StaticBody3D = anchor_bodies[anc_id]
						if _snap_distance_point(part_meta[m_id_chk], Vector2(ab.position.x, ab.position.y)) <= ANCHOR_SNAP_RADIUS:
							motor_anchored = true
							break
				var is_rot := _is_rotational_pair(type_a, type_b)
				if motor_pair and not wheel_pair:
					var m_id_chk2 := id_a if type_a == "small_motor" else id_b
					if has_wheel or motor_anchored:
						# Weld motor housing to chassis when driving wheels, or weld boom arm onto anchored motor shaft
						is_rot = false
					elif not motor_base_mounted.has(m_id_chk2):
						# First structural part touching non-anchored motor mounts the motor casing rigidly; subsequent arms spin!
						motor_base_mounted[m_id_chk2] = true
						is_rot = false
				if (type_a == "hinge" or type_b == "hinge") and not wheel_pair and not motor_pair:
					var h_id_chk := id_a if type_a == "hinge" else id_b
					if not hinge_base_mounted.has(h_id_chk):
						# First structural part attached to a hinge mounts the hinge baseplate rigidly; subsequent parts pivot!
						hinge_base_mounted[h_id_chk] = true
						is_rot = false

				var joint_pos := Vector3(mid.x, mid.y, 0.0)
				if wheel_pair:
					var wheel_id := id_a if type_a == "bicycle_wheel" else id_b
					var wheel_rb := rb_a if type_a == "bicycle_wheel" else rb_b
					var chassis_rb := rb_b if type_a == "bicycle_wheel" else rb_a
					if hinged_wheels.has(wheel_id):
						# Wheel already has its centered axle hinge; keep collision exception only
						continue
					hinged_wheels[wheel_id] = true
					joint_pos = wheel_rb.position
					var joint := _create_joint(root_node, chassis_rb, wheel_rb, joint_pos, true, id_a + "_" + id_b)
					joints.append(joint)
					var wheel_rpm := float(part_meta[wheel_id].get("param", 0.0)) * 14.0
					var nearby_motor := _find_nearby_motor(part_meta, Vector2(wheel_rb.position.x, wheel_rb.position.y))
					if not nearby_motor.is_empty():
						wheel_rpm = float(nearby_motor.get("param", 120.0))
					if absf(wheel_rpm) > 0.1:
						motor_bindings.append({
							"motor_id": nearby_motor.get("id", wheel_id) if not nearby_motor.is_empty() else wheel_id,
							"chassis": chassis_rb,
							"wheel": wheel_rb,
							"rpm": wheel_rpm,
							"dir": 1.0
						})
				else:
					if is_rot:
						var rot_rb := rb_a if ["hinge", "pulley", "small_motor"].has(type_a) else rb_b
						joint_pos = rot_rb.position
					var joint := _create_joint(root_node, rb_a, rb_b, joint_pos, is_rot, id_a + "_" + id_b)
					joints.append(joint)
					if motor_pair and is_rot:
						var motor_id := id_a if type_a == "small_motor" else id_b
						var motor_rb := rb_a if type_a == "small_motor" else rb_b
						var other_rb := rb_b if type_a == "small_motor" else rb_a
						motor_bindings.append({
							"motor_id": motor_id,
							"chassis": motor_rb,
							"wheel": other_rb,
							"rpm": float(part_meta[motor_id].get("param", 120.0)),
							"dir": 1.0
						})
					elif type_a == "hinge" or type_b == "hinge":
						var h_id := id_a if type_a == "hinge" else id_b
						var h_rb := rb_a if type_a == "hinge" else rb_b
						var other_rb := rb_b if type_a == "hinge" else rb_a
						var h_param := float(part_meta[h_id].get("param", 0.0))
						if absf(h_param) > 0.05:
							motor_bindings.append({
								"motor_id": h_id,
								"chassis": h_rb,
								"wheel": other_rb,
								"rpm": h_param * 90.0,
								"dir": 1.0
							})

	# 3. Build explicit links (rope, rubber_band, spring)
	var sorted_links := bp.links.duplicate(true)
	sorted_links.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return String(a.get("id", "")) < String(b.get("id", ""))
	)
	for l in sorted_links:
		var lid := String(l.get("id", ""))
		var l_type := String(l.get("type", ""))
		var a_id := String(l.get("a", ""))
		var b_id := String(l.get("b", ""))
		var body_a: PhysicsBody3D = part_bodies.get(a_id, anchor_bodies.get(a_id, null))
		var body_b: PhysicsBody3D = part_bodies.get(b_id, anchor_bodies.get(b_id, null))
		if body_a == null or body_b == null:
			continue
		body_a.add_collision_exception_with(body_b)
		var a_loc_arr: Array = l.get("a_local", [0.0, 0.0])
		var b_loc_arr: Array = l.get("b_local", [0.0, 0.0])
		var a_loc := Vector3(float(a_loc_arr[0]), float(a_loc_arr[1]), 0.0)
		var b_loc := Vector3(float(b_loc_arr[0]), float(b_loc_arr[1]), 0.0)
		var wa := body_a.to_global(a_loc)
		var wb := body_b.to_global(b_loc)
		var initial_len := maxf(0.15, wa.distance_to(wb))
		var param_val := float(l.get("param", 1.0))
		var rest_len := initial_len
		if l_type == "rope":
			rest_len = initial_len * clampf(param_val, 0.75, 1.35)
		elif l_type == "rubber_band":
			rest_len = initial_len * 0.52

		var visual_link := _create_link_visual(l_type)
		root_node.add_child(visual_link)
		link_entries.append({
			"id": lid,
			"type": l_type,
			"body_a": body_a,
			"body_b": body_b,
			"a_local": a_loc,
			"b_local": b_loc,
			"rest_len": rest_len,
			"param": param_val,
			"durability": float(ComponentCatalog.get_def(l_type).get("durability", 90.0)),
			"broken": false,
			"visual": visual_link,
		})

	return {
		"part_bodies": part_bodies,
		"motor_bindings": motor_bindings,
		"fan_bodies": fan_bodies,
		"balloon_bodies": balloon_bodies,
		"link_entries": link_entries,
		"joints": joints,
	}


static func _attach_collision_shape(rb: RigidBody3D, p_type: String, def: Dictionary) -> void:
	if p_type == "bucket":
		# Compound U-shape collider so payloads sit inside bucket cleanly
		var bot := CollisionShape3D.new()
		var b_box := BoxShape3D.new()
		b_box.size = Vector3(0.84, 0.14, 0.64)
		bot.shape = b_box
		bot.position = Vector3(0, -0.31, 0)
		rb.add_child(bot)
		for side in [-1.0, 1.0]:
			var wall := CollisionShape3D.new()
			var w_box := BoxShape3D.new()
			w_box.size = Vector3(0.12, 0.68, 0.64)
			wall.shape = w_box
			wall.position = Vector3(side * 0.39, 0.0, 0.0)
			wall.rotation_degrees = Vector3(0, 0, -side * 7.0)
			rb.add_child(wall)
		return

	var sz: Array = def.get("size", [1.0, 0.2, 0.2])
	var sx := float(sz[0])
	var sy := float(sz[1])
	var sz_d := float(sz[2])
	var cs := CollisionShape3D.new()
	if bool(def.get("is_cylinder", false)):
		if p_type == "plastic_bottle":
			var cap := CapsuleShape3D.new()
			cap.radius = sy * 0.48
			cap.height = sx
			cs.shape = cap
			cs.rotation_degrees = Vector3(0, 0, 90)
		elif p_type == "balloon":
			var sph := SphereShape3D.new()
			sph.radius = sx * 0.46
			cs.shape = sph
		else:
			var cyl := CylinderShape3D.new()
			cyl.radius = sx * 0.5
			cyl.height = maxf(0.18, sz_d)
			cs.shape = cyl
			cs.rotation_degrees = Vector3(90, 0, 0)
	else:
		var box := BoxShape3D.new()
		box.size = Vector3(sx, sy, maxf(0.24, sz_d))
		cs.shape = box
	rb.add_child(cs)


static func _get_world_snaps(part_entry: Dictionary) -> Array[Vector2]:
	var p_type := String(part_entry.get("type", ""))
	var def := ComponentCatalog.get_def(p_type)
	var pos_arr: Array = part_entry.get("pos", [0.0, 0.0])
	var origin := Vector2(float(pos_arr[0]), float(pos_arr[1]))
	var rad := deg_to_rad(float(part_entry.get("rot_deg", 0.0)))
	var pts: Array[Vector2] = [origin]
	for sp in def.get("snap_points", []):
		if sp is Array and sp.size() >= 2:
			pts.append(origin + Vector2(float(sp[0]), float(sp[1])).rotated(rad))
	return pts


static func _snap_distance_point(part_entry: Dictionary, point: Vector2) -> float:
	var best := 999.0
	for p in _get_world_snaps(part_entry):
		best = minf(best, p.distance_to(point))
	return best


static func _closest_snap_pair(part_a: Dictionary, part_b: Dictionary) -> Dictionary:
	var snaps_a := _get_world_snaps(part_a)
	var snaps_b := _get_world_snaps(part_b)
	var best_dist := 999.0
	var best_mid := Vector2.ZERO
	for pa in snaps_a:
		for pb in snaps_b:
			var d := pa.distance_to(pb)
			if d < best_dist:
				best_dist = d
				best_mid = (pa + pb) * 0.5
	return {"dist": best_dist, "mid": best_mid}


static func _is_rotational_pair(type_a: String, type_b: String) -> bool:
	var rot_types := ["bicycle_wheel", "small_motor", "hinge", "pulley"]
	return rot_types.has(type_a) or rot_types.has(type_b)


static func _find_nearby_motor(part_meta: Dictionary, wheel_pos: Vector2) -> Dictionary:
	for pid in part_meta.keys():
		var m: Dictionary = part_meta[pid]
		if String(m.get("type", "")) == "small_motor":
			var mp := Vector2(float(m["pos"][0]), float(m["pos"][1]))
			if mp.distance_to(wheel_pos) <= 2.4:
				return m
	return {}


static func _has_nearby_wheel(part_meta: Dictionary, pos: Vector2) -> bool:
	for pid in part_meta.keys():
		var m: Dictionary = part_meta[pid]
		if String(m.get("type", "")) == "bicycle_wheel":
			var wp := Vector2(float(m["pos"][0]), float(m["pos"][1]))
			if wp.distance_to(pos) <= 2.4:
				return true
	return false


static func _anchor_has_rot_hub(part_meta: Dictionary, anc_pos: Vector2) -> bool:
	var rot_types := ["hinge", "pulley", "small_motor", "bicycle_wheel"]
	for pid in part_meta.keys():
		var m: Dictionary = part_meta[pid]
		if rot_types.has(String(m.get("type", ""))):
			if _snap_distance_point(m, anc_pos) <= ANCHOR_SNAP_RADIUS:
				return true
	return false


static func _shared_hinge_hub(part_meta: Dictionary, id_a: String, id_b: String) -> String:
	for pid in part_meta.keys():
		var m: Dictionary = part_meta[pid]
		var t := String(m.get("type", ""))
		if t == "hinge" or t == "pulley" or t == "small_motor":
			var da := float(_closest_snap_pair(m, part_meta[id_a]).get("dist", 99.0))
			var db := float(_closest_snap_pair(m, part_meta[id_b]).get("dist", 99.0))
			if da <= SNAP_CONNECT_RADIUS and db <= SNAP_CONNECT_RADIUS:
				return pid
	return ""


## Pure static prediction of joints & COM for ConstructionWorkspace preview (no PhysicsServer nodes).
static func predict_build_connections(bp: BlueprintModel, chal: Dictionary) -> Dictionary:
	var anchors_list: Array = chal.get("anchors", [])
	var anchors_map: Dictionary = {}
	for anc in anchors_list:
		if anc is Dictionary:
			anchors_map[String(anc.get("id", ""))] = anc

	var part_meta: Dictionary = {}
	var sorted_parts := bp.parts.duplicate(true)
	sorted_parts.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return String(a.get("id", "")) < String(b.get("id", ""))
	)
	var com_weighted := Vector2.ZERO
	var total_mass := 0.0
	for p in sorted_parts:
		var pid := String(p.get("id", ""))
		var pt := String(p.get("type", ""))
		if not ComponentCatalog.has_component(pt) or ComponentCatalog.is_link_component(pt):
			continue
		part_meta[pid] = p
		var m := float(ComponentCatalog.get_def(pt).get("mass", 1.0))
		com_weighted += Vector2(float(p["pos"][0]), float(p["pos"][1])) * m
		total_mass += m

	var connections: Array[Dictionary] = []
	var rot_hub_types := ["hinge", "pulley", "small_motor", "bicycle_wheel"]
	var hinged_wheels: Dictionary = {}
	var hinge_mounted: Dictionary = {}
	var motor_mounted: Dictionary = {}
	var ids := sorted_parts.map(func(item: Dictionary) -> String: return String(item.get("id", "")))

	for i in range(ids.size()):
		var id_a: String = ids[i]
		if not part_meta.has(id_a):
			continue
		var type_a := String(part_meta[id_a].get("type", ""))
		for aid in anchors_map.keys():
			var ap_arr: Array = anchors_map[aid].get("pos", [0.0, 0.0])
			var ap := Vector2(float(ap_arr[0]), float(ap_arr[1]))
			var is_rot := rot_hub_types.has(type_a)
			if not is_rot and _anchor_has_rot_hub(part_meta, ap):
				continue
			if _snap_distance_point(part_meta[id_a], ap) <= ANCHOR_SNAP_RADIUS:
				connections.append({"pos": ap, "kind": "hinge" if is_rot else "weld", "a": id_a, "b": aid})
		for j in range(i + 1, ids.size()):
			var id_b: String = ids[j]
			if not part_meta.has(id_b):
				continue
			var type_b := String(part_meta[id_b].get("type", ""))
			var pair := _closest_snap_pair(part_meta[id_a], part_meta[id_b])
			if float(pair.get("dist", 99.0)) > SNAP_CONNECT_RADIUS:
				continue
			if not rot_hub_types.has(type_a) and not rot_hub_types.has(type_b):
				if not _shared_hinge_hub(part_meta, id_a, id_b).is_empty():
					continue
			var mid: Vector2 = pair["mid"]
			var wheel_pair := (type_a == "bicycle_wheel" or type_b == "bicycle_wheel")
			var motor_pair := (type_a == "small_motor" or type_b == "small_motor")
			if wheel_pair:
				var wid := id_a if type_a == "bicycle_wheel" else id_b
				if hinged_wheels.has(wid):
					continue
				hinged_wheels[wid] = true
				var wp: Array = part_meta[wid]["pos"]
				connections.append({"pos": Vector2(float(wp[0]), float(wp[1])), "kind": "hinge", "a": id_a, "b": id_b})
			else:
				var is_rot := _is_rotational_pair(type_a, type_b)
				if motor_pair:
					var mid_chk := id_a if type_a == "small_motor" else id_b
					var mp_arr: Array = part_meta[mid_chk]["pos"]
					var has_wh := _has_nearby_wheel(part_meta, Vector2(float(mp_arr[0]), float(mp_arr[1])))
					var anchored := false
					for aid in anchors_map.keys():
						var ap_arr2: Array = anchors_map[aid].get("pos", [0.0, 0.0])
						if _snap_distance_point(part_meta[mid_chk], Vector2(float(ap_arr2[0]), float(ap_arr2[1]))) <= ANCHOR_SNAP_RADIUS:
							anchored = true
							break
					if has_wh or anchored:
						is_rot = false
					elif not motor_mounted.has(mid_chk):
						motor_mounted[mid_chk] = true
						is_rot = false
				elif type_a == "hinge" or type_b == "hinge":
					var h_chk := id_a if type_a == "hinge" else id_b
					if not hinge_mounted.has(h_chk):
						hinge_mounted[h_chk] = true
						is_rot = false
				connections.append({"pos": mid, "kind": "hinge" if is_rot else "weld", "a": id_a, "b": id_b})

	return {
		"connections": connections,
		"com": com_weighted / maxf(0.01, total_mass),
		"total_mass": total_mass,
		"has_com": total_mass > 0.01,
	}


static func _create_joint(parent: Node3D, body_a: PhysicsBody3D, body_b: PhysicsBody3D, world_pos: Vector3, rotational: bool, jname: String) -> Joint3D:
	if rotational:
		var hj := HingeJoint3D.new()
		hj.name = "Hinge_" + jname
		hj.position = world_pos
		hj.node_a = body_a.get_path()
		hj.node_b = body_b.get_path()
		hj.exclude_nodes_from_collision = true
		parent.add_child(hj)
		return hj
	var gj := Generic6DOFJoint3D.new()
	gj.name = "Weld_" + jname
	gj.position = world_pos
	gj.node_a = body_a.get_path()
	gj.node_b = body_b.get_path()
	gj.exclude_nodes_from_collision = true
	for axis in [Generic6DOFJoint3D.FLAG_ENABLE_LINEAR_LIMIT, Generic6DOFJoint3D.FLAG_ENABLE_ANGULAR_LIMIT]:
		gj.set_flag_x(axis, true)
		gj.set_flag_y(axis, true)
		gj.set_flag_z(axis, true)
	gj.set_param_x(Generic6DOFJoint3D.PARAM_LINEAR_LOWER_LIMIT, 0.0)
	gj.set_param_x(Generic6DOFJoint3D.PARAM_LINEAR_UPPER_LIMIT, 0.0)
	gj.set_param_y(Generic6DOFJoint3D.PARAM_LINEAR_LOWER_LIMIT, 0.0)
	gj.set_param_y(Generic6DOFJoint3D.PARAM_LINEAR_UPPER_LIMIT, 0.0)
	gj.set_param_z(Generic6DOFJoint3D.PARAM_LINEAR_LOWER_LIMIT, 0.0)
	gj.set_param_z(Generic6DOFJoint3D.PARAM_LINEAR_UPPER_LIMIT, 0.0)
	gj.set_param_x(Generic6DOFJoint3D.PARAM_ANGULAR_LOWER_LIMIT, 0.0)
	gj.set_param_x(Generic6DOFJoint3D.PARAM_ANGULAR_UPPER_LIMIT, 0.0)
	gj.set_param_y(Generic6DOFJoint3D.PARAM_ANGULAR_LOWER_LIMIT, 0.0)
	gj.set_param_y(Generic6DOFJoint3D.PARAM_ANGULAR_UPPER_LIMIT, 0.0)
	gj.set_param_z(Generic6DOFJoint3D.PARAM_ANGULAR_LOWER_LIMIT, 0.0)
	gj.set_param_z(Generic6DOFJoint3D.PARAM_ANGULAR_UPPER_LIMIT, 0.0)
	parent.add_child(gj)
	return gj


static func _create_link_visual(l_type: String) -> MeshInstance3D:
	var def := ComponentCatalog.get_def(l_type)
	var col_arr: Array = def.get("primary_color", [0.8, 0.6, 0.3])
	var col := Color(float(col_arr[0]), float(col_arr[1]), float(col_arr[2]))
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.055 if l_type == "spring" else 0.038
	cyl.bottom_radius = cyl.top_radius
	cyl.height = 1.0
	cyl.radial_segments = 8
	var mi := MeshInstance3D.new()
	mi.mesh = cyl
	mi.material_override = MeshFactory.get_mat(col, 0.5, 0.3 if l_type == "spring" else 0.0)
	return mi
