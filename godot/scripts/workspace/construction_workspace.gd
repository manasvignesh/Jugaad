class_name ConstructionWorkspace
extends Node3D

signal blueprint_changed
signal selection_changed(selected_id: String, part_data: Dictionary)
signal mode_changed(mode_name: String)

enum ToolMode { SELECT_MOVE, PLACE_PART, LINK_A, LINK_B, SIMULATE, REPLAY, DEMO }

var diorama: WorldDiorama
var sim: SimulationController
var preview_root: Node3D
var build_zone_meshes: Node3D
var snap_markers_root: Node3D
var overlay_root: Node3D
var ghost_root: Node3D
var burst_root: Node3D
var selection_ring: MeshInstance3D

var challenge: Dictionary = {}
var blueprint: BlueprintModel
var undo_stack: Array[Dictionary] = []
var redo_stack: Array[Dictionary] = []

var tool_mode: ToolMode = ToolMode.SELECT_MOVE
var active_palette_type: String = "wooden_plank"
var selected_part_id: String = ""
var pending_link_type: String = "rope"
var pending_link_a_id: String = ""
var pending_link_a_local: Vector2 = Vector2.ZERO
var pending_place_rot_deg: float = 0.0
var last_build_summary: Dictionary = {"connections": [], "com": Vector2.ZERO, "total_mass": 0.0, "has_com": false}

var grid_snap_enabled: bool = true
var grid_step: float = 0.25
var show_engineering_specs: bool = false
var _dragging_part: bool = false
var _panning_cam: bool = false
var _last_pointer_pos: Vector2 = Vector2.ZERO
var _touches: Dictionary = {}
var _last_pinch_dist: float = 0.0
var _last_snap_happened: bool = false
var _last_snap_fx_pos: Vector2 = Vector2(-999.0, -999.0)
var _cam_center: Vector2 = Vector2(0.0, 2.2)
var _cam_zoom_z: float = 16.5

var _preview_nodes: Dictionary = {}
var _preview_links: Array[MeshInstance3D] = []
var _replay_data: Dictionary = {}
var _replay_index: int = 0
var _replay_accum: float = 0.0
var _replay_nodes: Dictionary = {}


func _ready() -> void:
	diorama = WorldDiorama.new()
	diorama.name = "WorldDiorama"
	add_child(diorama)

	sim = SimulationController.new()
	sim.name = "SimulationController"
	add_child(sim)
	sim.feedback_event.connect(_on_feedback_event)

	build_zone_meshes = Node3D.new()
	build_zone_meshes.name = "BuildZones"
	add_child(build_zone_meshes)

	preview_root = Node3D.new()
	preview_root.name = "PreviewParts"
	add_child(preview_root)

	snap_markers_root = Node3D.new()
	snap_markers_root.name = "SnapMarkers"
	add_child(snap_markers_root)

	overlay_root = Node3D.new()
	overlay_root.name = "BuildOverlays"
	add_child(overlay_root)

	ghost_root = Node3D.new()
	ghost_root.name = "GhostPreview"
	add_child(ghost_root)

	burst_root = Node3D.new()
	burst_root.name = "BurstEffects"
	add_child(burst_root)

	_make_selection_ring()


func _make_selection_ring() -> void:
	var torus := TorusMesh.new()
	torus.inner_radius = 0.56
	torus.outer_radius = 0.66
	torus.rings = 24
	torus.ring_segments = 8
	selection_ring = MeshInstance3D.new()
	selection_ring.mesh = torus
	selection_ring.rotation_degrees = Vector3(90, 0, 0)
	selection_ring.material_override = MeshFactory.get_mat(Color(1.0, 0.85, 0.22), 0.2, 0.1, 0.9, 0.65)
	selection_ring.visible = false
	add_child(selection_ring)


func setup_challenge(p_challenge: Dictionary, p_blueprint: BlueprintModel) -> void:
	challenge = p_challenge.duplicate(true)
	blueprint = p_blueprint
	undo_stack.clear()
	redo_stack.clear()
	selected_part_id = ""
	tool_mode = ToolMode.SELECT_MOVE

	var wind_arr: Array = challenge.get("wind_force", [0.0, 0.0])
	diorama.apply_theme(
		String(challenge.get("theme", "rooftop")),
		Vector2(float(wind_arr[0]), float(wind_arr[1])),
		bool(challenge.get("rain_enabled", false))
	)
	_cam_center = Vector2(0.0, 2.2)
	_cam_zoom_z = 17.0
	diorama.set_camera_view(_cam_center, _cam_zoom_z)

	sim.load_environment_only(challenge)
	_rebuild_build_zones()
	_rebuild_preview()
	mode_changed.emit("build")


func _rebuild_build_zones() -> void:
	for c in build_zone_meshes.get_children():
		c.queue_free()
	for bz in challenge.get("build_zones", []):
		if not (bz is Dictionary):
			continue
		var bx := BoxMesh.new()
		bx.size = Vector3(float(bz.get("w", 10.0)), float(bz.get("h", 6.0)), 0.08)
		var mi := MeshInstance3D.new()
		mi.mesh = bx
		mi.position = Vector3(float(bz.get("x", 0.0)), float(bz.get("y", 2.5)), -0.75)
		mi.material_override = MeshFactory.get_mat(Color(0.24, 0.56, 0.92), 0.8, 0.0, 0.12, 0.15)
		build_zone_meshes.add_child(mi)


