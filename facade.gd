extends RefCounted

## Builds one house front: storeys, recessed windows, shops, cornices, balconies.

const Mesher = preload("res://city_mesher.gd")
const UP := Vector3.UP

const STONE := 2
const PLASTER := 10
const SIGN := 16
const DOOR := 17
const SHUTTER := 18

var solid: Mesher
var glass: Mesher
var random := RandomNumberGenerator.new()


func _init(solid_buffer: Mesher, glass_buffer: Mesher) -> void:
	solid = solid_buffer
	glass = glass_buffer


## `front` = faces a street and gets shops and entrances.
func build(o: Vector3, u: Vector3, n: Vector3, width: float, house: Dictionary, front: bool, salt: int) -> void:
	random.seed = hash([house.seed, salt])
	var ground_floor: float = house.ground
	var storey: float = house.storey
	var top: float = ground_floor + storey * (house.floors - 1)
	var bays := maxi(1, roundi(width / house.bay))
	var bay := width / bays
	if front and house.shop:
		_shop_floor(o, u, n, width, ground_floor, house)
	else:
		_base_floor(o, u, n, bays, bay, ground_floor, house, front)
	for level in range(1, house.floors):
		var y := ground_floor + storey * (level - 1)
		for i in bays:
			_window_bay(o, u, n, i * bay, bay, y, storey, house, front, level)
	_crown(o, u, n, width, top, house, front)
	if front and house.style != "office":
		solid.ledge(o, u, n, 0.0, width, ground_floor - 0.22, ground_floor + 0.06, 0.12, STONE, house.trim)


func _window_bay(o: Vector3, u: Vector3, n: Vector3, x: float, bay: float, y: float, storey: float, house: Dictionary, front: bool, level: int) -> void:
	var w: float = minf(house.window.x, bay - 0.5)
	var h: float = house.window.y
	var sill: float = house.sill
	var layer: int = house.wall
	var tint: Color = house.tint
	var x0 := x + (bay - w) * 0.5
	var x1 := x0 + w
	var y0 := y + sill
	var y1 := y0 + h
	var streak := 0.93
	solid.wall(o, u, n, x, x0, y, y + storey, 0, layer, tint)
	solid.wall(o, u, n, x1, x + bay, y, y + storey, 0, layer, tint)
	solid.wall(o, u, n, x0, x1, y, y0, 0, layer, tint, streak)
	solid.wall(o, u, n, x0, x1, y1, y + storey, 0, layer, tint)
	_opening(o, u, n, x0, x1, y0, y1, house.recess, house.frame, house.trim if house.style != "brick" else tint * Color(0.9, 0.9, 0.9), 0.5 if house.style == "office" else 0.1, 1 if w < 1.7 else int(w / 0.95), house.style == "brick")
	if house.style in ["brick", "stucco"]:
		solid.ledge(o, u, n, x0 - 0.09, x1 + 0.09, y0 - 0.1, y0, 0.09, STONE, house.trim)
	if house.style == "brick":
		solid.wall(o, u, n, x0 - 0.12, x1 + 0.12, y1, y1 + 0.2, 0.02, STONE, house.trim)
	if house.style == "stucco" and front and house.balcony > 0.0 and (int(x / bay) + level * house.stagger) % 2 == 0:
		_balcony(o, u, n, x0 - 0.35, x1 + 0.35, y + 0.02, house)
	elif random.randf() < 0.07 and house.style != "office":
		# Window air conditioner.
		solid.ledge(o, u, n, x0 + 0.1, x0 + 0.72, y0, y0 + 0.42, 0.3, STONE, Color(0.62, 0.62, 0.6, 0.9), -0.1)


