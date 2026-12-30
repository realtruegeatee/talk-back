extends Control

## Street map turned with the camera: parks, plazas, traffic, trouble.

const Look = preload("res://ui_theme.gd")
const BLOCK := 64.0
const REACH := 62.0 # metres from the centre to the edge

var game: Node3D
var age := 0.0


func _ready() -> void:
	clip_contents = true
	mouse_filter = MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	age += delta
	if age > 0.05 and is_visible_in_tree():
		age = 0.0
		queue_redraw()


func _draw() -> void:
	if not is_instance_valid(game) or not is_instance_valid(game.player) or not is_instance_valid(game.city):
		return
	var half := size * 0.5
	var zoom := half.x / REACH
	var player: Vector3 = game.player.global_position
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.21, 0.27, 0.25, 0.94))
	draw_set_transform(half, game.player.pivot.global_rotation.y, Vector2.ONE * zoom)
	var here := Vector2(player.x, player.z)
	var first := (here / BLOCK).round()
	var road := Color(0.86, 0.88, 0.84)
	for x in range(-2, 3):
		for z in range(-2, 3):
			var center := (first + Vector2(x, z)) * BLOCK - here
			var key := Vector2i(first) + Vector2i(x, z) + Vector2i(roundi(game.city.origin.x / BLOCK), roundi(game.city.origin.z / BLOCK))
			for block in game.city.plans.get(key, {}).get("blocks", []):
				if block.kind != "houses":
					var corner := center + Vector2(minf(block.sx * 8.0, block.sx * 32.0), minf(block.sz * 8.0, block.sz * 32.0))
					draw_rect(Rect2(corner, Vector2(24, 24)), Color(0.27, 0.52, 0.30) if block.kind == "park" else Color(0.55, 0.49, 0.38))
			draw_rect(Rect2(center.x - 32.0, center.y - 4.0, 64.0, 8.0), road)
			draw_rect(Rect2(center.x - 4.0, center.y - 32.0, 8.0, 64.0), road)
	if is_instance_valid(game.traffic):
		for car in game.traffic.cars:
			var spot := Vector2(car.position.x, car.position.z) - here
			draw_circle(spot, 2.6 if car.police else 1.7, Look.BLUE if car.police else Color(0.42, 0.46, 0.44))
	for npc in game.pedestrians:
		if is_instance_valid(npc) and npc.fighting and not npc.knocked_out:
			_dot(npc.global_position, player, Look.RED)
	for officer in game.police.officers:
		if is_instance_valid(officer) and not officer.knocked_out:
			_dot(officer.global_position, player, Look.BLUE)
	draw_set_transform(half, 0.0, Vector2.ONE)
	draw_colored_polygon(PackedVector2Array([Vector2(0, -10), Vector2(7.5, 8), Vector2(0, 4), Vector2(-7.5, 8)]), Look.INK)
	draw_colored_polygon(PackedVector2Array([Vector2(0, -7), Vector2(5, 5.5), Vector2(0, 2.4), Vector2(-5, 5.5)]), Look.AMBER)
	# North stays readable at the rim.
	var north: Vector2 = Vector2.UP.rotated(game.player.pivot.global_rotation.y)
	var rim := north * (minf(half.x / maxf(absf(north.x), 0.001), half.y / maxf(absf(north.y), 0.001)) - 13.0)
	draw_circle(rim, 9.0, Look.INK)
	draw_string(Look.TITLE, rim + Vector2(-4.5, 5), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Look.WHITE)


func _dot(at: Vector3, player: Vector3, color: Color) -> void:
	var spot := Vector2(at.x - player.x, at.z - player.z)
	if spot.length() < REACH * 1.4:
		draw_circle(spot, 3.0, Look.WHITE)
		draw_circle(spot, 2.3, color)