func _rebuild_preview() -> void:
	for c in preview_root.get_children():
		c.queue_free()
	for c in snap_markers_root.get_children():
		c.queue_free()
	_preview_nodes.clear()
	_preview_links.clear()
	if blueprint == null:
		return

	for p in blueprint.parts:
		var pid := String(p.get("id", ""))
		var p_type := String(p.get("type", ""))
		var vis := MeshFactory.build_component_visual(p_type)
		var pos_arr: Array = p.get("pos", [0.0, 0.0])
		vis.position = Vector3(float(pos_arr[0]), float(pos_arr[1]), 0.0)
		vis.rotation_degrees = Vector3(0.0, 0.0, float(p.get("rot_deg", 0.0)))
		vis.set_meta("part_id", pid)
		preview_root.add_child(vis)
		_preview_nodes[pid] = vis

	# Render preview links
	var part_map: Dictionary = {}
	for p in blueprint.parts:
		part_map[String(p.get("id", ""))] = p
	var anc_map: Dictionary = {}
	for a in challenge.get("anchors", []):
		anc_map[String(a.get("id", ""))] = a

	for l in blueprint.links:
		var l_type := String(l.get("type", "rope"))
		var wa := BlueprintModel._endpoint_world_pos(String(l.get("a", "")), l.get("a_local", [0.0, 0.0]), part_map, anc_map)
		var wb := BlueprintModel._endpoint_world_pos(String(l.get("b", "")), l.get("b_local", [0.0, 0.0]), part_map, anc_map)
		var diff := wb - wa
		var dist := maxf(0.08, diff.length())
		var col_arr: Array = ComponentCatalog.get_def(l_type).get("primary_color", [0.8, 0.6, 0.3])
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.045
		cyl.bottom_radius = 0.045
		cyl.height = dist
		var mi := MeshInstance3D.new()
		mi.mesh = cyl
		mi.position = Vector3((wa.x + wb.x) * 0.5, (wa.y + wb.y) * 0.5, 0.05)
		mi.rotation = Vector3(0.0, 0.0, atan2(diff.y, diff.x) - PI * 0.5)
		mi.material_override = MeshFactory.get_mat(Color(float(col_arr[0]), float(col_arr[1]), float(col_arr[2])), 0.5, 0.2)
		preview_root.add_child(mi)
		_preview_links.append(mi)

	_refresh_snap_previews()
	_refresh_build_overlays()
	_refresh_selection_visual()


func _refresh_snap_previews() -> void:
	for c in snap_markers_root.get_children():
		c.queue_free()
	if tool_mode == ToolMode.SIMULATE or tool_mode == ToolMode.REPLAY or tool_mode == ToolMode.DEMO:
		return
	var sph := SphereMesh.new()
	sph.radius = 0.08
	sph.height = 0.16
	var anc_mat := MeshFactory.get_mat(Color(1.0, 0.82, 0.18), 0.2, 0.1, 0.90, 0.55)
	var sock_mat := MeshFactory.get_mat(Color(0.28, 0.94, 0.54), 0.2, 0.0, 0.60, 0.35)
	var active_mat := MeshFactory.get_mat(Color(0.20, 0.98, 0.96), 0.2, 0.0, 0.92, 0.65)
	for anc in challenge.get("anchors", []):
		var ap: Array = anc.get("pos", [0.0, 0.0])
		var m := MeshInstance3D.new()
		m.mesh = sph
		m.scale = Vector3.ONE * 1.4
		m.position = Vector3(float(ap[0]), float(ap[1]), 0.20)
		m.material_override = anc_mat
		snap_markers_root.add_child(m)
	if blueprint != null:
		for p in blueprint.parts:
			var is_sel := String(p.get("id", "")) == selected_part_id
			var mat := active_mat if is_sel else sock_mat
			for pt in ContraptionBuilder3D._get_world_snaps(p):
				var m := MeshInstance3D.new()
				m.mesh = sph
				if is_sel:
					m.scale = Vector3.ONE * 1.15
				m.position = Vector3(pt.x, pt.y, 0.22)
				m.material_override = mat
				snap_markers_root.add_child(m)


