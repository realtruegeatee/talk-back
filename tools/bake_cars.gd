extends SceneTree

## Lofts generic road cars from side and top profiles.
## godot --headless --path . --script res://tools/bake_cars.gd
##
## One surface per car. COLOR.rgb is the part colour, COLOR.a the paint mask;
## UV = (roughness, metallic); UV2 = (light code, 0): 1 head, 2 tail, 3/4 beacon.
## CUSTOM0 = wheel centre (xyz) and 1 for vertices that spin with the wheel.

const OUT := "res://assets/world/"
## Profiles run from the front (+Z) to the back, as [z, value].
const CARS := {
	"sedan": {
		"length": 4.62, "width": 0.91, "wheel": 0.335, "axles": [1.42, -1.36],
		"belt": [[2.31, 0.60], [2.18, 0.70], [1.6, 0.86], [0.95, 0.95], [0.0, 0.97], [-1.4, 1.0], [-2.05, 1.01], [-2.31, 0.93]],
		"roof": [[1.02, 0.94], [0.72, 1.14], [0.28, 1.36], [-0.05, 1.43], [-0.6, 1.45], [-1.05, 1.40], [-1.5, 1.22], [-1.92, 1.0]],
		"pillars": [0.28, -0.42, -1.12]
	},
	"hatch": {
		"length": 4.15, "width": 0.89, "wheel": 0.325, "axles": [1.30, -1.25],
		"belt": [[2.07, 0.62], [1.95, 0.73], [1.45, 0.90], [0.9, 0.99], [0.0, 1.0], [-1.3, 1.03], [-1.9, 1.04], [-2.07, 0.95]],
		"roof": [[1.08, 0.97], [0.75, 1.2], [0.32, 1.42], [0.0, 1.49], [-0.7, 1.5], [-1.35, 1.44], [-1.75, 1.27], [-2.0, 1.02]],
		"pillars": [0.32, -0.4, -1.2]
	},
	"suv": {
		"length": 4.72, "width": 0.95, "wheel": 0.375, "axles": [1.45, -1.40],
		"belt": [[2.36, 0.78], [2.25, 0.92], [1.7, 1.06], [1.1, 1.12], [0.0, 1.13], [-1.5, 1.15], [-2.2, 1.15], [-2.36, 1.02]],
		"roof": [[1.18, 1.1], [0.85, 1.36], [0.45, 1.62], [0.1, 1.70], [-0.8, 1.72], [-1.6, 1.67], [-2.02, 1.5], [-2.28, 1.13]],
		"pillars": [0.42, -0.42, -1.3]
	},
	"van": {
		"length": 5.05, "width": 0.99, "wheel": 0.355, "axles": [1.62, -1.55],
		"belt": [[2.52, 0.82], [2.42, 0.98], [2.1, 1.12], [1.7, 1.2], [0.0, 1.22], [-1.5, 1.22], [-2.4, 1.22], [-2.52, 1.12]],
		"roof": [[1.85, 1.18], [1.55, 1.52], [1.22, 1.88], [0.9, 2.0], [-0.8, 2.03], [-2.0, 2.01], [-2.38, 1.92], [-2.5, 1.2]],
		"pillars": [1.1, 0.2, -2.3]
	}
}
const DARK := Color(0.025, 0.027, 0.03, 0.0)
const GLASS := Color(0.018, 0.024, 0.028, 0.0)
const PAINT := Color(1, 1, 1, 1)
const SEAM := Color(0.02, 0.02, 0.02, 0.0)

var positions := PackedVector3Array()
var colors := PackedColorArray()
var surfaces := PackedVector2Array()
var lights := PackedVector2Array()
var wheels := PackedFloat32Array()
var smooth := PackedInt32Array()


func _initialize() -> void:
	for name in CARS:
		_bake(name, CARS[name], false)
	_bake("police", CARS["sedan"], true)
	quit()


