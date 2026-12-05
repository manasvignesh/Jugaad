class_name WorldDiorama
extends Node3D

var camera: Camera3D
var sun: DirectionalLight3D
var world_env: WorldEnvironment
var diorama_props: Node3D
var rain_nodes: Array[Node3D] = []
var wind_ribbons: Array[Node3D] = []

var camera_target_pos: Vector3 = Vector3(0.0, 2.5, 16.5)
var camera_zoom_z: float = 16.5
var _trauma: float = 0.0
var _shake_t: float = 0.0
var _base_cam_pos: Vector3 = Vector3(0.0, 2.5, 16.5)
var _wind_vec: Vector2 = Vector2.ZERO
var _rain_active: bool = false


func _ready() -> void:
	_setup_lighting()
	_setup_camera()
	diorama_props = Node3D.new()
	diorama_props.name = "DioramaProps"
	add_child(diorama_props)


func _setup_lighting() -> void:
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42.0, -28.0, 0.0)
	sun.light_energy = 1.32
	sun.light_color = Color(1.0, 0.96, 0.86)
	var mp := Services.mobile()
	sun.shadow_enabled = mp.current_quality != "eco" if is_instance_valid(mp) else true
	add_child(sun)

	# Cool sky-bounce rim light so terracotta undersides stay crisp on mobile
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(26.0, 145.0, 0.0)
	rim.light_energy = 0.42
	rim.light_color = Color(0.68, 0.84, 1.0)
	rim.shadow_enabled = false
	add_child(rim)

	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.20, 0.44, 0.76)
	sky_mat.sky_horizon_color = Color(0.98, 0.68, 0.42)
	sky_mat.ground_bottom_color = Color(0.24, 0.17, 0.13)
	sky_mat.ground_horizon_color = Color(0.78, 0.52, 0.35)
	env.sky.sky_material = sky_mat
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.78
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_light_color = Color(0.92, 0.72, 0.54)
	env.fog_density = 0.005
	env.fog_sky_affect = 0.12
	env.glow_enabled = true
	env.glow_intensity = 0.35
	env.glow_bloom = 0.12
	world_env = WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)


func _setup_camera() -> void:
	camera = Camera3D.new()
	camera.name = "MainCamera"
	camera.fov = 42.0
	camera.near = 0.2
	camera.far = 120.0
	camera.position = Vector3(0.0, 2.6, camera_zoom_z)
	camera.look_at_from_position(camera.position, Vector3(0.0, 2.0, 0.0), Vector3.UP)
	camera.current = true
	add_child(camera)


func apply_theme(theme_id: String, wind_force: Vector2, rain_enabled: bool) -> void:
	_wind_vec = wind_force
	_rain_active = rain_enabled
	for c in diorama_props.get_children():
		c.queue_free()
	rain_nodes.clear()
	wind_ribbons.clear()

	var palette: Dictionary = JugaadTheme.WORKSHOP_THEMES.get("rooftop_sunset", {})
	match theme_id:
		"village_ghat":
			palette = JugaadTheme.WORKSHOP_THEMES["village_ghat"]
		"science_fair":
			palette = JugaadTheme.WORKSHOP_THEMES["science_fair"]
		"monsoon_lane":
			palette = JugaadTheme.WORKSHOP_THEMES["monsoon_garage"]

	var sky_mat := world_env.environment.sky.sky_material as ProceduralSkyMaterial
	if sky_mat:
		sky_mat.sky_top_color = palette.get("sky_top", Color(0.24, 0.44, 0.72))
		sky_mat.sky_horizon_color = palette.get("sky_horizon", Color(0.95, 0.64, 0.42))
	if world_env and world_env.environment:
		world_env.environment.fog_light_color = palette.get("sky_horizon", Color(0.92, 0.72, 0.54))

	if sun:
		sun.light_energy = 0.88 if rain_enabled else 1.25

	_build_background_diorama(theme_id, palette)
	if rain_enabled:
		_build_rain_streaks()
	if absf(wind_force.x) > 0.4:
		_build_wind_ribbons(signf(wind_force.x))


func _build_background_diorama(theme_id: String, palette: Dictionary) -> void:
	# Distant stylized miniature backdrop plane & silhouettes (z = -5..-12)
	var floor_m := BoxMesh.new()
	floor_m.size = Vector3(44.0, 1.0, 14.0)
	var base := MeshInstance3D.new()
	base.mesh = floor_m
	base.position = Vector3(0.0, -3.4, -4.0)
	base.material_override = MeshFactory.get_terrain_mat("terracotta" if theme_id == "rooftop" else "stone", palette.get("floor_color", Color(0.7, 0.4, 0.3)))
	diorama_props.add_child(base)

	match theme_id:
		"rooftop":
			_spawn_rooftop_props()
		"village_ghat":
			_spawn_ghat_props()
		"monsoon_lane":
			_spawn_monsoon_props()
		"science_fair":
			_spawn_science_fair_props()
		"railway_arch":
			_spawn_railway_props()