func _refresh_build_overlays() -> void:
	for c in overlay_root.get_children():
		c.queue_free()
	if blueprint == null or tool_mode == ToolMode.SIMULATE or tool_mode == ToolMode.REPLAY or tool_mode == ToolMode.DEMO:
		return
	last_build_summary = ContraptionBuilder3D.predict_build_connections(blueprint, challenge)
	var weld_mesh := BoxMesh.new()
	weld_mesh.size = Vector3(0.18, 0.18, 0.18)
	var weld_mat := MeshFactory.get_mat(Color(0.98, 0.62, 0.16), 0.2, 0.1, 0.92, 0.5)
	var hinge_mesh := TorusMesh.new()
	hinge_mesh.inner_radius = 0.12
	hinge_mesh.outer_radius = 0.20
	hinge_mesh.rings = 14
	hinge_mesh.ring_segments = 6
	var hinge_mat := MeshFactory.get_mat(Color(0.18, 0.92, 0.98), 0.2, 0.1, 0.95, 0.6)

	for conn in last_build_summary.get("connections", []):
		var cp: Vector2 = conn["pos"]
		var mi := MeshInstance3D.new()
		if String(conn.get("kind", "weld")) == "hinge":
			mi.mesh = hinge_mesh
			mi.rotation_degrees = Vector3(90, 0, 0)
			mi.material_override = hinge_mat
		else:
			mi.mesh = weld_mesh
			mi.rotation_degrees = Vector3(0, 0, 45)
			mi.material_override = weld_mat
		mi.position = Vector3(cp.x, cp.y, 0.34)
		overlay_root.add_child(mi)

	# Center-of-Mass marker (subtle amber balance dot in casual mode; crisp COM crosshair in Specs mode)
	if bool(last_build_summary.get("has_com", false)):
		var com: Vector2 = last_build_summary["com"]
		var com_sph := SphereMesh.new()
		com_sph.radius = 0.17 if show_engineering_specs else 0.09
		com_sph.height = 0.34 if show_engineering_specs else 0.18
		var com_node := MeshInstance3D.new()
		com_node.mesh = com_sph
		com_node.position = Vector3(com.x, com.y, 0.42)
		var com_alpha := 0.98 if show_engineering_specs else 0.48
		com_node.material_override = MeshFactory.get_mat(Color(1.0, 0.38, 0.12), 0.2, 0.1, com_alpha, 0.55 if show_engineering_specs else 0.25)
		overlay_root.add_child(com_node)

	# Force direction vectors & predicted ballistic arc
	var arrow_mat := MeshFactory.get_mat(Color(0.24, 0.88, 0.98), 0.2, 0.0, 0.85, 0.6)
	var lift_mat := MeshFactory.get_mat(Color(0.98, 0.34, 0.64), 0.2, 0.0, 0.85, 0.6)
	var traj_mat := MeshFactory.get_mat(Color(0.98, 0.86, 0.22), 0.2, 0.0, 0.80, 0.5)
	var arrow_cone := CylinderMesh.new()
	arrow_cone.top_radius = 0.0
	arrow_cone.bottom_radius = 0.12
	arrow_cone.height = 0.36
	var traj_bead := SphereMesh.new()
	traj_bead.radius = 0.07
	traj_bead.height = 0.14

	var fan_net_dir := Vector2.ZERO
	var has_launcher := false
	for p in blueprint.parts:
		var pt := String(p.get("type", ""))
		var pos2 := Vector2(float(p["pos"][0]), float(p["pos"][1]))
		var rdeg := float(p.get("rot_deg", 0.0))
		if pt == "old_fan":
			var dir := Vector2.RIGHT.rotated(deg_to_rad(rdeg))
			fan_net_dir += dir * float(p.get("param", 1.0))
			var cone := MeshInstance3D.new()
			cone.mesh = arrow_cone
			var tip := pos2 + dir * 0.72
			cone.position = Vector3(tip.x, tip.y, 0.28)
			cone.rotation = Vector3(0, 0, atan2(dir.y, dir.x) - PI * 0.5)
			cone.material_override = arrow_mat
			overlay_root.add_child(cone)
		elif pt == "balloon":
			var up_c := MeshInstance3D.new()
			up_c.mesh = arrow_cone
			up_c.position = Vector3(pos2.x, pos2.y + 0.75, 0.28)
			up_c.material_override = lift_mat
			overlay_root.add_child(up_c)
		elif pt == "hinge" or pt == "small_motor":
			if absf(float(p.get("param", 0.0))) > 0.05:
				has_launcher = true
		elif pt == "wooden_plank" and absf(rdeg) >= 12.0:
			has_launcher = true

	if not blueprint.links.is_empty():
		for lk in blueprint.links:
			if String(lk.get("type", "")) == "rubber_band":
				has_launcher = true
				break

	# Ballistic trajectory / thrust arc preview from primary payload when aiming or boosting
	var pls: Array = challenge.get("payloads", [])
	if not pls.is_empty() and (fan_net_dir.length() > 0.1 or has_launcher):
		var pl0: Dictionary = pls[0]
		var p_arr: Array = pl0.get("pos", [0.0, 1.5])
		var start_p := Vector2(float(p_arr[0]), float(p_arr[1]))
		var v_est := Vector2(5.2, 4.8) if has_launcher else (fan_net_dir.normalized() * 6.5 + Vector2(0.0, 0.6))
		if String(challenge.get("category", "")) == "mechanical":
			v_est = Vector2(7.8, 7.6)
		for step_i in range(1, 9):
			var t := float(step_i) * 0.16
			var pt_est := start_p + v_est * t + Vector2(0.0, -4.9 * t * t)
			if pt_est.y < -2.5:
				break
			var bead := MeshInstance3D.new()
			bead.mesh = traj_bead
			bead.position = Vector3(pt_est.x, pt_est.y, 0.24)
			bead.material_override = traj_mat
			overlay_root.add_child(bead)


func _refresh_selection_visual() -> void:
	if selected_part_id.is_empty() or not _preview_nodes.has(selected_part_id) or tool_mode == ToolMode.SIMULATE:
		selection_ring.visible = false
		selection_changed.emit("", {})
		return
	var node: Node3D = _preview_nodes[selected_part_id]
	selection_ring.position = Vector3(node.position.x, node.position.y, 0.28)
	selection_ring.visible = true
	selection_changed.emit(selected_part_id, blueprint.find_part(selected_part_id))


func push_undo_snapshot() -> void:
	if blueprint == null:
		return
	undo_stack.append(blueprint.to_dict())
	if undo_stack.size() > 40:
		undo_stack.pop_front()
	redo_stack.clear()


func undo() -> void:
	if undo_stack.is_empty() or tool_mode == ToolMode.SIMULATE:
		return
	redo_stack.append(blueprint.to_dict())
	var prev: Dictionary = undo_stack.pop_back()
	blueprint = BlueprintModel.from_dict(prev)
	var gs := Services.game_state()
	if is_instance_valid(gs):
		gs.active_blueprint = blueprint
	selected_part_id = ""
	_rebuild_preview()
	blueprint_changed.emit()
	var am := Services.audio()
	if is_instance_valid(am):
		am.play_sfx("undo")


func redo() -> void:
	if redo_stack.is_empty() or tool_mode == ToolMode.SIMULATE:
		return
	undo_stack.append(blueprint.to_dict())
	var nxt: Dictionary = redo_stack.pop_back()
	blueprint = BlueprintModel.from_dict(nxt)
	var gs := Services.game_state()
	if is_instance_valid(gs):
		gs.active_blueprint = blueprint
	selected_part_id = ""
	_rebuild_preview()
	blueprint_changed.emit()
	var am := Services.audio()
	if is_instance_valid(am):
		am.play_sfx("snap_click")


