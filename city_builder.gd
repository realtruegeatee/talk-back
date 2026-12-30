extends RefCounted

## Plans and builds 64 m city chunks: two crossing streets and four blocks.
## plan() is pure data and deterministic; mesh() may run on a worker thread.

const Mesher = preload("res://city_mesher.gd")
const Facade = preload("res://facade.gd")

const SIZE := 64.0
const HALF := 32.0
const ROAD := 4.0
const WALK := 8.0
const CURB := 0.12
const SEED := 19770217
const LANE := 1.2
const PARKED := 3.1

const ASPHALT := 0
const PAVING := 1
const STONE := 2
const GRASS := 3
const PLAZA := 13
const TAR := 15
const PAINT := 19

const PASTELS := [Color(0.95, 0.80, 0.52), Color(0.80, 0.56, 0.45), Color(0.66, 0.76, 0.66), Color(0.92, 0.92, 0.86), Color(0.84, 0.76, 0.58), Color(0.58, 0.68, 0.78), Color(0.90, 0.72, 0.60), Color(0.74, 0.74, 0.72)]
const STONES := [Color(0.80, 0.76, 0.69), Color(0.70, 0.67, 0.62), Color(0.88, 0.86, 0.81), Color(0.56, 0.50, 0.44)]
const FRAMES := [Color(0.90, 0.89, 0.85), Color(0.07, 0.075, 0.08), Color(0.17, 0.22, 0.20), Color(0.30, 0.19, 0.12)]
const DOORS := [Color(0.30, 0.10, 0.08), Color(0.08, 0.18, 0.16), Color(0.12, 0.16, 0.28), Color(0.36, 0.22, 0.12), Color(0.08, 0.08, 0.09)]
const PAINTS := [Color(0.62, 0.64, 0.66), Color(0.08, 0.085, 0.09), Color(0.80, 0.80, 0.78), Color(0.07, 0.13, 0.26), Color(0.42, 0.05, 0.04), Color(0.22, 0.24, 0.25), Color(0.12, 0.22, 0.17), Color(0.55, 0.47, 0.36)]


## Height of the walkable ground; `world` is relative to the city, not the floating origin.
static func ground_height(world: Vector3) -> float:
	var x := absf(fposmod(world.x + HALF, SIZE) - HALF)
	var z := absf(fposmod(world.z + HALF, SIZE) - HALF)
	return clampf((minf(x, z) - ROAD) / 0.2, 0.0, 1.0) * CURB


## "road", "grass" or "stone" below a point of a planned chunk, for footsteps.
static func surface_at(plan_data: Dictionary, local: Vector3) -> String:
	if minf(absf(local.x), absf(local.z)) < ROAD:
		return "road"
	if minf(absf(local.x), absf(local.z)) < WALK:
		return "stone"
	for block in plan_data.get("blocks", []):
		if signf(local.x) == block.sx and signf(local.z) == block.sz:
			return "grass" if block.kind == "park" else "stone"
	return "stone"


# ---------------------------------------------------------------- planning

static func plan(key: Vector2i) -> Dictionary:
	var random := RandomNumberGenerator.new()
	random.seed = SEED + key.x * 73856093 + key.y * 19349663
	var data := {"key": key, "blocks": [], "props": [], "cars": [], "seats": [], "crowd": [], "palms": random.randf() < 0.6}
	var center := key == Vector2i.ZERO
	if center:
		data.palms = true
	var height := random.randi_range(0, 3)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var roll := random.randf()
			var kind := "houses" if roll < 0.74 else ("park" if roll < 0.90 else "plaza")
			if center:
				kind = "plaza" if sx > 0.0 and sz > 0.0 else "houses"
			var block := {"sx": sx, "sz": sz, "kind": kind, "houses": []}
			if kind == "houses":
				_plan_houses(block, random, 1 if center else height)
				if center and sx < 0.0 and sz < 0.0:
					# The police station stands where the player is released.
					block.houses[1].station = true
					block.houses[1].shop = true
			data.blocks.append(block)
			_plan_street(data, block, random)
			_plan_yard(data, block, random)
	for i in 7:
		var along := random.randf_range(8.0, 30.0) * (-1.0 if random.randf() < 0.5 else 1.0)
		var across := random.randf_range(5.3, 6.8) * (-1.0 if i % 2 == 0 else 1.0)
		data.crowd.append(Vector3(along, CURB, across) if random.randf() < 0.5 else Vector3(across, CURB, along))
	return data


