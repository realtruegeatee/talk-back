extends Control

## Speech bubble that follows a speaker's head on screen.

const Look = preload("res://ui_theme.gd")
const WIDTH := 330.0
const TAIL := 13.0

var panel := PanelContainer.new()
var name_label: Label
var text_label: Label
var text := ""
var actor: Node3D
var on_screen := false
var age := 0.0


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_preset(PRESET_TOP_LEFT)
	panel.mouse_filter = MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", Look.box(Look.WHITE, 11, Vector2(15, 9)))
	add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", -2)
	panel.add_child(column)
	name_label = Look.label("", 16, Look.GREEN, Look.STRONG, false)
	column.add_child(name_label)
	text_label = Look.label("", 20, Look.INK, Look.STRONG, false)
	column.add_child(text_label)
	visible = false


func show_line(speaker: String, line: String, who: Node3D) -> void:
	text = line
	actor = who
	age = 0.0
	name_label.text = speaker
	text_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	text_label.custom_minimum_size.x = 0.0
	text_label.text = line
	var natural := Look.STRONG.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
	if natural > WIDTH:
		text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		text_label.custom_minimum_size.x = minf(WIDTH, natural * 0.62 + 24.0)
	panel.reset_size()


## Called every frame by the game while somebody speaks.
func follow(camera: Camera3D, head: Vector3, delta: float) -> void:
	age += delta
	var distance := camera.global_position.distance_to(head)
	on_screen = not camera.is_position_behind(head) and distance < 26.0
	if on_screen:
		var view := get_viewport_rect().size
		var point := camera.unproject_position(head)
		on_screen = Rect2(-60, -80, view.x + 120, view.y + 60).has_point(point)
		var grow := clampf(1.08 - distance * 0.022, 0.72, 1.0) * lerpf(0.82, 1.0, ease(minf(age / 0.11, 1.0), 0.4))
		scale = Vector2.ONE * grow
		panel.reset_size()
		var size_now := panel.size * grow
		point.x = clampf(point.x, size_now.x * 0.5 + 12.0, view.x - size_now.x * 0.5 - 12.0)
		point.y = clampf(point.y, size_now.y + TAIL + 12.0, view.y - 90.0)
		position = point
		panel.position = Vector2(-panel.size.x * 0.5, -panel.size.y - TAIL)
	modulate.a = 1.0 if on_screen else 0.0
	queue_redraw()


func _draw() -> void:
	draw_colored_polygon(PackedVector2Array([Vector2(-10, -TAIL - 1), Vector2(10, -TAIL - 1), Vector2(-2, 0)]), Look.WHITE)