func select_palette_tool(comp_id: String) -> void:
	if ComponentCatalog.is_link_component(comp_id):
		pending_link_type = comp_id
		pending_link_a_id = ""
		_clear_ghost()
		tool_mode = ToolMode.LINK_A
		mode_changed.emit("link_a")
	else:
		active_palette_type = comp_id
		tool_mode = ToolMode.PLACE_PART
		_update_ghost_preview(screen_to_world_xy(get_viewport().get_mouse_position()))
		mode_changed.emit("place")


func set_select_mode() -> void:
	_clear_ghost()
	tool_mode = ToolMode.SELECT_MOVE
	mode_changed.emit("build")


func toggle_grid_snap() -> bool:
	grid_snap_enabled = not grid_snap_enabled
	return grid_snap_enabled


func delete_links_on_part(part_id: String) -> void:
	if blueprint == null or part_id.is_empty():
		return
	var kept: Array[Dictionary] = []
	for l in blueprint.links:
		if String(l.get("a", "")) != part_id and String(l.get("b", "")) != part_id:
			kept.append(l)
	if kept.size() == blueprint.links.size():
		return
	push_undo_snapshot()
	blueprint.links = kept
	_rebuild_preview()
	blueprint_changed.emit()
	var am := Services.audio()
	if is_instance_valid(am):
		am.play_sfx("undo")


func rotate_selected(delta_deg: float) -> void:
	if tool_mode == ToolMode.PLACE_PART:
		pending_place_rot_deg = fmod(pending_place_rot_deg + delta_deg + 360.0, 360.0)
		_update_ghost_preview(screen_to_world_xy(get_viewport().get_mouse_position()))
		return
	if selected_part_id.is_empty() or blueprint == null:
		return
	var p := blueprint.find_part(selected_part_id)
	if p.is_empty():
		return
	push_undo_snapshot()
	p["rot_deg"] = fmod(float(p.get("rot_deg", 0.0)) + delta_deg + 360.0, 360.0)
	_rebuild_preview()
	blueprint_changed.emit()
	var am := Services.audio()
	if is_instance_valid(am):
		am.play_sfx("ui_tap")


func set_selected_param(val: float) -> void:
	if selected_part_id.is_empty() or blueprint == null:
		return
	var p := blueprint.find_part(selected_part_id)
	if p.is_empty():
		return
	p["param"] = ComponentCatalog.clamp_param(String(p.get("type", "")), val)
	blueprint_changed.emit()
	selection_changed.emit(selected_part_id, p)


func duplicate_selected() -> void:
	if selected_part_id.is_empty() or blueprint == null:
		return
	var p := blueprint.find_part(selected_part_id)
	if p.is_empty():
		return
	var p_type := String(p.get("type", ""))
	if not _can_add_material(p_type):
		var gs := Services.game_state()
		if is_instance_valid(gs):
			gs.show_toast("Material limit or budget reached for %s" % p_type, true)
		return
	push_undo_snapshot()
	var pos := Vector2(float(p["pos"][0]) + 0.65, float(p["pos"][1]) + 0.55)
	var added := blueprint.add_part(p_type, pos, float(p.get("rot_deg", 0.0)), float(p.get("param", 1.0)))
	selected_part_id = String(added["id"])
	_rebuild_preview()
	blueprint_changed.emit()
	var am := Services.audio()
	if is_instance_valid(am):
		am.play_sfx("snap_click")


func delete_selected() -> void:
	if selected_part_id.is_empty() or blueprint == null:
		return
	push_undo_snapshot()
	blueprint.remove_part(selected_part_id)
	selected_part_id = ""
	_rebuild_preview()
	blueprint_changed.emit()
	var am := Services.audio()
	if is_instance_valid(am):
		am.play_sfx("undo")


func clear_all_parts() -> void:
	if blueprint == null:
		return
	push_undo_snapshot()
	blueprint.parts.clear()
	blueprint.links.clear()
	selected_part_id = ""
	_rebuild_preview()
	blueprint_changed.emit()


func start_play_simulation() -> void:
	if blueprint == null:
		return
	var gs := Services.game_state()
	var enforce_inv: bool = String(gs.get("active_mode")) != "sandbox" if is_instance_valid(gs) else true
	var check := blueprint.validate_against_challenge(challenge, enforce_inv)
	if not bool(check.get("ok", false)):
		var errs: Array = check.get("errors", [])
		if is_instance_valid(gs):
			gs.show_toast(String(errs[0]) if not errs.is_empty() else "Invalid blueprint!", true)
		return
	tool_mode = ToolMode.SIMULATE
	_clear_ghost()
	preview_root.visible = false
	build_zone_meshes.visible = false
	snap_markers_root.visible = false
	overlay_root.visible = false
	selection_ring.visible = false
	blueprint.controls.clear()
	sim.start_simulation(challenge, blueprint, true)
	mode_changed.emit("simulate")
	var am := Services.audio()
	if is_instance_valid(am):
		am.play_music("music_simulation", 0.6)


func return_to_edit() -> void:
	sim.stop_simulation()
	sim.load_environment_only(challenge)
	tool_mode = ToolMode.SELECT_MOVE
	preview_root.visible = true
	build_zone_meshes.visible = true
	snap_markers_root.visible = true
	overlay_root.visible = true
	_clear_replay_nodes()
	_rebuild_preview()
	mode_changed.emit("build")
	var am := Services.audio()
	if is_instance_valid(am):
		am.play_music("music_workshop", 0.6)