func _sample(points: Array, z: float) -> float:
	if z >= points[0][0]:
		return points[0][1]
	for i in range(1, points.size()):
		if z >= points[i][0]:
			var p0: float = points[maxi(i - 2, 0)][1]
			var p1: float = points[i - 1][1]
			var p2: float = points[i][1]
			var p3: float = points[mini(i + 1, points.size() - 1)][1]
			var t := inverse_lerp(points[i - 1][0], points[i][0], z)
			return lerpf(cubic_interpolate(p1, p2, p0, p3, t), lerpf(p1, p2, t), 0.35)
	return points[-1][1]


func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color, surface: Vector2, light: float, group: int) -> void:
	for p in [a, b, c, a, c, d]:
		positions.append(p)
		colors.append(color)
		surfaces.append(surface)
		lights.append(Vector2(light, 0))
		wheels.append_array([0.0, 0.0, 0.0, 0.0])
		smooth.append(group)


func _bake(name: String, car: Dictionary, police: bool) -> void:
	positions.clear()
	colors.clear()
	surfaces.clear()
	lights.clear()
	wheels.clear()
	smooth.clear()
	_body(car, police)
	_cabin(car, police)
	for side in [-1.0, 1.0]:
		for axle in car.axles:
			_wheel(Vector3(side * (car.width - 0.115), car.wheel, axle), car.wheel, side)
		_mirror(Vector3(side * (car.width + 0.07), _sample(car.belt, car.pillars[0] + 0.42) + 0.09, car.pillars[0] + 0.36), side)
	if police:
		var top := _sample(car.roof, -0.3)
		for side in [-1.0, 1.0]:
			_box(Vector3(side * 0.3, top + 0.09, -0.3), Vector3(0.27, 0.055, 0.12), Color(0.02, 0.05, 0.6, 0) if side < 0 else Color(0.6, 0.02, 0.02, 0), 3.0 if side < 0 else 4.0)
		_box(Vector3(0, top + 0.05, -0.3), Vector3(0.56, 0.025, 0.09), DARK, 0.0)
	_commit(name)


func _low(car: Dictionary, z: float) -> float:
	var base := 0.24 + 0.10 * smoothstep(car.length * 0.5 - 0.45, car.length * 0.5, absf(z))
	for axle in car.axles:
		var r: float = car.wheel + 0.075
		var d := absf(z - axle)
		if d < r:
			base = maxf(base, car.wheel + sqrt(r * r - d * d))
	return base


func _width(car: Dictionary, z: float) -> float:
	var edge: float = car.length * 0.5 - absf(z)
	return car.width * (1.0 - 0.24 * pow(clampf(1.0 - edge / 0.62, 0.0, 1.0), 2.4))


func _body(car: Dictionary, police: bool) -> void:
	var half: float = car.length * 0.5
	var stations: Array[float] = []
	var z := half
	while z > -half + 0.001:
		stations.append(z)
		z -= 0.045 if half - absf(z) < 0.32 else 0.085
	stations.append(-half)
	for axle in car.axles:
		for k in 13:
			stations.append(axle + (car.wheel + 0.075) * cos(PI * k / 12.0))
	var seams := [car.pillars[0] + 0.62, car.pillars[1], car.pillars[2] - 0.05]
	for seam in seams:
		stations.append(seam + 0.005)
		stations.append(seam - 0.005)
	stations.sort()
	stations.reverse()
	var clean: Array[float] = []
	for s in stations:
		if clean.is_empty() or clean[-1] - s > 0.004:
			clean.append(s)
	var rings := []
	for s in clean:
		rings.append(_section(car, s))
	for i in range(clean.size() - 1):
		var middle := (clean[i] + clean[i + 1]) * 0.5
		var seam := false
		for value in seams:
			seam = seam or absf(middle - value) < 0.006
		for side in [1.0, -1.0]:
			for k in range(rings[i].size() - 1):
				var a: Vector3 = rings[i][k]
				var b: Vector3 = rings[i + 1][k]
				var c: Vector3 = rings[i + 1][k + 1]
				var d: Vector3 = rings[i][k + 1]
				var color := PAINT
				var surface := Vector2(0.28, 0.35)
				var light := 0.0
				var group := 1
				var front := half - middle
				var back := half + middle
				if k <= 1:
					color = DARK
					surface = Vector2(0.75, 0.0)
				elif seam and k >= 2 and k <= 6:
					color = SEAM
					surface = Vector2(0.9, 0.0)
				elif police and k >= 2 and k <= 6 and middle < seams[0] and middle > seams[2]:
					color = Color(0.85, 0.86, 0.87, 0.0)
				if front < 0.30 and k in [5, 6] and front > 0.04:
					color = Color(0.45, 0.48, 0.5, 0.0)
					surface = Vector2(0.08, 0.1)
					light = 1.0
				if back < 0.26 and k in [5, 6] and back > 0.02:
					color = Color(0.16, 0.006, 0.006, 0.0)
					surface = Vector2(0.12, 0.0)
					light = 2.0
				if side < 0.0:
					var f := Vector3(-1, 1, 1)
					_quad(a * f, b * f, c * f, d * f, color, surface, light, group)
				else:
					_quad(d, c, b, a, color, surface, light, group)
	_cap(car, rings[0], true)
	_cap(car, rings[-1], false)


