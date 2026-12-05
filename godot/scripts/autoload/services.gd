class_name Services
extends RefCounted


static func _root_node(node_name: String) -> Node:
	var ml := Engine.get_main_loop()
	if ml is SceneTree:
		return (ml as SceneTree).root.get_node_or_null(node_name)
	return null


static func game_state() -> Node:
	return _root_node("GameState")


static func save_manager() -> Node:
	return _root_node("SaveManager")


static func audio() -> Node:
	return _root_node("AudioManager")


static func mobile() -> Node:
	return _root_node("MobilePlatform")


static func api() -> Node:
	return _root_node("ApiClient")