func start_demo_preview() -> void:
	var demo_raw: Variant = challenge.get("demo_blueprint", {})
	if not (demo_raw is Dictionary) or (demo_raw as Dictionary).is_empty():
		var gs := Services.game_state()
		if is_instance_valid(gs):
			gs.show_toast(String(challenge.get("demo_caption", challenge.get("hint", "Build your invention!"))), false)
		return
	var demo_bp := BlueprintModel.from_dict(demo_raw)
	demo_bp.challenge_id = String(challenge.get("id", ""))
	demo_bp.seed = int(challenge.get("seed", 1))
	tool_mode = ToolMode.DEMO
	_clear_ghost()
	preview_root.visible = false
	build_zone_meshes.visible = false
	snap_markers_root.visible = false
	overlay_root.visible = false
	sim.start_simulation(challenge, demo_bp, false)
	mode_changed.emit("demo")


func start_replay_playback(replay_dict: Dictionary) -> void:
	_replay_data = replay_dict
	_replay_index = 0
	_replay_accum = 0.0
	tool_mode = ToolMode.REPLAY
	sim.stop_simulation()
	sim.load_environment_only(challenge)
	preview_root.visible = false
	build_zone_meshes.visible = false
	snap_markers_root.visible = false
	_clear_replay_nodes()
	if blueprint != null:
		for p in blueprint.parts:
			var vis := MeshFactory.build_component_visual(String(p["type"]))
			add_child(vis)
			_replay_nodes[String(p["id"])] = vis
	for pl in challenge.get("payloads", []):
		var vis_pl := MeshFactory.build_payload_visual(String(pl["kind"]))
		add_child(vis_pl)
		_replay_nodes[String(pl["id"])] = vis_pl
	mode_changed.emit("replay")


func _clear_replay_nodes() -> void:
	for n in _replay_nodes.values():
		if is_instance_valid(n):
			n.queue_free()
	_replay_nodes.clear()


func _process(delta: float) -> void:
	if tool_mode != ToolMode.REPLAY:
		return
	var frames: Array = _replay_data.get("frames", [])
	if frames.is_empty():
		return
	_replay_accum += delta
	var frame_time := float(SimulationController.REPLAY_SAMPLE_INTERVAL) * SimulationController.FIXED_DT
	while _replay_accum >= frame_time:
		_replay_accum -= frame_time
		_replay_index = (_replay_index + 1) % frames.size()
	var f: Dictionary = frames[_replay_index]
	var poses: Dictionary = f.get("p", {})
	for id_key in poses.keys():
		if _replay_nodes.has(id_key):
			var arr: Array = poses[id_key]
			var node: Node3D = _replay_nodes[id_key]
			node.position = Vector3(float(arr[0]), float(arr[1]), 0.0)
			node.rotation = Vector3(0.0, 0.0, float(arr[2]))


func screen_to_world_xy(screen_pos: Vector2) -> Vector2:
	if diorama == null or diorama.camera == null:
		return Vector2.ZERO
	var ray_orig := diorama.camera.project_ray_origin(screen_pos)
	var ray_dir := diorama.camera.project_ray_normal(screen_pos)
	if absf(ray_dir.z) < 0.0001:
		return Vector2.ZERO
	var t := -ray_orig.z / ray_dir.z
	var hit := ray_orig + ray_dir * t
	return Vector2(hit.x, hit.y)


func reset_camera_view() -> void:
	_cam_center = Vector2(0.0, 2.2)
	_cam_zoom_z = 16.5
	if diorama != null:
		diorama.set_camera_view(_cam_center, _cam_zoom_z)


func toggle_engineering_specs() -> bool:
	show_engineering_specs = not show_engineering_specs
	_refresh_build_overlays()
	return show_engineering_specs


func handle_workspace_input(event: InputEvent) -> void:
	if tool_mode == ToolMode.SIMULATE or tool_mode == ToolMode.REPLAY or tool_mode == ToolMode.DEMO:
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_cam_zoom_z = clampf(_cam_zoom_z - 1.2, 8.5, 26.0)
			diorama.set_camera_view(_cam_center, _cam_zoom_z)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_cam_zoom_z = clampf(_cam_zoom_z + 1.2, 8.5, 26.0)
			diorama.set_camera_view(_cam_center, _cam_zoom_z)
		elif mb.button_index == MOUSE_BUTTON_RIGHT:
			_panning_cam = mb.pressed
			_last_pointer_pos = mb.position
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_on_pointer_down(mb.position)
			else:
				_dragging_part = false
				_panning_cam = false
	elif event is InputEventKey:
		var kev := event as InputEventKey
		if kev.pressed and not kev.echo:
			if kev.keycode == KEY_Q:
				rotate_selected(15.0)
			elif kev.keycode == KEY_E:
				rotate_selected(-15.0)
			elif kev.keycode == KEY_DELETE or kev.keycode == KEY_BACKSPACE:
				delete_selected()
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if _panning_cam:
			var delta_px := mm.position - _last_pointer_pos
			_last_pointer_pos = mm.position
			_cam_center.x = clampf(_cam_center.x - delta_px.x * 0.018, -9.0, 9.0)
			_cam_center.y = clampf(_cam_center.y + delta_px.y * 0.018, -1.0, 7.0)
			diorama.set_camera_view(_cam_center, _cam_zoom_z)
		elif _dragging_part and not selected_part_id.is_empty():
			_drag_selected_to(screen_to_world_xy(mm.position))
		elif tool_mode == ToolMode.PLACE_PART:
			_update_ghost_preview(screen_to_world_xy(mm.position))
	elif event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			_touches[st.index] = st.position
		else:
			_touches.erase(st.index)
		if _touches.size() >= 2 and _touches.has(0) and _touches.has(1):
			_dragging_part = false
			_panning_cam = false
			_last_pinch_dist = (_touches[0] as Vector2).distance_to(_touches[1] as Vector2)
		elif st.index == 0:
			if st.pressed:
				_on_pointer_down(st.position)
			else:
				_dragging_part = false
				_panning_cam = false
				_last_pinch_dist = 0.0
	elif event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		_touches[sd.index] = sd.position
		if _touches.size() >= 2 and _touches.has(0) and _touches.has(1):
			var cur_dist := (_touches[0] as Vector2).distance_to(_touches[1] as Vector2)
			if _last_pinch_dist > 1.0:
				var diff := cur_dist - _last_pinch_dist
				_cam_zoom_z = clampf(_cam_zoom_z - diff * 0.025, 8.5, 26.0)
			_last_pinch_dist = cur_dist
			_cam_center.x = clampf(_cam_center.x - sd.relative.x * 0.014, -9.0, 9.0)
			_cam_center.y = clampf(_cam_center.y + sd.relative.y * 0.014, -1.0, 7.0)
			diorama.set_camera_view(_cam_center, _cam_zoom_z)
		elif sd.index == 0:
			if _panning_cam:
				_cam_center.x = clampf(_cam_center.x - sd.relative.x * 0.018, -9.0, 9.0)
				_cam_center.y = clampf(_cam_center.y + sd.relative.y * 0.018, -1.0, 7.0)
				diorama.set_camera_view(_cam_center, _cam_zoom_z)
			elif _dragging_part and not selected_part_id.is_empty():
				_drag_selected_to(screen_to_world_xy(sd.position))