func _add_prop_box(pos: Vector3, size: Vector3, col: Color, rot_z: float = 0.0) -> void:
	var bm := BoxMesh.new()
	bm.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = bm
	mi.position = pos
	mi.rotation_degrees = Vector3(0, 0, rot_z)
	mi.material_override = MeshFactory.get_mat(col, 0.8, 0.05)
	diorama_props.add_child(mi)


func _spawn_rooftop_props() -> void:
	# Handcrafted Indian chhat (terrace): brick parapet blocks, whitewash sills, blue Sintex tank & PVC pipes, toran marigold bunting, kites
	_add_prop_box(Vector3(-9.5, 1.2, -5.0), Vector3(2.8, 4.5, 2.2), Color(0.84, 0.44, 0.28))
	_add_prop_box(Vector3(-9.5, 3.55, -5.0), Vector3(3.05, 0.26, 2.42), Color(0.94, 0.90, 0.82))
	_add_prop_box(Vector3(9.5, 1.8, -5.5), Vector3(3.2, 5.5, 2.2), Color(0.78, 0.38, 0.26))
	_add_prop_box(Vector3(9.5, 4.65, -5.5), Vector3(3.45, 0.26, 2.42), Color(0.94, 0.90, 0.82))
	# Distant pastel neighbourhood rooftops & neem trees for depth
	_add_prop_box(Vector3(-4.6, -1.6, -8.8), Vector3(4.5, 3.4, 2.0), Color(0.90, 0.72, 0.52))
	_add_prop_box(Vector3(4.2, -1.2, -9.2), Vector3(4.8, 4.2, 2.0), Color(0.72, 0.80, 0.86))
	_add_prop_box(Vector3(-11.5, -1.4, -12.5), Vector3(6.2, 4.8, 2.2), Color(0.84, 0.64, 0.54))
	_add_prop_box(Vector3(0.2, -1.8, -13.5), Vector3(7.4, 4.0, 2.2), Color(0.78, 0.72, 0.62))
	_add_prop_box(Vector3(11.8, -1.0, -12.5), Vector3(6.0, 5.4, 2.2), Color(0.88, 0.76, 0.56))
	# Neem tree canopies peeking behind terrace walls
	for tx in [-6.8, 6.6]:
		var trunk := CylinderMesh.new()
		trunk.top_radius = 0.16
		trunk.bottom_radius = 0.24
		trunk.height = 2.6
		var trn := MeshInstance3D.new()
		trn.mesh = trunk
		trn.position = Vector3(tx, -0.6, -7.8)
		trn.material_override = MeshFactory.get_mat(Color(0.42, 0.28, 0.18), 0.9, 0.0)
		diorama_props.add_child(trn)
		for l_off in [Vector3(0.0, 1.0, 0.0), Vector3(-0.6, 0.6, 0.1), Vector3(0.6, 0.65, -0.1)]:
			var leaf := SphereMesh.new()
			leaf.radius = 0.92
			leaf.height = 1.55
			var lfn := MeshInstance3D.new()
			lfn.mesh = leaf
			lfn.position = Vector3(tx, -0.2, -7.8) + l_off
			lfn.material_override = MeshFactory.get_mat(Color(0.20, 0.54, 0.28), 0.85, 0.0)
			diorama_props.add_child(lfn)
	# Blue layered Sintex overhead water tank + black lid + pipe
	var tank := CylinderMesh.new()
	tank.top_radius = 0.85
	tank.bottom_radius = 0.85
	tank.height = 1.6
	var tnode := MeshInstance3D.new()
	tnode.mesh = tank
	tnode.position = Vector3(-9.5, 4.45, -5.0)
	tnode.material_override = MeshFactory.get_mat(Color(0.10, 0.46, 0.84), 0.42, 0.05)
	diorama_props.add_child(tnode)
	var tlid := CylinderMesh.new()
	tlid.top_radius = 0.34
	tlid.bottom_radius = 0.36
	tlid.height = 0.14
	var tln := MeshInstance3D.new()
	tln.mesh = tlid
	tln.position = Vector3(-9.5, 5.30, -5.0)
	tln.material_override = MeshFactory.get_mat(Color(0.12, 0.14, 0.18), 0.5, 0.1)
	diorama_props.add_child(tln)
	_add_prop_box(Vector3(-8.4, 3.8, -5.0), Vector3(1.4, 0.12, 0.12), Color(0.86, 0.88, 0.90))
	# Terrace clothes/bunting garland with connecting cord
	_add_prop_box(Vector3(0.0, 6.18, -6.22), Vector3(13.2, 0.04, 0.04), Color(0.28, 0.20, 0.14))
	for b_i in range(-6, 7):
		var col := Color(0.98, 0.58, 0.12) if abs(b_i) % 2 == 0 else Color(0.98, 0.82, 0.16)
		_add_prop_box(Vector3(b_i * 0.95, 6.08 - abs(b_i) * 0.03, -6.2), Vector3(0.38, 0.38, 0.08), col, 45.0)
	# Earthen matka water pots on the right terrace ledge
	for m_i in range(2):
		var pot := SphereMesh.new()
		pot.radius = 0.32
		pot.height = 0.58
		var pnode := MeshInstance3D.new()
		pnode.mesh = pot
		pnode.position = Vector3(8.5 + m_i * 0.85, 5.05, -5.3)
		pnode.material_override = MeshFactory.get_mat(Color(0.72, 0.32, 0.20), 0.82, 0.0)
		diorama_props.add_child(pnode)
	# Makar Sankranti Patang kites in sky
	_add_prop_box(Vector3(5.5, 6.4, -8.5), Vector3(0.85, 0.85, 0.06), Color(0.98, 0.76, 0.14), 45.0)
	_add_prop_box(Vector3(-4.2, 7.1, -9.6), Vector3(0.68, 0.68, 0.06), Color(0.88, 0.22, 0.38), 38.0)


