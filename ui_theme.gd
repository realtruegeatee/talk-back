extends RefCounted

## Look of the interface: American street signs. Barlow is itself drawn after
## Californian road signs and number plates.

const GREEN := Color("0f5c3d")
const GREEN_DARK := Color("0a3d2a")
const WHITE := Color("f6f7f2")
const AMBER := Color("f3ad22")
const RED := Color("d9372c")
const BLUE := Color("3a6be0")
const INK := Color("13201b")
const SHADE := Color(0.03, 0.07, 0.055, 0.66)

const TEXT := preload("res://assets/fonts/barlow-500.ttf")
const STRONG := preload("res://assets/fonts/barlow-600.ttf")
const SIGN := preload("res://assets/fonts/barlow-condensed-600.ttf")
const TITLE := preload("res://assets/fonts/barlow-condensed-700.ttf")

static var cached: Theme


static func box(color: Color, radius: int = 5, margin: Vector2 = Vector2(14, 8), border: int = 0, border_color: Color = WHITE) -> StyleBoxFlat:
	var result := StyleBoxFlat.new()
	result.bg_color = color
	result.set_corner_radius_all(radius)
	result.content_margin_left = margin.x
	result.content_margin_right = margin.x
	result.content_margin_top = margin.y
	result.content_margin_bottom = margin.y
	result.set_border_width_all(border)
	result.border_color = border_color
	result.anti_aliasing_size = 0.6
	return result


## Reflective sign: green plate, white line set in from the edge.
static func blade(margin: Vector2, inset: float = 4.0) -> StyleBoxFlat:
	var result := box(GREEN, 7, margin, 3)
	result.expand_margin_left = inset
	result.expand_margin_right = inset
	result.shadow_color = GREEN_DARK
	result.shadow_size = 4
	return result


static func label(text: String, size: int, color: Color = WHITE, font: Font = STRONG, shadow: bool = true) -> Label:
	var result := Label.new()
	result.text = text
	result.add_theme_font_override("font", font)
	result.add_theme_font_size_override("font_size", size)
	result.add_theme_color_override("font_color", color)
	if shadow:
		result.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
		result.add_theme_constant_override("shadow_offset_x", 0)
		result.add_theme_constant_override("shadow_offset_y", 1)
		result.add_theme_constant_override("shadow_outline_size", 5)
	return result


static func theme() -> Theme:
	if cached:
		return cached
	var result := Theme.new()
	result.default_font = TEXT
	result.default_font_size = 19
	result.set_color("font_color", "Label", WHITE)
	for type in ["Button", "OptionButton", "CheckButton"]:
		result.set_font("font", type, STRONG)
		result.set_font_size("font_size", type, 19)
		result.set_color("font_color", type, WHITE)
		result.set_color("font_hover_color", type, WHITE)
		result.set_color("font_focus_color", type, WHITE)
		result.set_color("font_pressed_color", type, AMBER)
		result.set_color("font_hover_pressed_color", type, WHITE)
	for type in ["Button", "OptionButton"]:
		result.set_stylebox("normal", type, box(Color(1, 1, 1, 0.09), 5, Vector2(14, 7)))
		result.set_stylebox("hover", type, box(Color(1, 1, 1, 0.18), 5, Vector2(14, 7)))
		result.set_stylebox("pressed", type, box(GREEN, 5, Vector2(14, 7)))
	for type in ["Button", "OptionButton", "CheckButton", "HSlider"]:
		var focus := box(Color.TRANSPARENT, 6, Vector2(14, 7), 2, AMBER)
		focus.draw_center = false
		result.set_stylebox("focus", type, focus)
	for state in ["normal", "hover", "pressed", "hover_pressed"]:
		result.set_stylebox(state, "CheckButton", box(Color.TRANSPARENT, 5, Vector2(4, 4)))
	result.set_stylebox("panel", "PopupMenu", box(Color("1b2a24"), 5, Vector2(6, 6), 1, Color(1, 1, 1, 0.25)))
	result.set_stylebox("hover", "PopupMenu", box(GREEN, 4, Vector2(6, 4)))
	result.set_font("font", "PopupMenu", TEXT)
	result.set_font_size("font_size", "PopupMenu", 19)
	result.set_constant("v_separation", "PopupMenu", 8)
	var groove := box(Color(1, 1, 1, 0.2), 3, Vector2(0, 3))
	result.set_stylebox("slider", "HSlider", groove)
	result.set_stylebox("grabber_area", "HSlider", box(WHITE, 3, Vector2(0, 3)))
	result.set_stylebox("grabber_area_highlight", "HSlider", box(AMBER, 3, Vector2(0, 3)))
	var scroll := box(Color(1, 1, 1, 0.3), 3, Vector2(3, 3))
	result.set_stylebox("grabber", "VScrollBar", scroll)
	result.set_stylebox("grabber_highlight", "VScrollBar", scroll)
	result.set_stylebox("grabber_pressed", "VScrollBar", scroll)
	result.set_stylebox("scroll", "VScrollBar", box(Color.TRANSPARENT, 3, Vector2(3, 3)))
	for state in ["checked", "unchecked"]:
		result.set_icon(state, "CheckButton", _switch(state == "checked"))
	cached = result
	return result


static func _switch(on: bool) -> Texture2D:
	var image := Image.new()
	var plate := "#" + (GREEN.lightened(0.18) if on else Color(0.36, 0.41, 0.39)).to_html(false)
	image.load_svg_from_string('<svg xmlns="http://www.w3.org/2000/svg" width="52" height="28"><rect x="1" y="1" width="50" height="26" rx="13" fill="%s" stroke="#f6f7f2" stroke-width="2"/><circle cx="%d" cy="14" r="8" fill="#f6f7f2"/></svg>' % [plate, 38 if on else 14])
	return ImageTexture.create_from_image(image)