func _on_pointer_down(screen_pos: Vector2) -> void:
	var wpos := screen_to_world_xy(screen_pos)
	if tool_mode == ToolMode.PLACE_PART:
		_place_part_at(active_palette_type, wpos)
		return
	if tool_mode == ToolMode.LINK_A:
		var hit_id := _pick_endpoint_near(wpos)
		if not hit_id.is_empty():
			pending_link_a_id = hit_id
			pending_link_a_local = Vector2.ZERO
			tool_mode = ToolMode.LINK_B
			mode_changed.emit("link_b")
			var am := Services.audio()
			if is_instance_valid(am):
				am.play_sfx("ui_tap")
		else:
			var gs := Services.game_state()
			if is_instance_valid(gs):
				gs.show_toast("Tap a part or anchor pin to start link", false)
		return
	if tool_mode == ToolMode.LINK_B:
		var hit_b := _pick_endpoint_near(wpos)
		if not hit_b.is_empty() and hit_b != pending_link_a_id:
			_add_link_between(pending_link_type, pending_link_a_id, hit_b)
			tool_mode = ToolMode.SELECT_MOVE
			mode_changed.emit("build")
		else:
			var gs := Services.game_state()
			if is_instance_valid(gs):
				gs.show_toast("Tap a different part or anchor pin to complete link", false)
		return

	# Select / drag existing part, or 1-finger empty-canvas pan
	var picked := _pick_part_near(wpos)
	selected_part_id = picked
	if not picked.is_empty():
		push_undo_snapshot()
		_dragging_part = true
		_panning_cam = false
		var am := Services.audio()
		if is_instance_valid(am):
			am.play_sfx("ui_tap")
	else:
		_panning_cam = true
		_last_pointer_pos = screen_pos
	_refresh_snap_previews()
	_refresh_selection_visual()


func _pick_part_near(wpos: Vector2) -> String:
	if blueprint == null:
		return ""
	var best_id := ""
	var best_d := 1.18
	for p in blueprint.parts:
		var pp := Vector2(float(p["pos"][0]), float(p["pos"][1]))
		var d := pp.distance_to(wpos)
		if d < best_d:
			best_d = d
			best_id = String(p["id"])
	return best_id


func _pick_endpoint_near(wpos: Vector2) -> String:
	var best_id := _pick_part_near(wpos)
	var best_d := 1.1
	if not best_id.is_empty():
		var p := blueprint.find_part(best_id)
		best_d = Vector2(float(p["pos"][0]), float(p["pos"][1])).distance_to(wpos)
	for anc in challenge.get("anchors", []):
		var ap := Vector2(float(anc["pos"][0]), float(anc["pos"][1]))
		var d := ap.distance_to(wpos)
		if d < best_d:
			best_d = d
			best_id = String(anc["id"])
	return best_id


func _snap_position_with_assist(raw_pos: Vector2, exclude_id: String = "", comp_type: String = "", rot_deg: float = 0.0) -> Vector2:
	_last_snap_happened = false
	var pos := raw_pos
	if grid_snap_enabled:
		pos = Vector2(snappedf(pos.x, grid_step), snappedf(pos.y, grid_step))

	var probe_type := comp_type
	var probe_rot := rot_deg
	if probe_type.is_empty() and not exclude_id.is_empty() and blueprint != null:
		var ex := blueprint.find_part(exclude_id)
		probe_type = String(ex.get("type", ""))
		probe_rot = float(ex.get("rot_deg", 0.0))

	if probe_type.is_empty():
		for anc in challenge.get("anchors", []):
			var ap := Vector2(float(anc["pos"][0]), float(anc["pos"][1]))
			if pos.distance_to(ap) < 0.36:
				_last_snap_happened = true
				return ap
		return pos

	# Socket-to-Socket Magnetic Snapping: align closest socket of dragged part onto target socket or anchor
	var probe_entry := {"id": "__probe", "type": probe_type, "pos": [raw_pos.x, raw_pos.y], "rot_deg": probe_rot}
	var my_snaps := ContraptionBuilder3D._get_world_snaps(probe_entry)
	var best_delta := Vector2.ZERO
	var best_dist := 0.42

	for anc in challenge.get("anchors", []):
		var ap := Vector2(float(anc["pos"][0]), float(anc["pos"][1]))
		for msp in my_snaps:
			var d := msp.distance_to(ap)
			if d < best_dist:
				var cand := raw_pos + (ap - msp)
				if not _would_overlap_same_lane(probe_type, cand, exclude_id):
					best_dist = d
					best_delta = cand - pos
	if blueprint != null:
		for p in blueprint.parts:
			if String(p["id"]) == exclude_id:
				continue
			for sp in ContraptionBuilder3D._get_world_snaps(p):
				for msp in my_snaps:
					var d := msp.distance_to(sp)
					if d < best_dist:
						var cand := raw_pos + (sp - msp)
						if not _would_overlap_same_lane(probe_type, cand, exclude_id):
							best_dist = d
							best_delta = cand - pos
	if best_dist < 0.42:
		var snapped_s := pos + best_delta
		_last_snap_happened = true
		return Vector2(snappedf(snapped_s.x, 0.01), snappedf(snapped_s.y, 0.01))
	return pos