static func _plan_houses(block: Dictionary, random: RandomNumberGenerator, height: int) -> void:
	var cut_x := random.randf_range(18.5, 21.5)
	var cut_z := random.randf_range(18.5, 21.5)
	var deep_a := random.randf_range(18.0, 21.0)
	var deep_b := random.randf_range(18.0, 21.0)
	# Distances from the crossing: corner house, one along each street.
	for lot in [[WALK, WALK, cut_x, cut_z, "xz"], [cut_x, WALK, HALF, deep_a, "x"], [WALK, cut_z, deep_b, HALF, "z"]]:
		var house := _style(random, height)
		var x0: float = lot[0] * block.sx
		var x1: float = lot[2] * block.sx
		var z0: float = lot[1] * block.sz
		var z1: float = lot[3] * block.sz
		house.rect = Rect2(minf(x0, x1), minf(z0, z1), absf(x1 - x0), absf(z1 - z0))
		house.fronts = lot[4]
		block.houses.append(house)


static func _style(random: RandomNumberGenerator, height: int) -> Dictionary:
	var low: int = [2, 3, 4, 6][height]
	var high: int = [4, 5, 7, 11][height]
	var floors := random.randi_range(low, high)
	var pick := random.randf()
	var style := "brick" if pick < 0.42 else ("stucco" if pick < 0.74 else "modern")
	if floors > 7:
		style = "office" if random.randf() < 0.7 else "modern"
	var house := {
		"style": style, "floors": floors, "seed": random.randi(), "shop": random.randf() < 0.72,
		"trim": STONES[random.randi() % STONES.size()], "frame": FRAMES[random.randi() % FRAMES.size()], "door": DOORS[random.randi() % DOORS.size()],
		"ground": 4.3, "storey": 3.2, "bay": 2.7, "window": Vector2(1.15, 1.75), "sill": 0.8, "recess": 0.18, "tint": Color.WHITE,
		"balcony": 1.0 if random.randf() < 0.5 else 0.0, "stagger": random.randi() % 2, "wall": 4
	}
	var dirt := random.randf_range(0.86, 1.04)
	match style:
		"brick":
			house.wall = [4, 5, 6, 7, 8, 9, 5, 4][random.randi() % 8]
			house.tint = Color(dirt, dirt, dirt)
			house.bay = random.randf_range(2.3, 2.9)
		"stucco":
			house.wall = 10
			house.tint = PASTELS[random.randi() % PASTELS.size()] * Color(dirt, dirt, dirt)
			house.window = Vector2(1.2, 2.1)
			house.sill = 0.35
			house.bay = random.randf_range(2.6, 3.2)
		"modern":
			house.wall = [11, 2, 12, 11][random.randi() % 4]
			house.tint = Color(dirt, dirt, dirt) if house.wall != 2 else Color(0.86, 0.85, 0.82)
			house.window = Vector2(2.3, 1.7)
			house.bay = random.randf_range(3.1, 3.7)
			house.recess = 0.12
			house.frame = FRAMES[1]
		"office":
			house.wall = 12 if random.randf() < 0.5 else 11
			house.tint = Color(0.80, 0.84, 0.88)
			house.window = Vector2(2.75, 2.75)
			house.sill = 0.45
			house.storey = 3.6
			house.bay = 3.05
			house.recess = 0.07
			house.frame = FRAMES[1]
	return house


static func top_of(house: Dictionary) -> float:
	return house.ground + house.storey * (house.floors - 1)


static func _put(data: Dictionary, kind: String, x: float, z: float, yaw: float = 0.0, scale: float = 1.0) -> void:
	data.props.append([kind, Vector3(x, CURB, z), yaw, scale])