## Half cross-section from the underbody centre over the side to the hood centre.
func _section(car: Dictionary, z: float) -> PackedVector3Array:
	var w := _width(car, z)
	var low := _low(car, z)
	var belt := _sample(car.belt, z)
	var shoulder := belt - 0.05
	low = minf(low, shoulder - 0.08)
	var h := shoulder - low
	return PackedVector3Array([
		Vector3(0, minf(low, 0.26), z), Vector3(w * 0.9, low, z), Vector3(w * 0.975, low + h * 0.06, z),
		Vector3(w * 0.992, low + h * 0.24, z), Vector3(w, low + h * 0.48, z), Vector3(w * 0.992, low + h * 0.70, z),
		Vector3(w * 0.975, low + h * 0.90, z), Vector3(w * 0.94, shoulder + 0.02, z), Vector3(w * 0.86, belt, z),
		Vector3(w * 0.62, belt + 0.022, z), Vector3(w * 0.3, belt + 0.034, z), Vector3(0, belt + 0.038, z)
	])


func _cap(car: Dictionary, ring: PackedVector3Array, front: bool) -> void:
	# Bumper face: a slightly bulged grid with grille, plate and lamps.
	var push := 0.05 if front else -0.05
	for k in range(1, ring.size() - 1):
		for side in [1.0, -1.0]:
			var a := ring[k]
			var b := ring[k + 1]
			var ia := Vector3(a.x * 0.55, a.y, a.z + push)
			var ib := Vector3(b.x * 0.55, b.y, b.z + push)
			var ca := Vector3(0, a.y, a.z + push * 1.25)
			var cb := Vector3(0, b.y, b.z + push * 1.25)
			var outer := PAINT
			var inner := PAINT
			var surface := Vector2(0.28, 0.35)
			var light := 0.0
			if k <= 2:
				outer = DARK
				inner = DARK
			elif front and k in [3, 4]:
				inner = Color(0.03, 0.03, 0.035, 0.0)
			elif front and k in [5, 6]:
				outer = Color(0.45, 0.48, 0.5, 0.0)
				light = 1.0
			elif not front and k in [5, 6]:
				outer = Color(0.16, 0.006, 0.006, 0.0)
				light = 2.0
			elif not front and k == 4:
				inner = Color(0.7, 0.7, 0.66, 0.0)
			var f := Vector3(side, 1, 1)
			var quads := [[a, b, ib, ia, outer, light], [ia, ib, cb, ca, inner, 0.0]]
			for q in quads:
				if (side > 0.0) != front:
					_quad(q[0] * f, q[1] * f, q[2] * f, q[3] * f, q[4], surface, q[5], 2)
				else:
					_quad(q[3] * f, q[2] * f, q[1] * f, q[0] * f, q[4], surface, q[5], 2)