func _would_overlap_same_lane(comp_type: String, cand_pos: Vector2, exclude_id: String = "") -> bool:
	if blueprint == null or not ComponentCatalog.has_component(comp_type):
		return false
	if comp_type == "hinge":
		return false
	var lane := int(ComponentCatalog.get_def(comp_type).get("z_lane", 0))
	for p in blueprint.parts:
		if String(p["id"]) == exclude_id:
			continue
		var ot := String(p.get("type", ""))
		if ot == "hinge" or not ComponentCatalog.has_component(ot):
			continue
		if int(ComponentCatalog.get_def(ot).get("z_lane", 0)) == lane:
			var op := Vector2(float(p["pos"][0]), float(p["pos"][1]))
			if op.distance_to(cand_pos) < BlueprintModel.MIN_SAME_LANE_SEPARATION:
				return true
	return false


func _clear_ghost() -> void:
	if ghost_root == null:
		return
	for c in ghost_root.get_children():
		c.queue_free()


func _update_ghost_preview(wpos: Vector2) -> void:
	_clear_ghost()
	if tool_mode != ToolMode.PLACE_PART or active_palette_type.is_empty():
		return
	var snapped := _clamp_to_build_zones(_snap_position_with_assist(wpos, "", active_palette_type, pending_place_rot_deg))
	var valid := not _would_overlap_same_lane(active_palette_type, snapped)
	var ghost := MeshFactory.build_component_visual(active_palette_type)
	ghost.position = Vector3(snapped.x, snapped.y, 0.16)
	ghost.rotation_degrees = Vector3(0.0, 0.0, pending_place_rot_deg)
	var tint := MeshFactory.get_mat(Color(0.24, 0.92, 0.54) if valid else Color(0.96, 0.25, 0.22), 0.4, 0.0, 0.45, 0.35)
	_apply_mat_recursive(ghost, tint)
	ghost_root.add_child(ghost)


func _apply_mat_recursive(node: Node, mat: Material) -> void:
	if node is MeshInstance3D:
		(node as MeshInstance3D).material_override = mat
	for c in node.get_children():
		_apply_mat_recursive(c, mat)


func _clamp_to_build_zones(pos: Vector2) -> Vector2:
	var zones: Array = challenge.get("build_zones", [])
	if zones.is_empty():
		return pos
	var best := pos
	var best_dist := 99999.0
	for z in zones:
		var zx := float(z.get("x", 0.0))
		var zy := float(z.get("y", 2.5))
		var hw := float(z.get("w", 20.0)) * 0.5
		var hh := float(z.get("h", 12.0)) * 0.5
		var clamped := Vector2(clampf(pos.x, zx - hw, zx + hw), clampf(pos.y, zy - hh, zy + hh))
		var d := clamped.distance_to(pos)
		if d < best_dist:
			best_dist = d
			best = clamped
	return best


func _can_add_material(comp_id: String) -> bool:
	var gs := Services.game_state()
	if is_instance_valid(gs) and gs.active_mode == "sandbox":
		return blueprint.parts.size() < BlueprintModel.MAX_TOTAL_PARTS
	var counts := blueprint.count_by_type()
	var inv: Dictionary = challenge.get("inventory", {})
	if int(counts.get(comp_id, 0)) >= int(inv.get(comp_id, 0)):
		return false
	if blueprint.compute_total_cost() + ComponentCatalog.get_cost(comp_id) > int(challenge.get("budget", 9999)):
		return false
	return true


func _place_part_at(comp_id: String, wpos: Vector2) -> void:
	if blueprint == null:
		return
	if not _can_add_material(comp_id):
		var gs := Services.game_state()
		if is_instance_valid(gs):
			gs.show_toast("Out of %s or budget!" % ComponentCatalog.get_def(comp_id).get("name", comp_id), true)
		return
	var snapped := _clamp_to_build_zones(_snap_position_with_assist(wpos, "", comp_id, pending_place_rot_deg))
	if _would_overlap_same_lane(comp_id, snapped):
		var gs := Services.game_state()
		if is_instance_valid(gs):
			gs.show_toast("Space occupied — drag to an open socket!", true)
		return
	push_undo_snapshot()
	var added := blueprint.add_part(comp_id, snapped, pending_place_rot_deg)
	selected_part_id = String(added["id"])
	_clear_ghost()
	tool_mode = ToolMode.SELECT_MOVE
	mode_changed.emit("build")
	_rebuild_preview()
	_pop_part_visual(selected_part_id)
	if _last_snap_happened and burst_root != null and DisplayServer.get_name() != "headless":
		_spawn_burst(Vector3(snapped.x, snapped.y, 0.3), "snap")
	blueprint_changed.emit()
	var sm := Services.save_manager()
	if is_instance_valid(sm):
		sm.increment_run_stat("parts_placed", 1)
	var am := Services.audio()
	if is_instance_valid(am):
		am.play_sfx("snap_click")
	var mp := Services.mobile()
	if is_instance_valid(mp):
		mp.trigger_haptic(18 if _last_snap_happened else 12)