## Kerbside furniture and parked cars on both streets of one block.
static func _plan_street(data: Dictionary, block: Dictionary, random: RandomNumberGenerator) -> void:
	var sx: float = block.sx
	var sz: float = block.sz
	_put(data, "signal", sx * 4.55, sz * 8.6, 0.0 if sz > 0.0 else PI)
	data.props[-1].append(1)
	_put(data, "signal", sx * 8.6, sz * 4.55, PI / 2.0 if sx > 0.0 else -PI / 2.0)
	data.props[-1].append(0)
	for axis in 2:
		var tree := "palm" if data.palms == (axis == 0) else "tree"
		for d in [12.0, 28.0]:
			_kerb(data, "lamp", axis, d, sx, sz, 0.0)
		for d in [16.0, 24.0]:
			if random.randf() < 0.85:
				_kerb(data, tree, axis, d + random.randf_range(-0.6, 0.6), sx, sz, random.randf() * TAU, random.randf_range(0.85, 1.15))
		_kerb(data, ["hydrant", "trash", "utility", "hydrant", "bin_bags"][random.randi() % 5], axis, random.randf_range(18.5, 21.5), sx, sz, 0.0)
		if random.randf() < 0.6:
			_kerb(data, ["trash", "bin_bags", "utility"][random.randi() % 3], axis, 30.0, sx, sz, 0.0)
		for i in 3:
			if random.randf() < 0.55:
				var d := 14.8 + i * 6.1 + random.randf_range(-0.3, 0.3)
				var kind: String = ["sedan", "hatch", "suv", "sedan", "hatch", "van"][random.randi() % 6]
				var paint: Color = PAINTS[random.randi() % PAINTS.size()]
				if axis == 0:
					data.cars.append([kind, Vector3(sx * d, 0, sz * PARKED), PI / 2.0 if sz > 0.0 else -PI / 2.0, paint])
				else:
					data.cars.append([kind, Vector3(sx * PARKED, 0, sz * d), 0.0 if sx < 0.0 else PI, paint])
	if random.randf() < 0.5:
		_put(data, "manhole", sx * random.randf_range(10, 28), sz * 1.4)
		data.props[-1][1].y = 0.0


static func _kerb(data: Dictionary, kind: String, axis: int, along: float, sx: float, sz: float, yaw: float, scale: float = 1.0) -> void:
	var off := 4.62
	if kind == "lamp":
		yaw = 0.0 if axis == 1 else PI / 2.0
	if axis == 0:
		_put(data, kind, sx * along, sz * off, yaw, scale)
	else:
		_put(data, kind, sx * off, sz * along, yaw + PI / 2.0, scale)


static func _plan_yard(data: Dictionary, block: Dictionary, random: RandomNumberGenerator) -> void:
	var sx: float = block.sx
	var sz: float = block.sz
	var face_x := PI if sz > 0.0 else 0.0 # looks at the street along x
	match block.kind:
		"houses":
			# A bench or a few cafe tables in front of the houses.
			var x := sx * random.randf_range(13.0, 17.0)
			if random.randf() < 0.5:
				data.seats.append(["bench", Vector3(x, CURB, sz * 7.45), face_x])
			else:
				data.seats.append(["cafe", Vector3(x, CURB, sz * 7.35), face_x])
			if random.randf() < 0.6:
				_put(data, "planter", sx * 7.5, sz * random.randf_range(12.0, 28.0), PI / 2.0)
		"park":
			for i in 11:
				var px := random.randf_range(10.5, 30.5)
				var pz := random.randf_range(10.5, 30.5)
				if absf(px - pz) > 3.2:
					_put(data, "tree" if random.randf() < 0.7 else "palm", sx * px, sz * pz, random.randf() * TAU, random.randf_range(0.9, 1.45))
			for i in 9:
				var px := random.randf_range(9.5, 31.0)
				var pz := random.randf_range(9.5, 31.0)
				if absf(px - pz) > 2.6:
					_put(data, "shrub", sx * px, sz * pz, random.randf() * TAU, random.randf_range(0.8, 1.3))
			data.seats.append(["bench", Vector3(sx * 15.0, CURB, sz * 9.2), face_x])
			data.seats.append(["bench", Vector3(sx * 24.0, CURB, sz * 9.2), face_x])
			_put(data, "trash", sx * 12.6, sz * 9.2)
		"plaza":
			for px in [11.5, 28.5]:
				for pz in [11.5, 28.5]:
					_put(data, "palm", sx * px, sz * pz, random.randf() * TAU, 1.1)
			for i in 4:
				_put(data, "planter", sx * (14.0 + i * 4.0), sz * 13.2)
			data.seats.append(["cafe", Vector3(sx * 15.5, CURB, sz * 10.4), face_x])
			data.seats.append(["cafe", Vector3(sx * 21.0, CURB, sz * 10.4), face_x])
			data.seats.append(["bench", Vector3(sx * 26.0, CURB, sz * 9.0), face_x])


# ---------------------------------------------------------------- meshes