func _cabin(car: Dictionary, police: bool) -> void:
	var roof: Array = car.roof
	var start: float = roof[0][0]
	var finish: float = roof[-1][0]
	var stations: Array[float] = []
	var z := start
	while z > finish:
		stations.append(z)
		z -= 0.07
	stations.append(finish)
	for pillar in car.pillars:
		stations.append(pillar + 0.035)
		stations.append(pillar - 0.035)
	stations.sort()
	stations.reverse()
	var top := 0.0
	for p in roof:
		top = maxf(top, p[1])
	var rings := []
	for s in stations:
		var w := _width(car, s)
		var belt := _sample(car.belt, s) - 0.01
		var height := maxf(_sample(roof, s), belt + 0.012)
		var rise := (height - belt) / maxf(top - belt, 0.01)
		var tuck := 0.17 * rise
		rings.append(PackedVector3Array([
			Vector3(w * 0.90, belt, s), Vector3(w * (0.895 - tuck * 0.12), lerpf(belt, height, 0.10), s),
			Vector3(w * (0.88 - tuck * 0.85), lerpf(belt, height, 0.80), s), Vector3(w * (0.86 - tuck * 1.15), lerpf(belt, height, 0.93), s),
			Vector3(w * (0.78 - tuck * 1.3), height - 0.008, s), Vector3(w * 0.32, height + 0.012 * rise, s), Vector3(0, height + 0.016 * rise, s)
		]))
	var glass_front: float = car.pillars[0]
	var van: bool = car.length > 5.0
	for i in range(stations.size() - 1):
		var middle := (stations[i] + stations[i + 1]) * 0.5
		var slope: float = absf(_sample(roof, stations[i]) - _sample(roof, stations[i + 1])) / maxf(stations[i] - stations[i + 1], 0.001)
		var pillar := false
		for value in car.pillars:
			pillar = pillar or absf(middle - value) < 0.036
		for side in [1.0, -1.0]:
			for k in range(6):
				var color := PAINT
				var surface := Vector2(0.28, 0.35)
				var group := 3
				var windscreen: bool = slope > 0.36 and (middle > glass_front - 0.05 or middle < car.pillars[2] - 0.02)
				if k >= 4 and windscreen:
					color = GLASS
				elif k == 1 and not pillar:
					var tall: float = rings[i][3].y - rings[i][0].y
					if tall > 0.13 and not (van and middle < car.pillars[1]):
						color = GLASS
				elif k in [0, 2] and not (van and middle < car.pillars[1]) and not police:
					color = PAINT
				if color == GLASS:
					surface = Vector2(0.05, 0.0)
					group = 4
				var a: Vector3 = rings[i][k]
				var b: Vector3 = rings[i + 1][k]
				var c: Vector3 = rings[i + 1][k + 1]
				var d: Vector3 = rings[i][k + 1]
				if side < 0.0:
					var f := Vector3(-1, 1, 1)
					_quad(a * f, b * f, c * f, d * f, color, surface, 0.0, group)
				else:
					_quad(d, c, b, a, color, surface, 0.0, group)