## Hole in the wall with reveals, frame and glass.
func _opening(o: Vector3, u: Vector3, n: Vector3, x0: float, x1: float, y0: float, y1: float, depth: float, frame: Color, reveal: Color, kind: float, columns: int, sash: bool) -> void:
	var back := o - n * depth
	var a := o + u * x0
	var b := o + u * x1
	var inward := -n * depth
	var dark := Color(reveal.r, reveal.g, reveal.b, 0.72)
	var size := Vector2(depth, y1 - y0) / 3.2
	solid.quad(a + UP * y1, a + inward + UP * y1, a + inward + UP * y0, a + UP * y0, u, -n, Vector2.ZERO, size, STONE, dark)
	solid.quad(b + inward + UP * y1, b + UP * y1, b + UP * y0, b + inward + UP * y0, -u, n, Vector2.ZERO, size, STONE, dark)
	solid.quad(a + UP * y1, b + UP * y1, b + inward + UP * y1, a + inward + UP * y1, -UP, u, Vector2.ZERO, Vector2(x1 - x0, depth) / 3.2, STONE, dark * Color(0.8, 0.8, 0.8, 0.8))
	solid.quad(a + inward + UP * y0, b + inward + UP * y0, b + UP * y0, a + UP * y0, UP, u, Vector2.ZERO, Vector2(x1 - x0, depth) / 3.2, STONE, dark)
	_pane(back, u, n, x0, x1, y0, y1, kind)
	var f := 0.055
	solid.wall(back, u, n, x0, x0 + f, y0, y1, 0.03, STONE, frame)
	solid.wall(back, u, n, x1 - f, x1, y0, y1, 0.03, STONE, frame)
	solid.wall(back, u, n, x0, x1, y1 - f, y1, 0.03, STONE, frame)
	solid.wall(back, u, n, x0, x1, y0, y0 + f, 0.03, STONE, frame)
	for i in range(1, columns):
		var x := lerpf(x0, x1, float(i) / columns)
		solid.wall(back, u, n, x - 0.025, x + 0.025, y0, y1, 0.03, STONE, frame)
	if sash:
		var middle := lerpf(y0, y1, 0.52)
		solid.wall(back, u, n, x0, x1, middle - 0.03, middle + 0.03, 0.035, STONE, frame)
	elif columns == 1:
		var middle := (x0 + x1) * 0.5
		solid.wall(back, u, n, middle - 0.03, middle + 0.03, y0, y1, 0.035, STONE, frame)


func _pane(o: Vector3, u: Vector3, n: Vector3, x0: float, x1: float, y0: float, y1: float, kind: float) -> void:
	var lit := 1.0 if random.randf() < (0.75 if kind > 0.8 else 0.10) else 0.0
	var tint := Color(random.randf(), random.randf(), lit, kind)
	var i := glass.vertex.size()
	glass.quad(o + u * x0 + UP * y1, o + u * x1 + UP * y1, o + u * x1 + UP * y0, o + u * x0 + UP * y0, n, u, Vector2.ZERO, Vector2.ONE, 0, tint)
	for k in 4:
		glass.uv2[i + k] = Vector2(x1 - x0, y1 - y0)


func _base_floor(o: Vector3, u: Vector3, n: Vector3, bays: int, bay: float, height: float, house: Dictionary, front: bool) -> void:
	var layer: int = house.wall
	var tint: Color = house.tint
	var plinth := Color(house.trim.r * 0.6, house.trim.g * 0.6, house.trim.b * 0.6, 1.0)
	var entrance := bays / 2 if front else -1
	for i in bays:
		var x := i * bay
		if i == entrance:
			var x0 := x + bay * 0.5 - 0.65
			var x1 := x0 + 1.3
			solid.wall(o, u, n, x, x0, 0, height, 0, layer, tint, 0.8)
			solid.wall(o, u, n, x1, x + bay, 0, height, 0, layer, tint, 0.8)
			solid.wall(o, u, n, x0, x1, 2.9, height, 0, layer, tint)
			_door(o, u, n, x0, x1, 2.35, 2.9, house)
			solid.ledge(o, u, n, x0 - 0.35, x1 + 0.35, 2.98, 3.1, 0.85, STONE, house.trim)
			continue
		var w: float = minf(house.window.x, bay - 0.6)
		var x0 := x + (bay - w) * 0.5
		var x1 := x0 + w
		solid.wall(o, u, n, x, x0, 0, height, 0, layer, tint, 0.75)
		solid.wall(o, u, n, x1, x + bay, 0, height, 0, layer, tint, 0.75)
		solid.wall(o, u, n, x0, x1, 0, 1.15, 0, layer, tint, 0.75)
		solid.wall(o, u, n, x0, x1, 3.0, height, 0, layer, tint)
		_opening(o, u, n, x0, x1, 1.15, 3.0, house.recess, house.frame, house.trim, 0.1, 1 if w < 1.7 else 2, house.style == "brick")
		solid.ledge(o, u, n, x0 - 0.09, x1 + 0.09, 1.05, 1.15, 0.09, STONE, house.trim)
		if front:
			for k in range(1, 8):
				var bar := lerpf(x0, x1, k / 8.0)
				solid.wall(o, u, n, bar - 0.012, bar + 0.012, 1.15, 3.0, -0.03, STONE, Color(0.05, 0.05, 0.055, 1))
	var door_x := entrance * bay + bay * 0.5
	if entrance < 0:
		solid.ledge(o, u, n, 0, bays * bay, 0, 0.55, 0.06, STONE, plinth)
	else:
		solid.ledge(o, u, n, 0, door_x - 0.65, 0, 0.55, 0.06, STONE, plinth)
		solid.ledge(o, u, n, door_x + 0.65, bays * bay, 0, 0.55, 0.06, STONE, plinth)


