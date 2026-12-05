class_name JugaadTheme
extends RefCounted

const COL_BG_DARK := Color(0.10, 0.12, 0.21, 0.96)
const COL_PANEL := Color(0.14, 0.18, 0.30, 0.95)
const COL_CARD := Color(0.18, 0.23, 0.38, 0.96)
const COL_SAFFRON := Color(0.96, 0.60, 0.14, 1.0)
const COL_MANGO := Color(1.00, 0.78, 0.22, 1.0)
const COL_TERRACOTTA := Color(0.82, 0.35, 0.21, 1.0)
const COL_NEEM := Color(0.18, 0.64, 0.42, 1.0)
const COL_CREAM := Color(0.99, 0.96, 0.89, 1.0)
const COL_MUTED := Color(0.76, 0.80, 0.88, 1.0)

const WORKSHOP_THEMES: Dictionary = {
	"rooftop_sunset": {
		"name": "Terracotta Rooftop",
		"sky_top": Color(0.24, 0.44, 0.72),
		"sky_horizon": Color(0.95, 0.64, 0.42),
		"floor_color": Color(0.76, 0.36, 0.24),
		"accent": Color(0.96, 0.74, 0.22),
		"unlocked_by_default": true,
		"unlock_req": 0
	},
	"village_ghat": {
		"name": "River Ghat Courtyard",
		"sky_top": Color(0.18, 0.56, 0.78),
		"sky_horizon": Color(0.84, 0.90, 0.82),
		"floor_color": Color(0.68, 0.56, 0.40),
		"accent": Color(0.18, 0.66, 0.58),
		"unlocked_by_default": false,
		"unlock_req": 5
	},
	"science_fair": {
		"name": "School Science Fair",
		"sky_top": Color(0.16, 0.28, 0.50),
		"sky_horizon": Color(0.68, 0.78, 0.92),
		"floor_color": Color(0.54, 0.38, 0.24),
		"accent": Color(0.92, 0.32, 0.26),
		"unlocked_by_default": false,
		"unlock_req": 12
	},
	"monsoon_garage": {
		"name": "Monsoon Brass Bench",
		"sky_top": Color(0.14, 0.20, 0.30),
		"sky_horizon": Color(0.40, 0.50, 0.60),
		"floor_color": Color(0.32, 0.36, 0.42),
		"accent": Color(0.95, 0.72, 0.20),
		"unlocked_by_default": false,
		"unlock_req": 20
	}
}


static func build_theme(ui_scale: float = 1.0) -> Theme:
	var th := Theme.new()
	var base_font := int(round(20.0 * clampf(ui_scale, 0.85, 1.35)))
	th.default_font_size = base_font

	var btn_normal := _flat_box(Color(0.18, 0.24, 0.40, 0.98), COL_SAFFRON, 2, 14, 16, 10, 5)
	btn_normal.border_width_bottom = 4
	var btn_hover := _flat_box(Color(0.24, 0.32, 0.52, 1.0), COL_MANGO, 2, 14, 16, 10, 6)
	btn_hover.border_width_bottom = 4
	var btn_pressed := _flat_box(COL_TERRACOTTA, COL_CREAM, 2, 14, 16, 10, 1)
	var btn_focus := _flat_box(Color(0.24, 0.32, 0.52, 1.0), COL_CREAM, 3, 14, 16, 10, 6)
	btn_focus.border_width_bottom = 4
	var btn_disabled := _flat_box(Color(0.14, 0.16, 0.22, 0.7), Color(0.3, 0.34, 0.4), 1, 14, 16, 10, 0)

	th.set_stylebox("normal", "Button", btn_normal)
	th.set_stylebox("hover", "Button", btn_hover)
	th.set_stylebox("pressed", "Button", btn_pressed)
	th.set_stylebox("focus", "Button", btn_focus)
	th.set_stylebox("disabled", "Button", btn_disabled)
	th.set_color("font_color", "Button", COL_CREAM)
	th.set_color("font_hover_color", "Button", COL_MANGO)
	th.set_color("font_focus_color", "Button", COL_MANGO)
	th.set_color("font_disabled_color", "Button", Color(0.55, 0.58, 0.64))

	var panel_box := _flat_box(Color(0.10, 0.13, 0.23, 0.90), Color(0.96, 0.68, 0.24, 0.65), 2, 18, 20, 16, 12)
	th.set_stylebox("panel", "PanelContainer", panel_box)
	th.set_stylebox("panel", "Panel", panel_box)

	var line_normal := _flat_box(Color(0.09, 0.11, 0.19, 1.0), Color(0.45, 0.55, 0.75), 1, 8, 12, 8)
	var line_focus := _flat_box(Color(0.11, 0.14, 0.24, 1.0), COL_MANGO, 2, 8, 12, 8)
	th.set_stylebox("normal", "LineEdit", line_normal)
	th.set_stylebox("focus", "LineEdit", line_focus)
	th.set_color("font_color", "LineEdit", COL_CREAM)

	th.set_color("font_color", "Label", COL_CREAM)
	return th


static func _flat_box(bg: Color, border: Color, bw: int, rad: int, px: int, py: int, shadow_px: int = 0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(rad)
	sb.content_margin_left = px
	sb.content_margin_right = px
	sb.content_margin_top = py
	sb.content_margin_bottom = py
	if shadow_px > 0:
		sb.shadow_color = Color(0.03, 0.04, 0.10, 0.42)
		sb.shadow_size = shadow_px
		sb.shadow_offset = Vector2(0, 3)
	return sb