## Returns {"ground": Mesh, "blocks": [{"solid", "glass", "boxes"}]}.
static func mesh(data: Dictionary) -> Dictionary:
	var result := {"ground": null, "blocks": []}
	var streets := Mesher.new()
	_streets(streets, data)
	for block in data.blocks:
		_yard(streets, block)
		if block.kind != "houses":
			continue
		var solid := Mesher.new()
		var glass := Mesher.new()
		var facade := Facade.new(solid, glass)
		for house in block.houses:
			_house(solid, facade, house, block)
		result.blocks.append({"solid": _commit(solid), "glass": _commit(glass)})
	result.ground = _commit(streets)
	return result


static func _commit(buffer: Mesher) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, buffer.arrays(), [], {}, Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
	return mesh


static func _streets(m: Mesher, data: Dictionary) -> void:
	var white := Color(0.86, 0.86, 0.83)
	var yellow := Color(0.86, 0.62, 0.16)
	var road := Color(1, 1, 1)
	# Asphalt in strips so the gutters can be darker.
	m.ground(-ROAD, -ROAD, ROAD, ROAD, 0.0, ASPHALT, road)
	for s in [-1.0, 1.0]:
		var a := minf(s * ROAD, s * HALF)
		var b := maxf(s * ROAD, s * HALF)
		for strip in [[-4.0, -3.72, 0.72], [-3.72, 3.72, 1.0], [3.72, 4.0, 0.72]]:
			var tint := Color(strip[2], strip[2], strip[2])
			m.ground(a, strip[0], b, strip[1], 0.0, ASPHALT, tint)
			m.ground(strip[0], a, strip[1], b, 0.0, ASPHALT, tint)
		# Zebra crossings in line with the sidewalks, stop lines, centre dashes.
		for i in 8:
			var o := -3.75 + i
			m.ground(minf(s * 4.75, s * 7.25), o, maxf(s * 4.75, s * 7.25), o + 0.5, 0.014, PAINT, white)
			m.ground(o, minf(s * 4.75, s * 7.25), o + 0.5, maxf(s * 4.75, s * 7.25), 0.014, PAINT, white)
		m.ground(minf(s * 8.1, s * 8.45), 0.15 if s < 0.0 else -3.7, maxf(s * 8.1, s * 8.45), 3.7 if s < 0.0 else -0.15, 0.014, PAINT, white)
		m.ground(-3.7 if s < 0.0 else 0.15, minf(s * 8.1, s * 8.45), -0.15 if s < 0.0 else 3.7, maxf(s * 8.1, s * 8.45), 0.014, PAINT, white)
		for i in 8:
			var o: float = 9.2 + i * 3.0
			m.ground(minf(s * o, s * (o + 1.6)), -0.06, maxf(s * o, s * (o + 1.6)), 0.06, 0.014, PAINT, yellow)
			m.ground(-0.06, minf(s * o, s * (o + 1.6)), 0.06, maxf(s * o, s * (o + 1.6)), 0.014, PAINT, yellow)
	# Repaired patches.
	var random := RandomNumberGenerator.new()
	random.seed = hash(data.key)
	for i in 5:
		var x := random.randf_range(-28, 26)
		var z := random.randf_range(-3.2, 1.2)
		var w := random.randf_range(1.2, 3.4)
		var shade := random.randf_range(0.66, 0.86)
		if i % 2 == 0:
			m.ground(x, z, x + w, z + random.randf_range(0.8, 1.8), 0.006, ASPHALT, Color(shade, shade, shade))
		else:
			m.ground(z, x, z + random.randf_range(0.8, 1.8), x + w, 0.006, ASPHALT, Color(shade, shade, shade))
	for block in data.blocks:
		_sidewalk(m, block.sx, block.sz)


