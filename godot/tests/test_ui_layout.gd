extends SceneTree

const SIZES: Array[Vector2i] = [
	Vector2i(1920, 1080),
	Vector2i(1280, 720),
	Vector2i(1536, 648),
	Vector2i(2560, 1080)
]

const SCREENS: Array[String] = [
	"splash",
	"tutorial",
	"main_menu",
	"challenge_select",
	"sandbox",
	"rankings",
	"profile",
	"settings",
	"accessibility",
	"privacy",
	"credits"
]


func _initialize() -> void:
	await process_frame
	var failed := 0
	var checked := 0
	var main_packed := load("res://scenes/main.tscn") as PackedScene
	var gs: Node = root.get_node("GameState")

	for size in SIZES:
		var vp := SubViewport.new()
		vp.size = size
		root.add_child(vp)
		var main_inst := main_packed.instantiate()
		vp.add_child(main_inst)
		await process_frame
		await process_frame

		var ui_root: Control = main_inst.get_node("UILayer/UIRoot")
		for scr in SCREENS:
			gs.navigate_to(scr)
			await process_frame
			await process_frame
			var screen := Rect2(Vector2.ZERO, Vector2(size)).grow(2.0)
			for node in ui_root.find_children("*", "Control", true, false):
				var c := node as Control
				if not c.is_visible_in_tree():
					continue
				if _is_inside_scroll(c):
					continue
				if c is Button or c is Label or c is LineEdit or c is ProgressBar:
					if not screen.encloses(c.get_global_rect()):
						failed += 1
						push_error("OFFSCREEN %s/%s at %s: %s" % [scr, c.name, size, c.get_global_rect()])
			if vp.gui_get_focus_owner() == null:
				failed += 1
				push_error("NO_FOCUS on %s at %s" % [scr, size])
			checked += 1

		# Also verify workspace HUD layout
		var chal := ChallengeRegistry.get_by_id("tut_01_mango_ramp")
		gs.start_challenge(chal, "campaign")
		await process_frame
		await process_frame
		var screen_ws := Rect2(Vector2.ZERO, Vector2(size)).grow(2.0)
		for node in ui_root.find_children("*", "Control", true, false):
			var c := node as Control
			if not c.is_visible_in_tree() or _is_inside_scroll(c):
				continue
			if c is Button or c is Label:
				if not screen_ws.encloses(c.get_global_rect()):
					failed += 1
					push_error("OFFSCREEN workspace/%s at %s: %s" % [c.name, size, c.get_global_rect()])
		if vp.gui_get_focus_owner() == null:
			failed += 1
			push_error("NO_FOCUS on workspace at %s" % size)
		checked += 1

		vp.free()

	print("UI_LAYOUT_RESULTS screens_checked=%d failed=%d" % [checked, failed])
	quit(1 if failed > 0 else 0)


func _is_inside_scroll(c: Control) -> bool:
	var p := c.get_parent()
	while p != null:
		if p is ScrollContainer:
			return true
		p = p.get_parent()
	return false
