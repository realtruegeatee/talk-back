extends SceneTree

## Street trees and traffic lights built from code.
## godot --headless --path . --script res://tools/bake_plants.gd
## Trunks use the city material (layer 14), leaves use leaf.gdshader.

const OUT := "res://assets/world/"

var random := RandomNumberGenerator.new()


func _initialize() -> void:
	random.seed = 11
	_palm()
	_tree()
	_signal()
	quit()


func _save(tool: SurfaceTool, name: String, tangents: bool = true) -> void:
	tool.index()
	if tangents:
		tool.generate_tangents()
	var mesh := tool.commit()
	ResourceSaver.save(mesh, OUT + name + ".mesh.res", ResourceSaver.FLAG_COMPRESS)
	print(name, " tris ", mesh.surface_get_array_index_len(0) / 3, " ", mesh.get_aabb())


func _tube(tool: SurfaceTool, points: Array, radii: Array, sides: int, layer: float, tint: Color, lens: float = -1.0) -> void:
	var length := 0.0
	for i in range(points.size() - 1):
		var a: Vector3 = points[i]
		var b: Vector3 = points[i + 1]
		var next := length + a.distance_to(b)
		var axis := (b - a).normalized()
		var x := axis.cross(Vector3.BACK if absf(axis.z) < 0.9 else Vector3.RIGHT).normalized()
		var y := axis.cross(x)
		for s in sides:
			var corners := []
			for q in [[0, s], [0, s + 1], [1, s + 1], [1, s]]:
				var angle: float = TAU * q[1] / sides
				var n: Vector3 = x * cos(angle) + y * sin(angle)
				corners.append([(a if q[0] == 0 else b) + n * float(radii[i + q[0]]), n, Vector2(float(q[1]) / sides * maxf(1.0, roundf(radii[0] * 6.0)), -(length if q[0] == 0 else next))])
			for k in [0, 1, 2, 0, 2, 3]:
				tool.set_normal(corners[k][1])
				tool.set_uv(corners[k][2])
				tool.set_uv2(Vector2(layer if lens < 0.0 else lens, 0))
				tool.set_color(tint)
				tool.add_vertex(corners[k][0])
		length = next


func _palm() -> void:
	var trunk := SurfaceTool.new()
	trunk.begin(Mesh.PRIMITIVE_TRIANGLES)
	var points := []
	var radii := []
	for i in 9:
		var t := i / 8.0
		points.append(Vector3(0.45 * t * t, 7.2 * t, 0.12 * sin(t * 3.0)))
		radii.append(lerpf(0.2, 0.115, pow(t, 0.6)) + (0.08 if i == 0 else 0.0) + (0.03 if i == 8 else 0.0))
	_tube(trunk, points, radii, 10, 14.0, Color(1, 1, 1, 1))
	_save(trunk, "palm_trunk")
	var leaves := SurfaceTool.new()
	leaves.begin(Mesh.PRIMITIVE_TRIANGLES)
	var crown: Vector3 = points[-1]
	for i in 26:
		var ring := i / 26.0
		var yaw := i * 2.39996
		var lift := lerpf(1.15, -0.75, pow(ring, 0.9)) + random.randf_range(-0.12, 0.12)
		var length := random.randf_range(2.5, 3.1) * (0.8 if ring < 0.15 else 1.0)
		var out := Vector3(cos(yaw), 0, sin(yaw))
		var side := out.cross(Vector3.UP)
		var previous := []
		var position := crown + out * 0.05
		var pitch := lift
		for k in 7:
			var t := k / 6.0
			var direction := out * cos(pitch) + Vector3.UP * sin(pitch)
			var up := side.cross(direction).normalized()
			var width := 0.62 * length * 0.42
			var row := []
			# V-shaped cross-section: leaflets hang from the stem.
			for j in [-1.0, 0.0, 1.0]:
				var p: Vector3 = position + side * j * width - up * absf(j) * width * 0.42
				var normal: Vector3 = (up + side * j * 0.45 + Vector3.UP * 0.35).normalized()
				row.append([p, normal, Vector2(0.5 + j * 0.5, 1.0 - t), Color(t * t, 0.72 + 0.35 * t - 0.25 * ring, 0, 1)])
			if not previous.is_empty():
				for j in 2:
					var q := [previous[j], previous[j + 1], row[j + 1], row[j]]
					for m in [0, 1, 2, 0, 2, 3]:
						leaves.set_normal(q[m][1])
						leaves.set_uv(q[m][2])
						leaves.set_color(q[m][3])
						leaves.add_vertex(q[m][0])
			previous = row
			position += direction * length / 6.0
			pitch -= 0.20 + 0.10 * t
	_save(leaves, "palm_leaves", false)


