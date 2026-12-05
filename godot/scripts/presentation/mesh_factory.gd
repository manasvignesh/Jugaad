class_name MeshFactory
extends RefCounted

static var _mat_cache: Dictionary = {}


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
			plank.material_override = get_mat(c1, 0.78, 0.0)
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
			body_m.height = sx * 0.74
			body_m.radial_segments = 12
			var bnode := MeshInstance3D.new()
			bnode.mesh = body_m
			bnode.position = Vector3(-0.06, 0, 0)
			bnode.rotation_degrees = Vector3(0, 0, 90)
			bnode.material_override = get_mat(c1, 0.22, 0.05, 0.85)
			root.add_child(bnode)
			var cap_m := CylinderMesh.new()
			cap_m.top_radius = sy * 0.22
			cap_m.bottom_radius = sy * 0.25
			cap_m.height = 0.16
			cap_m.radial_segments = 10
			var cnode := MeshInstance3D.new()
			cnode.mesh = cap_m
			cnode.position = Vector3(sx * 0.38, 0, 0)
			cnode.rotation_degrees = Vector3(0, 0, 90)
			cnode.material_override = get_mat(c2, 0.4, 0.0)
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
			ring.inner_radius = sx * 0.40
			ring.outer_radius = sx * 0.50
			ring.rings = 16
			ring.ring_segments = 8
			var rnode := MeshInstance3D.new()
			rnode.mesh = ring
			rnode.rotation_degrees = Vector3(0, 0, 90)
			rnode.rotation_degrees = Vector3(0, 90, 0)
			rnode.material_override = get_mat(c1, 0.4, 0.5)
			root.add_child(rnode)
			var hub := CylinderMesh.new()
			hub.top_radius = 0.14
			hub.bottom_radius = 0.16
			hub.height = 0.36
			var hnode := MeshInstance3D.new()
			hnode.mesh = hub
			hnode.rotation_degrees = Vector3(0, 0, 90)
			hnode.material_override = get_mat(c1, 0.45, 0.4)
			root.add_child(hnode)
			var blades := Node3D.new()
			blades.name = "FanBlades"
			blades.position = Vector3(0.14, 0, 0)
			for i in range(3):
				var b := BoxMesh.new()
				b.size = Vector3(0.04, sx * 0.38, 0.14)
				var bnode := MeshInstance3D.new()
				bnode.mesh = b
				bnode.rotation_degrees = Vector3(float(i) * 120.0, 22.0, 0.0)
				bnode.material_override = get_mat(c2, 0.35, 0.3)
				blades.add_child(bnode)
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
			dome.radial_segments = 12
			dome.rings = 6
			var dnode := MeshInstance3D.new()
			dnode.mesh = dome
			dnode.position = Vector3(0, 0.05, 0)
			dnode.material_override = get_mat(c1, 0.55, 0.0)
			root.add_child(dnode)
			var stick := CylinderMesh.new()
			stick.top_radius = 0.04
			stick.bottom_radius = 0.04
			stick.height = 0.70
			var snode := MeshInstance3D.new()
			snode.mesh = stick
			snode.position = Vector3(0, -0.10, 0)
			snode.material_override = get_mat(c2, 0.6, 0.1)
			root.add_child(snode)

		"balloon":
			var sph := SphereMesh.new()
			sph.radius = 0.44
			sph.height = 0.96
			sph.radial_segments = 14
			sph.rings = 8
			var bnode := MeshInstance3D.new()
			bnode.mesh = sph
			bnode.position = Vector3(0, 0.06, 0)
			bnode.material_override = get_mat(c1, 0.18, 0.05)
			root.add_child(bnode)
			var knot := BoxMesh.new()
			knot.size = Vector3(0.10, 0.10, 0.10)
			var knode := MeshInstance3D.new()
			knode.mesh = knot
			knode.position = Vector3(0, -0.44, 0)
			knode.material_override = get_mat(c2, 0.4, 0.0)
			root.add_child(knode)

		"slipper":
			var sole := BoxMesh.new()
			sole.size = Vector3(sx, sy * 0.75, sz_depth)
			var snode := MeshInstance3D.new()
			snode.mesh = sole
			snode.material_override = get_mat(c1, 0.85, 0.0)
			root.add_child(snode)
			var strap := BoxMesh.new()
			strap.size = Vector3(sx * 0.55, sy * 0.6, sz_depth * 0.8)
			var stnode := MeshInstance3D.new()
			stnode.mesh = strap
			stnode.position = Vector3(0.06, sy * 0.45, 0)
			stnode.material_override = get_mat(c2, 0.75, 0.0)
			root.add_child(stnode)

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
			body.material_override = get_mat(Color(1.0, 0.74, 0.14), 0.35, 0.05)
			root.add_child(body)
			var leaf := BoxMesh.new()
			leaf.size = Vector3(0.22, 0.06, 0.12)
			var lnode := MeshInstance3D.new()
			lnode.mesh = leaf
			lnode.position = Vector3(0.10, 0.30, 0.0)
			lnode.rotation_degrees = Vector3(0, 0, 28)
			lnode.material_override = get_mat(Color(0.20, 0.68, 0.28), 0.5, 0.0)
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
			pnode.material_override = get_mat(Color(0.76, 0.55, 0.32), 0.8, 0.0)
			root.add_child(pnode)
			var ribbon := BoxMesh.new()
			ribbon.size = Vector3(0.66, 0.10, 0.54)
			var rnode := MeshInstance3D.new()
			rnode.mesh = ribbon
			rnode.material_override = get_mat(Color(0.85, 0.22, 0.20), 0.45, 0.0)
			root.add_child(rnode)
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