static func _sidewalk(m: Mesher, sx: float, sz: float) -> void:
	var paving := Color(1, 1, 1)
	var curb := Color(0.70, 0.69, 0.66)
	# [near x, near z, far x, far z] as distances from the crossing.
	for r in [
		[ROAD, ROAD, HALF, 4.22, STONE, curb], [ROAD, 4.22, 4.22, HALF, STONE, curb],
		[4.22, 4.22, HALF, 7.2, PAVING, paving], [4.22, 7.2, 7.2, HALF, PAVING, paving],
		[7.2, 7.2, HALF, WALK, PAVING, Color(0.93, 0.93, 0.93, 0.7)], [7.2, WALK, WALK, HALF, PAVING, Color(0.93, 0.93, 0.93, 0.7)]
	]:
		m.ground(minf(sx * r[0], sx * r[2]), minf(sz * r[1], sz * r[3]), maxf(sx * r[0], sx * r[2]), maxf(sz * r[1], sz * r[3]), CURB, r[4], r[5])
	var length := HALF - ROAD
	var face := Color(0.60, 0.59, 0.57, 0.8)
	var n_z := Vector3(0, 0, -sz)
	var u_z := Vector3.UP.cross(n_z)
	var from := Vector3(sx * (ROAD if u_z.x * sx > 0.0 else HALF), 0, sz * ROAD)
	m.wall(from, u_z, n_z, 0, length, 0, CURB, 0, STONE, face)
	var n_x := Vector3(-sx, 0, 0)
	var u_x := Vector3.UP.cross(n_x)
	from = Vector3(sx * ROAD, 0, sz * (ROAD if u_x.z * sz > 0.0 else HALF))
	m.wall(from, u_x, n_x, 0, length, 0, CURB, 0, STONE, face)


static func _span(block: Dictionary, x0: float, z0: float, x1: float, z1: float) -> Rect2:
	return Rect2(minf(block.sx * x0, block.sx * x1), minf(block.sz * z0, block.sz * z1), x1 - x0, z1 - z0)


static func _yard(m: Mesher, block: Dictionary) -> void:
	var whole := _span(block, WALK, WALK, HALF, HALF)
	match block.kind:
		"houses":
			m.ground(whole.position.x, whole.position.y, whole.end.x, whole.end.y, CURB - 0.01, TAR, Color(0.8, 0.8, 0.8))
		"plaza":
			m.ground(whole.position.x, whole.position.y, whole.end.x, whole.end.y, CURB, PLAZA, Color(1, 1, 1))
			var inner := _span(block, 16.0, 16.0, 24.0, 24.0)
			_fountain(m, inner.get_center())
		"park":
			var path := Color(0.95, 0.88, 0.78)
			m.ground(whole.position.x, whole.position.y, whole.end.x, whole.end.y, CURB - 0.005, GRASS, Color(1, 1, 1))
			# Winding path from corner to corner.
			var steps := 14
			for i in steps:
				var a := lerpf(WALK, HALF, float(i) / steps)
				var b := lerpf(WALK, HALF, float(i + 1) / steps)
				var bend := sin(PI * i / steps) * 1.4
				var next := sin(PI * (i + 1) / steps) * 1.4
				var p := Vector3(block.sx * a, CURB + 0.012, block.sz * (a + bend))
				var q := Vector3(block.sx * b, CURB + 0.012, block.sz * (b + next))
				var side := (q - p).cross(Vector3.UP).normalized() * 1.1
				if side.cross(q - p).y > 0.0:
					side = -side
				m.quad(p + side, q + side, q - side, p - side, Vector3.UP, Vector3.RIGHT, Vector2(a, 0) / 2.0, Vector2(b, 2.2) / 2.0, PLAZA, path)
			# Low wall with an opening towards the crossing.
			for axis in 2:
				var r := _span(block, 11.0, WALK, HALF, 8.3) if axis == 0 else _span(block, WALK, 11.0, 8.3, HALF)
				m.block(r.position.x, r.position.y, r.end.x, r.end.y, CURB, CURB + 0.45, STONE, Color(0.72, 0.69, 0.63))


