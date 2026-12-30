extends RefCounted

## Collects quads for the city material and the window glass.

const TILES := [4.0, 3.2, 3.2, 4.0, 1.6, 1.0, 1.5, 1.3, 2.0, 2.0, 3.2, 4.0, 3.0, 2.0, 1.0, 4.0, 1.0, 1.0, 1.0, 3.2]
const UP := Vector3.UP

var vertex := PackedVector3Array()
var normal := PackedVector3Array()
var tangent := PackedFloat32Array()
var color := PackedColorArray()
var uv := PackedVector2Array()
var uv2 := PackedVector2Array()
var index := PackedInt32Array()


## Corners clockwise from the top left as seen from outside; t points right.
func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, t: Vector3, ua: Vector2, uc: Vector2, layer: float, tint: Color, low: float = 1.0) -> void:
	var i := vertex.size()
	vertex.append(a)
	vertex.append(b)
	vertex.append(c)
	vertex.append(d)
	normal.append(n)
	normal.append(n)
	normal.append(n)
	normal.append(n)
	for k in 4:
		tangent.append(t.x)
		tangent.append(t.y)
		tangent.append(t.z)
		tangent.append(1.0)
	color.append(tint)
	color.append(tint)
	var bottom := Color(tint.r, tint.g, tint.b, tint.a * low)
	color.append(bottom)
	color.append(bottom)
	uv.append(ua)
	uv.append(Vector2(uc.x, ua.y))
	uv.append(uc)
	uv.append(Vector2(ua.x, uc.y))
	var l := Vector2(layer, 0)
	uv2.append(l)
	uv2.append(l)
	uv2.append(l)
	uv2.append(l)
	index.append(i)
	index.append(i + 1)
	index.append(i + 2)
	index.append(i)
	index.append(i + 2)
	index.append(i + 3)


## Rectangle on a wall. o = foot of the wall, u = right, n = outwards.
func wall(o: Vector3, u: Vector3, n: Vector3, x0: float, x1: float, y0: float, y1: float, out: float, layer: int, tint: Color, low: float = 1.0) -> void:
	if x1 - x0 < 0.001 or y1 - y0 < 0.001:
		return
	var tile: float = TILES[layer]
	var base := o + n * out
	quad(base + u * x0 + UP * y1, base + u * x1 + UP * y1, base + u * x1 + UP * y0, base + u * x0 + UP * y0, n, u, Vector2(x0, -y1) / tile, Vector2(x1, -y0) / tile, layer, tint, low)


func ground(x0: float, z0: float, x1: float, z1: float, y: float, layer: int, tint: Color) -> void:
	var tile: float = TILES[layer]
	quad(Vector3(x0, y, z0), Vector3(x1, y, z0), Vector3(x1, y, z1), Vector3(x0, y, z1), UP, Vector3.RIGHT, Vector2(x0, z0) / tile, Vector2(x1, z1) / tile, layer, tint)


## Box sitting on a wall between depth 0 and `depth`; the back is left open.
func ledge(o: Vector3, u: Vector3, n: Vector3, x0: float, x1: float, y0: float, y1: float, depth: float, layer: int, tint: Color, from: float = 0.0) -> void:
	var tile: float = TILES[layer]
	wall(o, u, n, x0, x1, y0, y1, depth, layer, tint)
	var a := o + u * x0
	var b := o + u * x1
	var i0 := n * from
	var i1 := n * depth
	var size := Vector2(x1 - x0, depth - from) / tile
	quad(a + i0 + UP * y1, b + i0 + UP * y1, b + i1 + UP * y1, a + i1 + UP * y1, UP, u, Vector2.ZERO, size, layer, tint)
	quad(a + i1 + UP * y0, b + i1 + UP * y0, b + i0 + UP * y0, a + i0 + UP * y0, -UP, u, Vector2.ZERO, size, layer, tint * Color(0.8, 0.8, 0.8, 0.6))
	var side := Vector2(depth - from, y1 - y0) / tile
	quad(a + i0 + UP * y1, a + i1 + UP * y1, a + i1 + UP * y0, a + i0 + UP * y0, -u, n, Vector2.ZERO, side, layer, tint)
	quad(b + i1 + UP * y1, b + i0 + UP * y1, b + i0 + UP * y0, b + i1 + UP * y0, u, -n, Vector2.ZERO, side, layer, tint)


## Closed box, used on roofs.
func block(x0: float, z0: float, x1: float, z1: float, y0: float, y1: float, layer: int, tint: Color) -> void:
	ground(x0, z0, x1, z1, y1, layer, tint)
	wall(Vector3(x0, 0, z1), Vector3.RIGHT, Vector3.BACK, 0, x1 - x0, y0, y1, 0, layer, tint)
	wall(Vector3(x1, 0, z0), Vector3.LEFT, Vector3.FORWARD, 0, x1 - x0, y0, y1, 0, layer, tint)
	wall(Vector3(x1, 0, z1), Vector3.FORWARD, Vector3.RIGHT, 0, z1 - z0, y0, y1, 0, layer, tint)
	wall(Vector3(x0, 0, z0), Vector3.BACK, Vector3.LEFT, 0, z1 - z0, y0, y1, 0, layer, tint)


func arrays() -> Array:
	var result := []
	result.resize(Mesh.ARRAY_MAX)
	result[Mesh.ARRAY_VERTEX] = vertex
	result[Mesh.ARRAY_NORMAL] = normal
	result[Mesh.ARRAY_TANGENT] = tangent
	result[Mesh.ARRAY_COLOR] = color
	result[Mesh.ARRAY_TEX_UV] = uv
	result[Mesh.ARRAY_TEX_UV2] = uv2
	result[Mesh.ARRAY_INDEX] = index
	return result
