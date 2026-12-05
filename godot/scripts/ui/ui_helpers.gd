class_name UiHelpers
extends RefCounted


static func make_root_control(cname: String) -> Control:
	var root := Control.new()
	root.name = cname
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	return root


static func make_backdrop(parent: Control, color: Color = Color(0.08, 0.10, 0.18, 0.90)) -> ColorRect:
	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = color
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(bg)
	return bg


static func make_safe_margin(parent: Control) -> MarginContainer:
	var mc := MarginContainer.new()
	mc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var m := {"left": 24, "top": 18, "right": 24, "bottom": 18}
	if Engine.get_main_loop() != null and Engine.get_main_loop().root.has_node("MobilePlatform"):
		m = Engine.get_main_loop().root.get_node("MobilePlatform").safe_margins
	mc.add_theme_constant_override("margin_left", maxi(20, int(m.get("left", 20))))
	mc.add_theme_constant_override("margin_top", maxi(16, int(m.get("top", 16))))
	mc.add_theme_constant_override("margin_right", maxi(20, int(m.get("right", 20))))
	mc.add_theme_constant_override("margin_bottom", maxi(16, int(m.get("bottom", 16))))
	parent.add_child(mc)
	return mc


static func make_button(text: String, min_size: Vector2 = Vector2(150, 52), accent_bg: Color = Color(0, 0, 0, 0)) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	b.focus_mode = Control.FOCUS_ALL
	if accent_bg.a > 0.01:
		var sb := JugaadTheme._flat_box(accent_bg, JugaadTheme.COL_CREAM, 2, 10, 14, 8)
		b.add_theme_stylebox_override("normal", sb)
	b.pressed.connect(func() -> void:
		if Engine.get_main_loop() != null and Engine.get_main_loop().root.has_node("AudioManager"):
			Engine.get_main_loop().root.get_node("AudioManager").play_sfx("ui_tap")
	)
	return b


static func make_header(parent_vbox: VBoxContainer, title_text: String, on_back: Callable) -> HBoxContainer:
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 14)
	var back_btn := make_button("← Back", Vector2(120, 48))
	back_btn.pressed.connect(on_back)
	hb.add_child(back_btn)

	var lbl := Label.new()
	lbl.text = title_text
	lbl.add_theme_font_size_override("font_size", 28)
	lbl.add_theme_color_override("font_color", JugaadTheme.COL_MANGO)
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(lbl)

	parent_vbox.add_child(hb)
	return hb


static func make_label(text: String, font_size: int = 19, color: Color = JugaadTheme.COL_CREAM, wrap: bool = true) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


static func focus_first_button(root: Control) -> void:
	for node in root.find_children("*", "Button", true, false):
		var b := node as Button
		if b.visible and not b.disabled and b.focus_mode != Control.FOCUS_NONE:
			b.grab_focus()
			return