func _wheel(center: Vector3, radius: float, side: float) -> void:
	var from := positions.size()
	var tyre := Color(0.03, 0.03, 0.032, 0.0)
	var alloy := Color(0.5, 0.51, 0.53, 0.0)
	var segments := 24
	# [radius factor, x offset] rings from the inner edge to the hub.
	var profile := [[0.93, -0.11], [1.0, -0.085], [1.0, 0.085], [0.95, 0.108], [0.72, 0.112], [0.69, 0.098], [0.62, 0.055], [0.2, 0.065], [0.0, 0.085]]
	for s in segments:
		var a0 := TAU * s / segments
		var a1 := TAU * (s + 1) / segments
		for k in range(profile.size() - 1):
			var p0: Array = profile[k]
			var p1: Array = profile[k + 1]
			var color := tyre
			var surface := Vector2(0.9, 0.0)
			if k >= 4:
				color = alloy
				surface = Vector2(0.3, 0.75)
				# Five spokes with dark gaps between them.
				if k == 6 and fposmod(float(s) / segments * 5.0, 1.0) > 0.42:
					color = Color(0.03, 0.03, 0.03, 0.0)
					surface = Vector2(0.8, 0.0)
			var points := []
			for q in [[p0, a0], [p0, a1], [p1, a1], [p1, a0]]:
				points.append(center + Vector3(side * q[0][1], cos(q[1]) * radius * q[0][0], sin(q[1]) * radius * q[0][0]))
			if side > 0.0:
				_quad(points[3], points[2], points[1], points[0], color, surface, 0.0, 10 + k)
			else:
				_quad(points[0], points[1], points[2], points[3], color, surface, 0.0, 10 + k)
	for i in range(from, positions.size()):
		wheels[i * 4] = center.x
		wheels[i * 4 + 1] = center.y
		wheels[i * 4 + 2] = center.z
		wheels[i * 4 + 3] = 1.0


func _mirror(center: Vector3, _side: float) -> void:
	_box(center, Vector3(0.085, 0.06, 0.05), PAINT, 0.0)


func _box(center: Vector3, half: Vector3, color: Color, light: float) -> void:
	for axis in 3:
		for sign in [-1.0, 1.0]:
			var n := Vector3.ZERO
			n[axis] = sign
			var u := Vector3.ZERO
			u[(axis + 1) % 3] = 1.0
			var v := n.cross(u)
			var o := center + n * half
			var du := u * half
			var dv := v * half
			_quad(o - du - dv, o - du + dv, o + du + dv, o + du - dv, color, Vector2(0.3, 0.2), light, 100)


func _commit(name: String) -> void:
	# Smooth normals inside a group unless the crease is sharp.
	var faces := PackedVector3Array()
	var shared := {}
	for t in range(0, positions.size(), 3):
		var n := (positions[t + 2] - positions[t]).cross(positions[t + 1] - positions[t])
		faces.append(n)
		for k in 3:
			var key := [positions[t + k].snapped(Vector3.ONE * 0.0005), 1 if smooth[t] <= 3 else smooth[t]]
			if not shared.has(key):
				shared[key] = []
			shared[key].append(t / 3)
	var normals := PackedVector3Array()
	for t in range(0, positions.size(), 3):
		var own := faces[t / 3]
		for k in 3:
			var sum := own
			if smooth[t] != 100:
				sum = Vector3.ZERO
				for other in shared[[positions[t + k].snapped(Vector3.ONE * 0.0005), 1 if smooth[t] <= 3 else smooth[t]]]:
					if faces[other].length_squared() > 0.0 and own.normalized().dot(faces[other].normalized()) > 0.62:
						sum += faces[other]
			normals.append(sum.normalized() if sum.length() > 0.0 else Vector3.UP)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = positions.duplicate()
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors.duplicate()
	arrays[Mesh.ARRAY_TEX_UV] = surfaces.duplicate()
	arrays[Mesh.ARRAY_TEX_UV2] = lights.duplicate()
	arrays[Mesh.ARRAY_CUSTOM0] = wheels.duplicate()
	var tool := SurfaceTool.new()
	tool.create_from_arrays(arrays)
	tool.set_custom_format(0, SurfaceTool.CUSTOM_RGBA_FLOAT)
	tool.index()
	arrays = tool.commit_to_arrays()
	var importer := ImporterMesh.new()
	importer.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, null, "", Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	importer.generate_lods(25.0, 60.0, [])
	var levels := {}
	for i in importer.get_surface_lod_count(0):
		levels[importer.get_surface_lod_size(0, i)] = importer.get_surface_lod_indices(0, i)
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], levels, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	ResourceSaver.save(mesh, OUT + "car_%s.mesh.res" % name, ResourceSaver.FLAG_COMPRESS)
	print(name, " tris ", arrays[Mesh.ARRAY_INDEX].size() / 3, " lods ", levels.size(), " ", mesh.get_aabb())