func _door(o: Vector3, u: Vector3, n: Vector3, x0: float, x1: float, door_top: float, top: float, house: Dictionary) -> void:
	var back := o - n * 0.28
	var a := o + u * x0
	var b := o + u * x1
	var inward := -n * 0.28
	var dark := Color(house.trim.r, house.trim.g, house.trim.b, 0.7)
	solid.quad(a + UP * top, a + inward + UP * top, a + inward, a, u, -n, Vector2.ZERO, Vector2(0.1, 1), STONE, dark)
	solid.quad(b + inward + UP * top, b + UP * top, b, b + inward, -u, n, Vector2.ZERO, Vector2(0.1, 1), STONE, dark)
	solid.quad(a + UP * top, b + UP * top, b + inward + UP * top, a + inward + UP * top, -UP, u, Vector2.ZERO, Vector2(0.4, 0.1), STONE, dark)
	solid.quad(back + u * x0 + UP * door_top, back + u * x1 + UP * door_top, back + u * x1, back + u * x0, n, u, Vector2.ZERO, Vector2.ONE, DOOR, house.door)
	_pane(back, u, n, x0, x1, door_top, top, 0.1)
	solid.wall(back, u, n, x0, x1, door_top - 0.04, door_top + 0.04, 0.04, STONE, house.frame)
	solid.wall(back, u, n, x1 - 0.2, x1 - 0.14, 1.0, 1.25, 0.05, STONE, Color(0.75, 0.6, 0.3))


func _shop_floor(o: Vector3, u: Vector3, n: Vector3, width: float, height: float, house: Dictionary) -> void:
	var shops := maxi(1, roundi(width / 6.0))
	var step := width / shops
	for s in shops:
		var x := s * step
		var tint: Color = [Color(0.16, 0.20, 0.19), Color(0.30, 0.10, 0.09), Color(0.11, 0.15, 0.25), Color(0.62, 0.58, 0.50), Color(0.10, 0.10, 0.11), Color(0.33, 0.24, 0.16)][random.randi() % 6]
		var pier := 0.35
		var x0 := x + pier
		var x1 := x + step - pier
		var window_top := height - 1.25
		solid.ledge(o, u, n, x, x0, 0, height - 0.2, 0.07, STONE, house.trim * Color(0.86, 0.86, 0.86, 1))
		solid.ledge(o, u, n, x1, x + step, 0, height - 0.2, 0.07, STONE, house.trim * Color(0.86, 0.86, 0.86, 1))
		solid.wall(o, u, n, x0, x1, window_top, height, 0, PLASTER, tint)
		var closed := random.randf() < 0.13
		var door := x0 + (0.0 if random.randf() < 0.5 else (x1 - x0 - 1.15))
		if closed:
			var back := o - n * 0.12
			solid.quad(back + u * x0 + UP * window_top, back + u * x1 + UP * window_top, back + u * x1, back + u * x0, n, u, Vector2.ZERO, Vector2((x1 - x0) / 2.0, window_top / 1.3), SHUTTER, Color(0.55, 0.56, 0.56), 0.8)
		else:
			var from := x0 if door > x0 + 0.1 else door + 1.15
			var to := door if door > x0 + 0.1 else x1
			solid.ledge(o, u, n, from, to, 0, 0.5, 0.03, PLASTER, tint)
			_opening(o, u, n, from, to, 0.5, window_top, 0.12, tint, tint, 1.0, maxi(1, roundi((to - from) / 1.7)) + 1, false)
			_opening(o, u, n, door, door + 1.15, 0.02, 2.35, 0.45, tint, tint, 1.0, 0, true)
			_opening(o, u, n, door, door + 1.15, 2.35, window_top, 0.12, tint, tint, 1.0, 0, true)
		var name: int = 12 if house.get("station", false) else random.randi() % 16
		if name == 12 and not house.get("station", false):
			name = 4
		var middle := (x0 + x1) * 0.5
		var sign_width := minf(3.4, x1 - x0)
		var y0 := window_top + 0.14
		var y1 := y0 + sign_width / 4.0
		solid.ledge(o, u, n, middle - sign_width * 0.5, middle + sign_width * 0.5, y0, y1, 0.1, PLASTER, tint)
		var at := o + n * 0.106
		var corner := Vector2(name % 2 * 0.5, name / 2 * 0.125)
		solid.quad(at + u * (middle - sign_width * 0.5) + UP * y1, at + u * (middle + sign_width * 0.5) + UP * y1, at + u * (middle + sign_width * 0.5) + UP * y0, at + u * (middle - sign_width * 0.5) + UP * y0, n, u, corner + Vector2(0.004, 0.004), corner + Vector2(0.496, 0.121), SIGN, Color.WHITE)
		if not closed and random.randf() < 0.6:
			_awning(o, u, n, x0, x1, window_top + 0.08)


