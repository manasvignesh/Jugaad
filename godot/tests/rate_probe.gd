extends SceneTree


func _initialize() -> void:
	await process_frame
	var body := RigidBody3D.new()
	var cs := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 0.3
	cs.shape = sph
	body.add_child(cs)
	body.position = Vector3(0.0, 10.0, 0.0)
	root.add_child(body)

	for _i in range(Engine.physics_ticks_per_second * 2):
		await physics_frame
	print("RATE_PROBE y=%.6f" % body.position.y)
	body.queue_free()
	await process_frame
	quit(0)
