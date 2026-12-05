class_name MeshFactory
extends RefCounted

static var _mat_cache: Dictionary = {}
static var _tex_cache: Dictionary = {}


static func _get_proc_tex(kind: String) -> Texture2D:
	if _tex_cache.has(kind):
		return _tex_cache[kind]
	var size := 128
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var noise := FastNoiseLite.new()
	noise.seed = 42 + kind.hash()
	match kind:
		"terracotta":
			noise.frequency = 0.08
			for y in range(size):
				var row := y / 32
				var offset := (row % 2) * 32
				var is_mortar_y := (y % 32) < 2
				for x in range(size):
					var is_mortar_x := ((x + offset) % 64) < 2
					var n := noise.get_noise_2d(float(x), float(y)) * 0.08
					if is_mortar_y or is_mortar_x:
						img.set_pixel(x, y, Color(0.76 + n, 0.68 + n, 0.60 + n, 1.0))
					else:
						var brick_tint := float(((x + offset) / 64 + row * 3) % 3) * 0.03 - 0.03
						img.set_pixel(x, y, Color(clampf(0.92 + n + brick_tint, 0.0, 1.0), clampf(0.86 + n + brick_tint, 0.0, 1.0), clampf(0.82 + n, 0.0, 1.0), 1.0))
		"stone":
			noise.frequency = 0.06
			for y in range(size):
				var row := y / 42
				var offset := (row % 2) * 28
				var is_seam_y := (y % 42) < 2
				for x in range(size):
					var is_seam_x := ((x + offset) % 64) < 2
					var n := noise.get_noise_2d(float(x), float(y)) * 0.10
					if is_seam_y or is_seam_x:
						img.set_pixel(x, y, Color(0.68 + n, 0.66 + n, 0.62 + n, 1.0))
					else:
						img.set_pixel(x, y, Color(clampf(0.94 + n, 0.0, 1.0), clampf(0.92 + n, 0.0, 1.0), clampf(0.88 + n, 0.0, 1.0), 1.0))
		"wood":
			noise.frequency = 0.14
			for y in range(size):
				for x in range(size):
					var grain := sin(float(y) * 0.45 + noise.get_noise_2d(float(x) * 0.35, float(y) * 1.4) * 5.0) * 0.08
					var v := clampf(0.92 + grain, 0.70, 1.0)
					img.set_pixel(x, y, Color(v, v * 0.96, v * 0.90, 1.0))
		_:
			noise.frequency = 0.09
			for y in range(size):
				for x in range(size):
					var n := noise.get_noise_2d(float(x), float(y)) * 0.09
					img.set_pixel(x, y, Color(clampf(0.92 + n, 0.0, 1.0), clampf(0.92 + n, 0.0, 1.0), clampf(0.92 + n, 0.0, 1.0), 1.0))
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	_tex_cache[kind] = tex
	return tex


static func get_terrain_mat(kind: String, color: Color) -> StandardMaterial3D:
	var tex_kind := "wood" if kind == "wood" else ("stone" if kind == "stone" else "terracotta")
	var key := "terrain_%s_%s" % [tex_kind, color.to_html()]
	if _mat_cache.has(key):
		return _mat_cache[key]
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.albedo_texture = _get_proc_tex(tex_kind)
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3(0.45, 0.45, 0.45)
	mat.roughness = 0.82 if tex_kind != "wood" else 0.72
	mat.metallic = 0.02
	_mat_cache[key] = mat
	return mat


static func get_mat(color: Color, roughness: float = 0.65, metallic: float = 0.05, alpha: float = 1.0, emission_strength: float = 0.0) -> StandardMaterial3D:
	var key := "%s_%.2f_%.2f_%.2f_%.2f" % [color.to_html(), roughness, metallic, alpha, emission_strength]
	if _mat_cache.has(key):
		return _mat_cache[key]
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(color.r, color.g, color.b, alpha)
	mat.roughness = roughness
	mat.metallic = metallic
	if alpha < 0.99:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if emission_strength > 0.01:
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = emission_strength
	_mat_cache[key] = mat
	return mat


static func _col_from_arr(arr: Array, fallback: Color = Color.WHITE) -> Color:
	if arr.size() >= 3:
		return Color(float(arr[0]), float(arr[1]), float(arr[2]))
	return fallback