func _awning(o: Vector3, u: Vector3, n: Vector3, x0: float, x1: float, y: float) -> void:
	var first: Color = [Color(0.55, 0.09, 0.08), Color(0.08, 0.26, 0.18), Color(0.10, 0.18, 0.38), Color(0.66, 0.46, 0.14), Color(0.12, 0.12, 0.13)][random.randi() % 5]
	var second := Color(0.85, 0.82, 0.75) if random.randf() < 0.6 else first
	var reach := 1.25
	var drop := 0.6
	var normal := (UP * reach + n * drop).normalized()
	var stripes := maxi(2, roundi((x1 - x0) / 0.42))
	for i in stripes:
		var a := lerpf(x0, x1, float(i) / stripes)
		var b := lerpf(x0, x1, float(i + 1) / stripes)
		var tint := first if i % 2 == 0 else second
		var p := o + u * a + UP * y
		var q := o + u * b + UP * y
		var fall := n * reach - UP * drop
		solid.quad(p, q, q + fall, p + fall, normal, u, Vector2(a, 0) / 3.2, Vector2(b, 1.4) / 3.2, STONE, tint)
		solid.quad(q, p, p + fall, q + fall, -normal, -u, Vector2(a, 0) / 3.2, Vector2(b, 1.4) / 3.2, STONE, tint * Color(0.75, 0.75, 0.75, 0.7))
		var hem := UP * 0.2
		solid.quad(p + fall, q + fall, q + fall - hem, p + fall - hem, n, u, Vector2.ZERO, Vector2(0.1, 0.06), STONE, tint)
		solid.quad(q + fall, p + fall, p + fall - hem, q + fall - hem, -n, -u, Vector2.ZERO, Vector2(0.1, 0.06), STONE, tint * Color(0.7, 0.7, 0.7, 0.8))


func _balcony(o: Vector3, u: Vector3, n: Vector3, x0: float, x1: float, y: float, house: Dictionary) -> void:
	var reach := 0.95
	solid.ledge(o, u, n, x0, x1, y - 0.14, y, reach, STONE, house.trim)
	var iron := Color(0.045, 0.047, 0.05, 1)
	solid.ledge(o, u, n, x0, x1, y + 0.98, y + 1.03, reach - 0.02, STONE, iron, reach - 0.07)
	var count := roundi((x1 - x0) / 0.16)
	var front := o + n * (reach - 0.045)
	for i in count + 1:
		var x := lerpf(x0 + 0.02, x1 - 0.02, float(i) / count)
		solid.wall(front, u, n, x - 0.011, x + 0.011, y, y + 0.98, 0, STONE, iron)
		solid.wall(front + u * (2.0 * x), -u, -n, x - 0.011, x + 0.011, y, y + 0.98, 0, STONE, iron)
	for x in [x0 + 0.02, x1 - 0.02]:
		for i in 6:
			var at: Vector3 = o + u * x + n * (reach - 0.1) * (i / 5.5)
			solid.wall(at, n, -u, 0, 0.022, y, y + 0.98, 0, STONE, iron)
			solid.wall(at + n * 0.022, -n, u, 0, 0.022, y, y + 0.98, 0, STONE, iron)
		var rail: Vector3 = o + u * x
		solid.wall(rail, n, -u, 0, reach, y + 0.98, y + 1.03, 0.012, STONE, iron)
		solid.wall(rail + n * reach, -n, u, 0, reach, y + 0.98, y + 1.03, 0.012, STONE, iron)


func _crown(o: Vector3, u: Vector3, n: Vector3, width: float, top: float, house: Dictionary, front: bool) -> void:
	var parapet := 0.85
	solid.wall(o, u, n, 0, width, top, top + parapet, 0, house.wall, house.tint)
	if house.style in ["brick", "stucco"] and front:
		solid.ledge(o, u, n, -0.0, width, top + 0.12, top + 0.3, 0.16, STONE, house.trim)
		solid.ledge(o, u, n, -0.0, width, top + 0.3, top + 0.52, 0.36, STONE, house.trim)
		var teeth := int(width / 0.55)
		for i in teeth:
			var x := (i + 0.5) * width / teeth
			solid.ledge(o, u, n, x - 0.09, x + 0.09, top - 0.08, top + 0.14, 0.14, STONE, house.trim)
	solid.ledge(o, u, n, 0, width, top + parapet, top + parapet + 0.09, 0.06, STONE, house.trim, -0.3)
	solid.wall(o + u * width - n * 0.24, -u, -n, 0, width, top, top + parapet, 0, STONE, house.trim * Color(0.7, 0.7, 0.7))
