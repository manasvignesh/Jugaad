class_name ObjectPool
extends RefCounted

var _available: Array[Node3D] = []
var _active: Array[Node3D] = []
var _factory: Callable
var _parent: Node3D
var _max_size: int


func _init(parent: Node3D, factory: Callable, prewarm_count: int = 0, max_size: int = 48) -> void:
	_parent = parent
	_factory = factory
	_max_size = max_size
	for _i in prewarm_count:
		var node: Node3D = _factory.call()
		node.visible = false
		node.set_physics_process(false)
		_parent.add_child(node)
		_available.append(node)


func acquire() -> Node3D:
	var node: Node3D = null
	if not _available.is_empty():
		node = _available.pop_back()
	elif _active.size() < _max_size:
		node = _factory.call()
		_parent.add_child(node)
	else:
		# Recycle oldest active node to enforce strict mobile body/mesh ceiling
		node = _active.pop_front()
	node.visible = true
	node.set_physics_process(true)
	_active.append(node)
	return node


func release(node: Node3D) -> void:
	if not is_instance_valid(node):
		return
	_active.erase(node)
	node.visible = false
	node.set_physics_process(false)
	if node is RigidBody3D:
		var rb := node as RigidBody3D
		rb.freeze = true
		rb.linear_velocity = Vector3.ZERO
		rb.angular_velocity = Vector3.ZERO
	_available.append(node)


func release_all() -> void:
	var copy := _active.duplicate()
	for node in copy:
		release(node)