static func build_component_visual(comp_type: String) -> Node3D:
	var root := Node3D.new()
	root.name = "Visual_" + comp_type
	var def := ComponentCatalog.get_def(comp_type)
	var c1 := _col_from_arr(def.get("primary_color", []), Color(0.8, 0.6, 0.3))
	var c2 := _col_from_arr(def.get("accent_color", []), Color(0.4, 0.4, 0.4))
	var sz: Array = def.get("size", [1.0, 0.2, 0.2])
	var sx := float(sz[0])
	var sy := float(sz[1])
	var sz_depth := float(sz[2])

	match comp_type:
		"bamboo_stick":
			var cyl := CylinderMesh.new()
			cyl.top_radius = sy * 0.48
			cyl.bottom_radius = sy * 0.52
			cyl.height = sx
			cyl.radial_segments = 10
			var body := MeshInstance3D.new()
			body.mesh = cyl
			body.rotation_degrees = Vector3(0, 0, 90)
			body.material_override = get_mat(c1, 0.55, 0.02)
			root.add_child(body)
			for x_off in [-0.55, 0.0, 0.55]:
				var ring := CylinderMesh.new()
				ring.top_radius = sy * 0.58
				ring.bottom_radius = sy * 0.58
				ring.height = 0.07
				ring.radial_segments = 10
				var rnode := MeshInstance3D.new()
				rnode.mesh = ring
				rnode.position = Vector3(x_off, 0, 0)
				rnode.rotation_degrees = Vector3(0, 0, 90)
				rnode.material_override = get_mat(c2, 0.7, 0.0)
				root.add_child(rnode)

		"wooden_plank":
			var box := BoxMesh.new()
			box.size = Vector3(sx, sy, sz_depth)
			var plank := MeshInstance3D.new()
			plank.mesh = box
			plank.material_override = get_terrain_mat("wood", c1)
			root.add_child(plank)
			for x_off in [-sx * 0.4, sx * 0.4]:
				var trim := BoxMesh.new()
				trim.size = Vector3(0.08, sy + 0.02, sz_depth + 0.02)
				var tnode := MeshInstance3D.new()
				tnode.mesh = trim
				tnode.position = Vector3(x_off, 0, 0)
				tnode.material_override = get_mat(c2, 0.65, 0.2)
				root.add_child(tnode)

		"cardboard_sheet":
			var box := BoxMesh.new()
			box.size = Vector3(sx, sy, sz_depth)
			var sheet := MeshInstance3D.new()
			sheet.mesh = box
			sheet.material_override = get_mat(c1, 0.90, 0.0)
			root.add_child(sheet)
			var tape := BoxMesh.new()
			tape.size = Vector3(0.28, sy + 0.02, sz_depth + 0.02)
			var tnode := MeshInstance3D.new()
			tnode.mesh = tape
			tnode.material_override = get_mat(c2, 0.50, 0.0)
			root.add_child(tnode)

		"plastic_bottle":
			var body_m := CylinderMesh.new()
			body_m.top_radius = sy * 0.48
			body_m.bottom_radius = sy * 0.48
			body_m.height = sx * 0.70
			body_m.radial_segments = 14
			var bnode := MeshInstance3D.new()
			bnode.mesh = body_m
			bnode.position = Vector3(-0.08, 0, 0)
			bnode.rotation_degrees = Vector3(0, 0, 90)
			bnode.material_override = get_mat(c1, 0.16, 0.06, 0.84)
			root.add_child(bnode)
			# Molded grip ribs + bright aqua label wrap
			var lbl := CylinderMesh.new()
			lbl.top_radius = sy * 0.50
			lbl.bottom_radius = sy * 0.50
			lbl.height = sx * 0.24
			lbl.radial_segments = 14
			var lnode := MeshInstance3D.new()
			lnode.mesh = lbl
			lnode.position = Vector3(-0.06, 0, 0)
			lnode.rotation_degrees = Vector3(0, 0, 90)
			lnode.material_override = get_mat(Color(0.08, 0.52, 0.82), 0.35, 0.05)
			root.add_child(lnode)
			var neck := CylinderMesh.new()
			neck.top_radius = sy * 0.24
			neck.bottom_radius = sy * 0.46
			neck.height = 0.14
			neck.radial_segments = 12
			var nnode := MeshInstance3D.new()
			nnode.mesh = neck
			nnode.position = Vector3(sx * 0.28, 0, 0)
			nnode.rotation_degrees = Vector3(0, 0, 90)
			nnode.material_override = get_mat(c1, 0.18, 0.05, 0.86)
			root.add_child(nnode)
			var cap_m := CylinderMesh.new()
			cap_m.top_radius = sy * 0.22
			cap_m.bottom_radius = sy * 0.24
			cap_m.height = 0.12
			cap_m.radial_segments = 10
			var cnode := MeshInstance3D.new()
			cnode.mesh = cap_m
			cnode.position = Vector3(sx * 0.40, 0, 0)
			cnode.rotation_degrees = Vector3(0, 0, 90)
			cnode.material_override = get_mat(c2, 0.35, 0.0)
			root.add_child(cnode)

		"bicycle_wheel":
			var radius := sx * 0.5
			var tire := TorusMesh.new()
			tire.inner_radius = radius * 0.72
			tire.outer_radius = radius
			tire.rings = 18
			tire.ring_segments = 8
			var tire_node := MeshInstance3D.new()
			tire_node.mesh = tire
			tire_node.rotation_degrees = Vector3(90, 0, 0)
			tire_node.material_override = get_mat(c1, 0.85, 0.05)
			root.add_child(tire_node)
			for i in range(4):
				var spoke := BoxMesh.new()
				spoke.size = Vector3(radius * 1.55, 0.03, 0.04)
				var snode := MeshInstance3D.new()
				snode.mesh = spoke
				snode.rotation_degrees = Vector3(0, 0, float(i) * 45.0)
				snode.material_override = get_mat(c2, 0.25, 0.85)
				root.add_child(snode)
			var hub := CylinderMesh.new()
			hub.top_radius = 0.10
			hub.bottom_radius = 0.10
			hub.height = 0.22
			var hnode := MeshInstance3D.new()
			hnode.mesh = hub
			hnode.rotation_degrees = Vector3(90, 0, 0)
			hnode.material_override = get_mat(Color(0.88, 0.62, 0.18), 0.3, 0.8)
			root.add_child(hnode)

		"small_motor":
			var cyl := CylinderMesh.new()
			cyl.top_radius = sx * 0.48
			cyl.bottom_radius = sx * 0.48
			cyl.height = sz_depth
			cyl.radial_segments = 12
			var mnode := MeshInstance3D.new()
			mnode.mesh = cyl
			mnode.rotation_degrees = Vector3(90, 0, 0)
			mnode.material_override = get_mat(c1, 0.38, 0.55)
			root.add_child(mnode)
			var rotor := BoxMesh.new()
			rotor.size = Vector3(sx * 0.75, 0.10, sz_depth + 0.08)
			var rnode := MeshInstance3D.new()
			rnode.name = "RotorIndicator"
			rnode.mesh = rotor
			rnode.material_override = get_mat(c2, 0.3, 0.7, 1.0, 0.2)
			root.add_child(rnode)

		"old_fan":
			var ring := TorusMesh.new()
			ring.inner_radius = sx * 0.42
			ring.outer_radius = sx * 0.50
			ring.rings = 18
			ring.ring_segments = 8
			var rnode := MeshInstance3D.new()
			rnode.mesh = ring
			rnode.rotation_degrees = Vector3(0, 90, 0)
			rnode.material_override = get_mat(c1, 0.38, 0.55)
			root.add_child(rnode)
			var inner_ring := TorusMesh.new()
			inner_ring.inner_radius = sx * 0.22
			inner_ring.outer_radius = sx * 0.25
			inner_ring.rings = 14
			inner_ring.ring_segments = 6
			var irnode := MeshInstance3D.new()
			irnode.mesh = inner_ring
			irnode.position = Vector3(0.18, 0, 0)
			irnode.rotation_degrees = Vector3(0, 90, 0)
			irnode.material_override = get_mat(Color(0.84, 0.86, 0.88), 0.3, 0.8)
			root.add_child(irnode)
			var hub := CylinderMesh.new()
			hub.top_radius = 0.13
			hub.bottom_radius = 0.17
			hub.height = 0.36
			var hnode := MeshInstance3D.new()
			hnode.mesh = hub
			hnode.rotation_degrees = Vector3(0, 0, 90)
			hnode.material_override = get_mat(c1, 0.42, 0.45)
			root.add_child(hnode)
			var stand := BoxMesh.new()
			stand.size = Vector3(0.32, 0.08, 0.24)
			var st_node := MeshInstance3D.new()
			st_node.mesh = stand
			st_node.position = Vector3(-0.04, -sx * 0.46, 0)
			st_node.material_override = get_mat(c1.darkened(0.25), 0.5, 0.5)
			root.add_child(st_node)
			var blades := Node3D.new()
			blades.name = "FanBlades"
			blades.position = Vector3(0.14, 0, 0)
			for i in range(3):
				var b := BoxMesh.new()
				b.size = Vector3(0.04, sx * 0.38, 0.15)
				var bnode := MeshInstance3D.new()
				bnode.mesh = b
				bnode.rotation_degrees = Vector3(float(i) * 120.0, 24.0, 0.0)
				bnode.material_override = get_mat(Color(0.90, 0.66, 0.22), 0.28, 0.72)
				blades.add_child(bnode)
			var nose := SphereMesh.new()
			nose.radius = 0.08
			nose.height = 0.16
			var nose_node := MeshInstance3D.new()
			nose_node.mesh = nose
			nose_node.material_override = get_mat(Color(0.95, 0.78, 0.24), 0.2, 0.85)
			blades.add_child(nose_node)
			root.add_child(blades)

		"hinge":
			var cyl := CylinderMesh.new()
			cyl.top_radius = 0.17
			cyl.bottom_radius = 0.17
			cyl.height = 0.28
			cyl.radial_segments = 12
			var hnode := MeshInstance3D.new()
			hnode.mesh = cyl
			hnode.rotation_degrees = Vector3(90, 0, 0)
			hnode.material_override = get_mat(c1, 0.28, 0.85)
			root.add_child(hnode)
			var pin := CylinderMesh.new()
			pin.top_radius = 0.07
			pin.bottom_radius = 0.07
			pin.height = 0.36
			var pnode := MeshInstance3D.new()
			pnode.mesh = pin
			pnode.rotation_degrees = Vector3(90, 0, 0)
			pnode.material_override = get_mat(c2, 0.35, 0.9)
			root.add_child(pnode)

		"pulley":
			var wheel := TorusMesh.new()
			wheel.inner_radius = 0.22
			wheel.outer_radius = 0.34
			wheel.rings = 16
			wheel.ring_segments = 8
			var wnode := MeshInstance3D.new()
			wnode.mesh = wheel
			wnode.rotation_degrees = Vector3(90, 0, 0)
			wnode.material_override = get_mat(c2, 0.32, 0.75)
			root.add_child(wnode)
			var strap := BoxMesh.new()
			strap.size = Vector3(0.16, 0.74, 0.26)
			var snode := MeshInstance3D.new()
			snode.mesh = strap
			snode.material_override = get_mat(c1, 0.65, 0.2)
			root.add_child(snode)

		"bucket":
			# U-shaped bucket (bottom + left wall + right wall) matching compound collider
			var mat := get_mat(c1, 0.45, 0.05)
			var rim_mat := get_mat(c2, 0.4, 0.2)
			var bottom := BoxMesh.new()
			bottom.size = Vector3(0.84, 0.12, 0.64)
			var bnode := MeshInstance3D.new()
			bnode.mesh = bottom
			bnode.position = Vector3(0, -0.32, 0)
			bnode.material_override = mat
			root.add_child(bnode)
			for side in [-1.0, 1.0]:
				var wall := BoxMesh.new()
				wall.size = Vector3(0.11, 0.70, 0.64)
				var wnode := MeshInstance3D.new()
				wnode.mesh = wall
				wnode.position = Vector3(side * 0.40, 0.0, 0.0)
				wnode.rotation_degrees = Vector3(0, 0, -side * 7.0)
				wnode.material_override = mat
				root.add_child(wnode)
			var rim := BoxMesh.new()
			rim.size = Vector3(0.96, 0.08, 0.68)
			var rnode := MeshInstance3D.new()
			rnode.mesh = rim
			rnode.position = Vector3(0, 0.34, 0)
			rnode.material_override = rim_mat
			root.add_child(rnode)

		"umbrella":
			var dome := SphereMesh.new()
			dome.radius = 0.78
			dome.height = 0.75
			dome.is_hemisphere = true
			dome.radial_segments = 16
			dome.rings = 8
			var dnode := MeshInstance3D.new()
			dnode.mesh = dome
			dnode.position = Vector3(0, 0.05, 0)
			dnode.material_override = get_mat(c1, 0.48, 0.02)
			root.add_child(dnode)
			# Festive saffron stripe rib across canopy
			var stripe := TorusMesh.new()
			stripe.inner_radius = 0.68
			stripe.outer_radius = 0.79
			stripe.rings = 16
			stripe.ring_segments = 6
			var str_node := MeshInstance3D.new()
			str_node.mesh = stripe
			str_node.position = Vector3(0, 0.07, 0)
			str_node.material_override = get_mat(Color(0.98, 0.78, 0.16), 0.45, 0.0)
			root.add_child(str_node)
			var stick := CylinderMesh.new()
			stick.top_radius = 0.04
			stick.bottom_radius = 0.04
			stick.height = 0.74
			var snode := MeshInstance3D.new()
			snode.mesh = stick
			snode.position = Vector3(0, -0.08, 0)
			snode.material_override = get_mat(c2, 0.55, 0.1)
			root.add_child(snode)
			var hook := BoxMesh.new()
			hook.size = Vector3(0.16, 0.07, 0.07)
			var hk_node := MeshInstance3D.new()
			hk_node.mesh = hook
			hk_node.position = Vector3(0.06, -0.45, 0)
			hk_node.material_override = get_mat(Color(0.45, 0.24, 0.10), 0.7, 0.0)
			root.add_child(hk_node)

		"balloon":
			var sph := SphereMesh.new()
			sph.radius = 0.44
			sph.height = 0.96
			sph.radial_segments = 16
			sph.rings = 10
			var bnode := MeshInstance3D.new()
			bnode.mesh = sph
			bnode.position = Vector3(0, 0.06, 0)
			bnode.material_override = get_mat(c1, 0.14, 0.12, 0.94, 0.10)
			root.add_child(bnode)
			var knot := BoxMesh.new()
			knot.size = Vector3(0.10, 0.10, 0.10)
			var knode := MeshInstance3D.new()
			knode.mesh = knot
			knode.position = Vector3(0, -0.44, 0)
			knode.material_override = get_mat(c2, 0.4, 0.0)
			root.add_child(knode)
			var tail := CylinderMesh.new()
			tail.top_radius = 0.015
			tail.bottom_radius = 0.015
			tail.height = 0.34
			var tlnode := MeshInstance3D.new()
			tlnode.mesh = tail
			tlnode.position = Vector3(0, -0.62, 0)
			tlnode.material_override = get_mat(Color(0.96, 0.94, 0.88), 0.6, 0.0)
			root.add_child(tlnode)

		"slipper":
			# Classic blue/white rubber hawai chappal silhouette
			var sole := BoxMesh.new()
			sole.size = Vector3(sx, sy * 0.65, sz_depth)
			var snode := MeshInstance3D.new()
			snode.mesh = sole
			snode.position = Vector3(0, -sy * 0.12, 0)
			snode.material_override = get_mat(Color(0.96, 0.96, 0.94), 0.80, 0.0)
			root.add_child(snode)
			var top_layer := BoxMesh.new()
			top_layer.size = Vector3(sx * 0.98, sy * 0.35, sz_depth * 0.98)
			var tlnode := MeshInstance3D.new()
			tlnode.mesh = top_layer
			tlnode.position = Vector3(0, sy * 0.22, 0)
			tlnode.material_override = get_mat(Color(0.12, 0.48, 0.86), 0.72, 0.0)
			root.add_child(tlnode)
			var strap_l := BoxMesh.new()
			strap_l.size = Vector3(sx * 0.56, sy * 0.52, sz_depth * 0.22)
			var sln := MeshInstance3D.new()
			sln.mesh = strap_l
			sln.position = Vector3(0.05, sy * 0.48, sz_depth * 0.20)
			sln.rotation_degrees = Vector3(0, 18, 0)
			sln.material_override = get_mat(Color(0.10, 0.38, 0.78), 0.65, 0.0)
			root.add_child(sln)
			var sln2 := MeshInstance3D.new()
			sln2.mesh = strap_l
			sln2.position = Vector3(0.05, sy * 0.48, -sz_depth * 0.20)
			sln2.rotation_degrees = Vector3(0, -18, 0)
			sln2.material_override = get_mat(Color(0.10, 0.38, 0.78), 0.65, 0.0)
			root.add_child(sln2)

	return root