func _pop_part_visual(pid: String) -> void:
	if DisplayServer.get_name() == "headless" or not _preview_nodes.has(pid):
		return
	var mp := Services.mobile()
	if is_instance_valid(mp) and mp.is_reduced_motion():
		return
	var vis: Node3D = _preview_nodes[pid]
	if not is_instance_valid(vis):
		return
	vis.scale = Vector3.ONE * 0.72
	var tw := create_tween()
	tw.tween_property(vis, "scale", Vector3.ONE * 1.12, 0.10).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(vis, "scale", Vector3.ONE, 0.08).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)


func _drag_selected_to(wpos: Vector2) -> void:
	var p := blueprint.find_part(selected_part_id)
	if p.is_empty():
		return
	var snapped := _clamp_to_build_zones(_snap_position_with_assist(wpos, selected_part_id))
	p["pos"] = [snappedf(snapped.x, 0.01), snappedf(snapped.y, 0.01)]
	_rebuild_preview()
	if _last_snap_happened and _last_snap_fx_pos.distance_to(snapped) > 0.15:
		_last_snap_fx_pos = snapped
		if burst_root != null and DisplayServer.get_name() != "headless":
			_spawn_burst(Vector3(snapped.x, snapped.y, 0.3), "snap")
		var am := Services.audio()
		if is_instance_valid(am):
			am.play_sfx("snap_click")
		var mp := Services.mobile()
		if is_instance_valid(mp):
			mp.trigger_haptic(10)
	blueprint_changed.emit()


func _add_link_between(l_type: String, a_id: String, b_id: String) -> void:
	if not _can_add_material(l_type):
		var gs := Services.game_state()
		if is_instance_valid(gs):
			gs.show_toast("Out of %s or budget!" % ComponentCatalog.get_def(l_type).get("name", l_type), true)
		return
	push_undo_snapshot()
	blueprint.add_link(l_type, a_id, b_id)
	_rebuild_preview()
	blueprint_changed.emit()
	var am := Services.audio()
	if is_instance_valid(am):
		am.play_sfx("elastic" if l_type == "rubber_band" else "snap_click")


func _on_feedback_event(tier: String, sfx_key: String, world_pos: Vector3) -> void:
	var am := Services.audio()
	if is_instance_valid(am) and not sfx_key.is_empty():
		am.play_sfx(sfx_key)
	if diorama != null:
		match tier:
			"small": diorama.add_trauma(0.12)
			"medium": diorama.add_trauma(0.35)
			"large": diorama.add_trauma(0.75)
	if burst_root != null and DisplayServer.get_name() != "headless" and tier in ["medium", "large"]:
		if sfx_key == "victory":
			_spawn_celebration_confetti()
			var mp := Services.mobile()
			if is_instance_valid(mp):
				mp.trigger_haptic(35)
		else:
			_spawn_burst(world_pos, sfx_key)


func _spawn_celebration_confetti() -> void:
	var center := Vector3(4.5, 2.2, 0.4)
	var tgts: Array = challenge.get("targets", [])
	if not tgts.is_empty():
		var tp: Array = tgts[0].get("pos", [4.5, 1.5])
		center = Vector3(float(tp[0]), float(tp[1]) + 0.5, 0.45)
	var cols := [
		Color(1.0, 0.78, 0.14),
		Color(0.96, 0.50, 0.14),
		Color(0.18, 0.78, 0.46),
		Color(0.92, 0.28, 0.36)
	]
	var cube := BoxMesh.new()
	cube.size = Vector3(0.18, 0.18, 0.08)
	for i in range(14):
		var p := MeshInstance3D.new()
		p.mesh = cube
		p.position = center
		p.material_override = MeshFactory.get_mat(cols[i % cols.size()], 0.35, 0.0, 0.95, 0.45)
		burst_root.add_child(p)
		var tw := create_tween()
		var off := Vector3(randf_range(-2.6, 2.6), randf_range(0.6, 2.8), randf_range(-0.3, 0.6))
		tw.tween_property(p, "position", center + off, 0.68).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(p, "rotation_degrees", Vector3(randf_range(-180, 180), 0, randf_range(-360, 360)), 0.68)
		tw.parallel().tween_property(p, "scale", Vector3.ONE * 0.12, 0.68)
		tw.tween_callback(p.queue_free)


func _spawn_burst(wpos: Vector3, kind: String) -> void:
	var col := Color(0.98, 0.32, 0.22) if kind == "fail_comedy" else (Color(0.24, 0.94, 0.68) if kind == "snap" else Color(0.98, 0.85, 0.24))
	var mat := MeshFactory.get_mat(col, 0.3, 0.0, 0.85, 0.6)
	var sph := SphereMesh.new()
	sph.radius = 0.12 if kind == "snap" else 0.16
	sph.height = 0.24 if kind == "snap" else 0.32
	for _i in range(4):
		var p := MeshInstance3D.new()
		p.mesh = sph
		p.position = wpos
		p.material_override = mat
		burst_root.add_child(p)
		var tw := create_tween()
		var off := Vector3(randf_range(-0.9, 0.9), randf_range(0.2, 1.1), 0.3)
		tw.tween_property(p, "position", wpos + off, 0.38).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(p, "scale", Vector3.ONE * 0.05, 0.38)
		tw.tween_callback(p.queue_free)