func _tree() -> void:
	var wood := SurfaceTool.new()
	wood.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tint := Color(0.42, 0.46, 0.46, 1)
	_tube(wood, [Vector3.ZERO, Vector3(0.03, 0.4, 0), Vector3(0.08, 2.4, 0.04), Vector3(0.0, 3.6, 0.0)], [0.19, 0.13, 0.105, 0.09], 8, 14.0, tint)
	var clusters := []
	for i in 8:
		var yaw := i * 2.39996
		var height := random.randf_range(3.3, 5.9)
		var reach := random.randf_range(0.7, 1.55) * (1.0 - 0.09 * absf(height - 4.4))
		var tip := Vector3(cos(yaw) * reach, height, sin(yaw) * reach)
		_tube(wood, [Vector3(0.04, random.randf_range(2.3, 3.3), 0), tip * Vector3(0.55, 0.9, 0.55), tip], [0.06, 0.04, 0.018], 5, 14.0, tint)
		clusters.append(tip)
	clusters.append(Vector3(0, 6.0, 0))
	clusters.append(Vector3(0.2, 4.7, -0.1))
	_save(wood, "tree_trunk")
	var leaves := SurfaceTool.new()
	leaves.begin(Mesh.PRIMITIVE_TRIANGLES)
	var center := Vector3(0, 4.5, 0)
	for cluster in clusters:
		for i in 11:
			var offset := Vector3(random.randfn(0, 0.42), random.randfn(0, 0.36), random.randfn(0, 0.42))
			var middle: Vector3 = cluster + offset
			var basis := Basis(Quaternion.from_euler(Vector3(random.randf() * TAU, random.randf() * TAU, random.randf() * TAU)))
			var size := random.randf_range(0.7, 1.15)
			var outward: Vector3 = (middle - center + Vector3.UP * 0.6).normalized()
			var depth := clampf((middle - center).length() / 1.9, 0.0, 1.0)
			var color := Color(0.5, lerpf(0.42, 1.12, depth) * random.randf_range(0.88, 1.1), 0, 1)
			var corners := [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]
			for m in [0, 1, 2, 0, 2, 3]:
				var c: Vector2 = corners[m]
				leaves.set_normal((outward + (basis * Vector3(c.x, c.y, 0)) * 0.35).normalized())
				leaves.set_uv(c * 0.5 + Vector2(0.5, 0.5))
				leaves.set_color(color)
				leaves.add_vertex(middle + basis * Vector3(c.x * size * 0.75, c.y * size * 0.75, 0))
	_save(leaves, "tree_leaves", false)


func _signal() -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var metal := Color(0.10, 0.11, 0.11)
	var dark := Color(0.02, 0.02, 0.022)
	_tube(tool, [Vector3.ZERO, Vector3(0, 0.5, 0), Vector3(0, 3.7, 0)], [0.085, 0.055, 0.05], 8, 0.0, metal, 0.0)
	_block(tool, Vector3(0, 3.35, 0.13), Vector3(0.17, 0.46, 0.09), Color(0.62, 0.46, 0.05), 0.0)
	for i in 3:
		_disc(tool, Vector3(0, 3.65 - i * 0.3, 0.222), 0.105, [Color(0.18, 0.02, 0.02), Color(0.2, 0.12, 0.02), Color(0.02, 0.15, 0.07)][i], 1.0 + i)
		_block(tool, Vector3(0, 3.775 - i * 0.3, 0.29), Vector3(0.12, 0.008, 0.075), dark, 0.0)
	_block(tool, Vector3(0.14, 2.3, 0), Vector3(0.09, 0.2, 0.13), dark, 0.0, 1)
	_disc_side(tool, Vector3(0.232, 2.4, 0), 0.07, Color(0.15, 0.04, 0.02), 4.0)
	_disc_side(tool, Vector3(0.232, 2.2, 0), 0.07, Color(0.10, 0.12, 0.14), 5.0)
	_save(tool, "signal", false)


func _block(tool: SurfaceTool, center: Vector3, half: Vector3, color: Color, lens: float, _unused: int = 0) -> void:
	for axis in 3:
		for sign in [-1.0, 1.0]:
			var n := Vector3.ZERO
			n[axis] = sign
			var u := Vector3.ZERO
			u[(axis + 1) % 3] = 1.0
			var v := n.cross(u)
			var o := center + n * half
			var q := [o - u * half - v * half, o - u * half + v * half, o + u * half + v * half, o + u * half - v * half]
			for m in [0, 1, 2, 0, 2, 3]:
				tool.set_normal(n)
				tool.set_uv(Vector2.ZERO)
				tool.set_uv2(Vector2(lens, 0))
				tool.set_color(color)
				tool.add_vertex(q[m])


func _disc(tool: SurfaceTool, center: Vector3, radius: float, color: Color, lens: float) -> void:
	_fan(tool, center, Vector3.RIGHT, Vector3.UP, Vector3.BACK, radius, color, lens)


func _disc_side(tool: SurfaceTool, center: Vector3, radius: float, color: Color, lens: float) -> void:
	_fan(tool, center, Vector3.FORWARD, Vector3.UP, Vector3.RIGHT, radius, color, lens)


func _fan(tool: SurfaceTool, center: Vector3, u: Vector3, v: Vector3, n: Vector3, radius: float, color: Color, lens: float) -> void:
	for s in 14:
		for q in [Vector2.ZERO, Vector2.from_angle(TAU * (s + 1) / 14.0), Vector2.from_angle(TAU * s / 14.0)]:
			tool.set_normal(n)
			tool.set_uv(Vector2.ZERO)
			tool.set_uv2(Vector2(lens, 0))
			tool.set_color(color)
			tool.add_vertex(center + (u * q.x + v * q.y) * radius)