static func build_payload_visual(kind: String) -> Node3D:
	var root := Node3D.new()
	root.name = "Payload_" + kind
	match kind:
		"mango":
			var m := SphereMesh.new()
			m.radius = 0.30
			m.height = 0.68
			var body := MeshInstance3D.new()
			body.mesh = m
			body.rotation_degrees = Vector3(0, 0, -25)
			body.material_override = get_mat(Color(1.0, 0.72, 0.12), 0.32, 0.04)
			root.add_child(body)
			# Blush cheek
			var blush := SphereMesh.new()
			blush.radius = 0.22
			blush.height = 0.40
			var blnode := MeshInstance3D.new()
			blnode.mesh = blush
			blnode.position = Vector3(0.08, 0.06, 0.08)
			blnode.rotation_degrees = Vector3(0, 0, -25)
			blnode.material_override = get_mat(Color(0.94, 0.38, 0.14), 0.38, 0.02)
			root.add_child(blnode)
			var leaf := BoxMesh.new()
			leaf.size = Vector3(0.24, 0.06, 0.12)
			var lnode := MeshInstance3D.new()
			lnode.mesh = leaf
			lnode.position = Vector3(0.11, 0.31, 0.0)
			lnode.rotation_degrees = Vector3(0, 0, 28)
			lnode.material_override = get_mat(Color(0.18, 0.66, 0.26), 0.45, 0.0)
			root.add_child(lnode)
		"egg":
			var e := SphereMesh.new()
			e.radius = 0.28
			e.height = 0.66
			var enode := MeshInstance3D.new()
			enode.mesh = e
			enode.material_override = get_mat(Color(0.98, 0.94, 0.86), 0.32, 0.02)
			root.add_child(enode)
			var band := CylinderMesh.new()
			band.top_radius = 0.285
			band.bottom_radius = 0.285
			band.height = 0.07
			var bnode := MeshInstance3D.new()
			bnode.mesh = band
			bnode.material_override = get_mat(Color(0.86, 0.32, 0.22), 0.5, 0.0)
			root.add_child(bnode)
		"parcel":
			var p := BoxMesh.new()
			p.size = Vector3(0.64, 0.52, 0.52)
			var pnode := MeshInstance3D.new()
			pnode.mesh = p
			pnode.material_override = get_mat(Color(0.78, 0.57, 0.33), 0.78, 0.0)
			root.add_child(pnode)
			var ribbon := BoxMesh.new()
			ribbon.size = Vector3(0.66, 0.09, 0.54)
			var rnode := MeshInstance3D.new()
			rnode.mesh = ribbon
			rnode.material_override = get_mat(Color(0.86, 0.22, 0.18), 0.45, 0.0)
			root.add_child(rnode)
			var vtie := BoxMesh.new()
			vtie.size = Vector3(0.10, 0.54, 0.54)
			var vnode := MeshInstance3D.new()
			vnode.mesh = vtie
			vnode.material_override = get_mat(Color(0.94, 0.86, 0.66), 0.65, 0.0)
			root.add_child(vnode)
			var stamp := BoxMesh.new()
			stamp.size = Vector3(0.14, 0.14, 0.02)
			var stnode := MeshInstance3D.new()
			stnode.mesh = stamp
			stnode.position = Vector3(0.19, 0.14, 0.27)
			stnode.material_override = get_mat(Color(0.98, 0.74, 0.16), 0.4, 0.0)
			root.add_child(stnode)
		"heavy_crate":
			var c := BoxMesh.new()
			c.size = Vector3(0.76, 0.76, 0.76)
			var cnode := MeshInstance3D.new()
			cnode.mesh = c
			cnode.material_override = get_mat(Color(0.42, 0.34, 0.28), 0.65, 0.35)
			root.add_child(cnode)
			var band := BoxMesh.new()
			band.size = Vector3(0.80, 0.14, 0.80)
			var bnode := MeshInstance3D.new()
			bnode.mesh = band
			bnode.material_override = get_mat(Color(0.84, 0.66, 0.24), 0.35, 0.8)
			root.add_child(bnode)
		"water_drop":
			var d := SphereMesh.new()
			d.radius = 0.21
			d.height = 0.44
			var dnode := MeshInstance3D.new()
			dnode.mesh = d
			dnode.material_override = get_mat(Color(0.18, 0.74, 0.96), 0.12, 0.05, 0.88)
			root.add_child(dnode)
	return root