func _spawn_ghat_props() -> void:
	for step in range(4):
		_add_prop_box(Vector3(-8.5 + step * 0.9, -1.2 - step * 0.4, -4.5), Vector3(3.6, 0.6, 3.0), Color(0.78, 0.66, 0.48))
		_add_prop_box(Vector3(8.5 - step * 0.9, -1.2 - step * 0.4, -4.5), Vector3(3.6, 0.6, 3.0), Color(0.78, 0.66, 0.48))
	# Sandstone ghat pavilions + tiered temple shikhara domes + glowing diya lanterns
	_add_prop_box(Vector3(-10.5, 2.2, -7.0), Vector3(2.8, 5.0, 2.5), Color(0.88, 0.72, 0.46))
	_add_prop_box(Vector3(-10.5, 5.2, -7.0), Vector3(1.9, 1.4, 1.9), Color(0.92, 0.56, 0.22))
	_add_prop_box(Vector3(10.5, 2.4, -7.0), Vector3(2.6, 5.4, 2.5), Color(0.84, 0.56, 0.34))
	_add_prop_box(Vector3(10.5, 5.6, -7.0), Vector3(1.7, 1.3, 1.7), Color(0.92, 0.56, 0.22))
	for diya_x in [-7.2, -5.8, 5.8, 7.2]:
		var glow := SphereMesh.new()
		glow.radius = 0.16
		glow.height = 0.28
		var gnode := MeshInstance3D.new()
		gnode.mesh = glow
		gnode.position = Vector3(diya_x, -0.75, -3.5)
		gnode.material_override = MeshFactory.get_mat(Color(1.0, 0.74, 0.20), 0.25, 0.0, 1.0, 0.7)
		diorama_props.add_child(gnode)


func _spawn_monsoon_props() -> void:
	for i in range(-2, 3):
		var col := Color(0.22, 0.46, 0.62) if i % 2 == 0 else Color(0.70, 0.34, 0.24)
		_add_prop_box(Vector3(i * 5.2, 2.4, -6.5), Vector3(4.2, 6.5, 2.5), col)
		# Striped corrugated monsoon awning
		_add_prop_box(Vector3(i * 5.2, 1.5, -5.0), Vector3(4.4, 0.28, 1.4), Color(0.96, 0.66, 0.14), -14.0)
		# Warm glowing shopfront lantern under each awning
		var bulb := SphereMesh.new()
		bulb.radius = 0.18
		bulb.height = 0.32
		var bnode := MeshInstance3D.new()
		bnode.mesh = bulb
		bnode.position = Vector3(i * 5.2, 0.95, -4.6)
		bnode.material_override = MeshFactory.get_mat(Color(1.0, 0.84, 0.38), 0.2, 0.0, 1.0, 0.85)
		diorama_props.add_child(bnode)


func _spawn_science_fair_props() -> void:
	# School courtyard exhibition boards, warm stage proscenium & colorful bunting
	_add_prop_box(Vector3(0.0, 2.6, -5.5), Vector3(22.0, 7.0, 0.5), Color(0.94, 0.90, 0.80))
	_add_prop_box(Vector3(0.0, 5.9, -5.1), Vector3(14.0, 0.75, 0.4), Color(0.14, 0.36, 0.56))
	for i in range(-8, 9):
		var c := Color(0.96, 0.56, 0.14) if abs(i) % 2 == 0 else Color(0.16, 0.68, 0.46)
		_add_prop_box(Vector3(i * 1.1, 6.2, -4.6), Vector3(0.55, 0.55, 0.08), c, 45.0)