static func _fountain(m: Mesher, center: Vector2) -> void:
	var sides := 20
	var stone := Color(0.74, 0.72, 0.67)
	for ring in [[2.9, 2.6, 0.55], [0.55, 0.0, 1.25]]:
		for i in sides:
			var a := Vector2.from_angle(TAU * i / sides)
			var b := Vector2.from_angle(TAU * (i + 1) / sides)
			var outer_a := Vector3(center.x + a.x * ring[0], 0, center.y + a.y * ring[0])
			var outer_b := Vector3(center.x + b.x * ring[0], 0, center.y + b.y * ring[0])
			var inner_a := Vector3(center.x + a.x * ring[1], 0, center.y + a.y * ring[1])
			var inner_b := Vector3(center.x + b.x * ring[1], 0, center.y + b.y * ring[1])
			var top: Vector3 = Vector3.UP * (CURB + ring[2])
			var n := Vector3(a.x + b.x, 0, a.y + b.y).normalized()
			m.quad(outer_b + top, outer_a + top, outer_a, outer_b, n, (outer_a - outer_b).normalized(), Vector2.ZERO, Vector2(0.3, 0.2), STONE, stone)
			m.quad(inner_a + top, inner_b + top, outer_b + top, outer_a + top, Vector3.UP, (inner_b - inner_a).normalized() if ring[1] > 0.0 else Vector3.RIGHT, Vector2.ZERO, Vector2(0.3, 0.1), STONE, stone)
			if ring[1] > 0.0:
				m.quad(inner_a + top, inner_b + top, inner_b, inner_a, -n, (inner_b - inner_a).normalized(), Vector2.ZERO, Vector2(0.3, 0.2), STONE, stone * Color(0.8, 0.8, 0.8))
				var water := Vector3(center.x, CURB + 0.4, center.y)
				m.quad(water, inner_a + Vector3.UP * (CURB + 0.4), inner_b + Vector3.UP * (CURB + 0.4), water, Vector3.UP, Vector3.RIGHT, Vector2.ZERO, Vector2(0.4, 0.4), 12, Color(0.35, 0.75, 0.82))


static func _house(m: Mesher, facade: Facade, house: Dictionary, block: Dictionary) -> void:
	var r: Rect2 = house.rect
	var y := Vector3(0, CURB, 0)
	# Each side: foot, right, outwards, width, faces a street?
	var sides := [
		[Vector3(r.position.x, 0, r.end.y), Vector3.RIGHT, Vector3.BACK, r.size.x, block.sz < 0.0 and house.fronts.contains("x")],
		[Vector3(r.end.x, 0, r.position.y), Vector3.LEFT, Vector3.FORWARD, r.size.x, block.sz > 0.0 and house.fronts.contains("x")],
		[Vector3(r.end.x, 0, r.end.y), Vector3.FORWARD, Vector3.RIGHT, r.size.y, block.sx < 0.0 and house.fronts.contains("z")],
		[Vector3(r.position.x, 0, r.position.y), Vector3.BACK, Vector3.LEFT, r.size.y, block.sx > 0.0 and house.fronts.contains("z")]
	]
	for i in 4:
		var side: Array = sides[i]
		if side[4] or not _is_party_wall(house, block, side):
			facade.build(side[0] + y, side[1], side[2], side[3], house, side[4], i)
		else:
			# Shared wall: no windows, only what sticks out above the neighbour is seen.
			m.wall(side[0] + y, side[1], side[2], 0, side[3], 0, top_of(house) + 0.94, 0, house.wall, house.tint * Color(0.92, 0.92, 0.92), 0.7)
			m.wall(side[0] + y + side[1] * side[3] - side[2] * 0.24, -side[1], -side[2], 0, side[3], top_of(house), top_of(house) + 0.94, 0, STONE, Color(0.5, 0.5, 0.48))
	_roof(m, house)


static func _is_party_wall(house: Dictionary, block: Dictionary, side: Array) -> bool:
	var r: Rect2 = house.rect
	var middle: Vector3 = side[0] + side[1] * side[3] * 0.5 + side[2] * 0.6
	for other in block.houses:
		if other != house and other.rect.has_point(Vector2(middle.x, middle.z)):
			return true
	# Walls on the chunk border meet the next chunk's houses.
	return absf(middle.x) > HALF or absf(middle.z) > HALF


static func _roof(m: Mesher, house: Dictionary) -> void:
	var r: Rect2 = house.rect
	var top := top_of(house) + CURB
	m.ground(r.position.x, r.position.y, r.end.x, r.end.y, top + 0.02, TAR, Color(0.72, 0.71, 0.69))
	var random := RandomNumberGenerator.new()
	random.seed = house.seed
	var c := r.get_center()
	m.block(c.x - 1.6, c.y - 1.3, c.x + 1.6, c.y + 1.3, top, top + 2.6, house.wall, house.tint)
	for i in random.randi_range(1, 4):
		var x := random.randf_range(r.position.x + 1.5, r.end.x - 2.5)
		var z := random.randf_range(r.position.y + 1.5, r.end.y - 2.5)
		m.block(x, z, x + random.randf_range(0.8, 1.6), z + random.randf_range(0.7, 1.2), top, top + random.randf_range(0.7, 1.4), 18, Color(0.66, 0.67, 0.67))
	if house.style == "brick" and random.randf() < 0.5:
		_water_tank(m, Vector3(r.position.x + r.size.x * 0.75, top, r.position.y + r.size.y * 0.3))