func _spawn_railway_props() -> void:
	# Heritage red-brick station masonry pillars, arches & station clock
	for i in range(-2, 3):
		_add_prop_box(Vector3(i * 5.0, 1.0, -6.2), Vector3(2.2, 6.0, 2.2), Color(0.60, 0.32, 0.24))
		_add_prop_box(Vector3(i * 5.0, 4.1, -6.2), Vector3(2.5, 0.36, 2.4), Color(0.88, 0.84, 0.74))
	_add_prop_box(Vector3(0.0, 4.7, -6.2), Vector3(24.0, 1.1, 2.4), Color(0.66, 0.36, 0.26))
	var clk := CylinderMesh.new()
	clk.top_radius = 0.75
	clk.bottom_radius = 0.75
	clk.height = 0.24
	var cnode := MeshInstance3D.new()
	cnode.mesh = clk
	cnode.position = Vector3(0.0, 4.7, -4.9)
	cnode.rotation_degrees = Vector3(90, 0, 0)
	cnode.material_override = MeshFactory.get_mat(Color(0.96, 0.92, 0.80), 0.35, 0.1, 1.0, 0.25)
	diorama_props.add_child(cnode)


func _build_rain_streaks() -> void:
	var rm := BoxMesh.new()
	rm.size = Vector3(0.03, 0.55, 0.03)
	var mat := MeshFactory.get_mat(Color(0.75, 0.88, 1.0), 0.1, 0.0, 0.45)
	var mp := Services.mobile()
	var count := 18 if (is_instance_valid(mp) and mp.current_quality == "eco") else 32
	for i in range(count):
		var drop := MeshInstance3D.new()
		drop.mesh = rm
		drop.material_override = mat
		drop.position = Vector3(-11.0 + fmod(i * 1.37, 22.0), fmod(i * 2.13, 10.0), -1.5 - fmod(i * 0.7, 3.0))
		drop.rotation_degrees = Vector3(0, 0, -12.0)
		diorama_props.add_child(drop)
		rain_nodes.append(drop)


func _build_wind_ribbons(dir_sign: float) -> void:
	var wm := BoxMesh.new()
	wm.size = Vector3(1.2, 0.04, 0.04)
	var mat := MeshFactory.get_mat(Color(0.95, 0.98, 1.0), 0.2, 0.0, 0.38)
	for i in range(8):
		var rib := MeshInstance3D.new()
		rib.mesh = wm
		rib.material_override = mat
		rib.position = Vector3(-10.0 + i * 2.6, 1.0 + (i % 4) * 1.4, -0.9)
		rib.set_meta("dir", dir_sign)
		diorama_props.add_child(rib)
		wind_ribbons.append(rib)


func add_trauma(amount: float) -> void:
	var mp := Services.mobile()
	var scale: float = mp.shake_strength() if is_instance_valid(mp) else 1.0
	if scale <= 0.01:
		return
	_trauma = clampf(_trauma + amount * scale, 0.0, 1.0)


func set_camera_view(center_xy: Vector2, zoom_z: float) -> void:
	camera_zoom_z = clampf(zoom_z, 9.0, 26.0)
	_base_cam_pos = Vector3(center_xy.x, center_xy.y, camera_zoom_z)


func _process(delta: float) -> void:
	if camera == null:
		return
	var real_dt := delta / maxf(Engine.time_scale, 0.0001)
	camera.position = camera.position.lerp(_base_cam_pos, minf(1.0, real_dt * 8.0))
	if _trauma > 0.0:
		_trauma = maxf(_trauma - 1.6 * real_dt, 0.0)
		_shake_t += real_dt * 32.0
		var s := _trauma * _trauma
		camera.h_offset = 0.24 * s * sin(_shake_t * 1.7)
		camera.v_offset = 0.18 * s * sin(_shake_t * 2.3)
	else:
		camera.h_offset = 0.0
		camera.v_offset = 0.0

	var mp := Services.mobile()
	if not (is_instance_valid(mp) and mp.is_reduced_motion()):
		for r in rain_nodes:
			if is_instance_valid(r):
				r.position.y -= delta * 14.0
				r.position.x -= delta * 2.5
				if r.position.y < -2.0:
					r.position.y = 9.5
					r.position.x = fmod(r.position.x + 22.0, 22.0) - 11.0
		for w in wind_ribbons:
			if is_instance_valid(w):
				var d := float(w.get_meta("dir", 1.0))
				w.position.x += d * delta * 8.5
				if w.position.x > 12.0:
					w.position.x = -12.0
				elif w.position.x < -12.0:
					w.position.x = 12.0