static func _water_tank(m: Mesher, foot: Vector3) -> void:
	var wood := Color(0.42, 0.30, 0.21)
	for x in [-0.9, 0.9]:
		for z in [-0.9, 0.9]:
			m.block(foot.x + x - 0.07, foot.z + z - 0.07, foot.x + x + 0.07, foot.z + z + 0.07, foot.y, foot.y + 1.8, STONE, Color(0.12, 0.12, 0.12))
	for i in 14:
		var a := Vector2.from_angle(TAU * i / 14.0) * 1.35
		var b := Vector2.from_angle(TAU * (i + 1) / 14.0) * 1.35
		var p := foot + Vector3(a.x, 1.8, a.y)
		var q := foot + Vector3(b.x, 1.8, b.y)
		var n := Vector3(a.x + b.x, 0, a.y + b.y).normalized()
		var t := (p - q).normalized()
		m.quad(q + Vector3.UP * 2.6, p + Vector3.UP * 2.6, p, q, n, t, Vector2(i, 0) * 0.3, Vector2(i + 1, 4) * 0.3, 18, wood)
		var tip := foot + Vector3.UP * 5.4
		m.quad(tip, tip, p + Vector3.UP * 2.6, q + Vector3.UP * 2.6, (n + Vector3.UP).normalized(), t, Vector2.ZERO, Vector2(0.2, 0.4), STONE, Color(0.25, 0.22, 0.2))


## One cheap mesh for blocks too far away to need windows.
static func skyline(data: Dictionary) -> ArrayMesh:
	var m := Mesher.new()
	m.ground(-HALF, -HALF, HALF, HALF, 0.04, 0, Color(0.50, 0.49, 0.47, 0))
	m.ground(-HALF, -ROAD, HALF, ROAD, 0.10, 0, Color(0.10, 0.10, 0.105, 0))
	m.ground(-ROAD, -HALF, ROAD, HALF, 0.10, 0, Color(0.10, 0.10, 0.105, 0))
	var base := [0, 0, 0, 0, Color(0.36, 0.15, 0.09), Color(0.20, 0.10, 0.085), Color(0.13, 0.06, 0.05), Color(0.27, 0.17, 0.12), Color(0.42, 0.30, 0.17), Color(0.58, 0.53, 0.47), Color(0.70, 0.66, 0.62), Color(0.38, 0.36, 0.31), Color(0.15, 0.155, 0.155)]
	base[2] = Color(0.72, 0.71, 0.68)
	for block in data.blocks:
		if block.kind != "houses":
			var r := _span(block, WALK, WALK, HALF, HALF)
			m.ground(r.position.x, r.position.y, r.end.x, r.end.y, 0.12, 0, Color(0.13, 0.17, 0.06, 0) if block.kind == "park" else Color(0.3, 0.25, 0.2, 0))
			continue
		for house in block.houses:
			var tint: Color = base[house.wall] * house.tint
			tint.a = 1.0
			var r: Rect2 = house.rect
			var from := m.vertex.size()
			var top := top_of(house) + CURB + 0.9
			m.ground(r.position.x, r.position.y, r.end.x, r.end.y, top, 0, Color(0.20, 0.195, 0.19, 0))
			for side in [[Vector3(r.position.x, 0, r.end.y), Vector3.RIGHT, Vector3.BACK, r.size.x], [Vector3(r.end.x, 0, r.position.y), Vector3.LEFT, Vector3.FORWARD, r.size.x], [Vector3(r.end.x, 0, r.end.y), Vector3.FORWARD, Vector3.RIGHT, r.size.y], [Vector3(r.position.x, 0, r.position.y), Vector3.BACK, Vector3.LEFT, r.size.y]]:
				var o: Vector3 = side[0]
				var u: Vector3 = side[1]
				var w: float = side[3]
				m.quad(o + u * 0 + Vector3.UP * top, o + u * w + Vector3.UP * top, o + u * w, o, side[2], u, Vector2(0, top - house.ground - CURB), Vector2(w, -house.ground - CURB), 0, tint)
			var bays := Vector2(house.bay, house.storey)
			for i in range(from, m.vertex.size()):
				m.uv2[i] = bays
	return _commit(m)
