extends RefCounted

## Shared meshes and materials of the city. Identical mesh + material pairs are
## drawn as one instanced batch, so everything here is created exactly once.

const FOLDER := "res://assets/world/"
const ROUGHNESS := [0.88, 0.86, 0.80, 0.95, 0.86, 0.84, 0.80, 0.86, 0.88, 0.80, 0.86, 0.82, 0.45, 0.84, 0.95, 0.92, 0.45, 0.55, 0.45, 0.70]
## Collision boxes (half size x/z, height); things without one can be walked through.
const SOLID := {
	"lamp": Vector3(0.14, 3.0, 0.14), "signal": Vector3(0.1, 3.7, 0.1), "palm": Vector3(0.2, 3.0, 0.2), "tree": Vector3(0.18, 3.0, 0.18),
	"hydrant": Vector3(0.16, 0.8, 0.16), "trash": Vector3(0.28, 0.95, 0.28), "utility": Vector3(0.28, 1.2, 0.23), "planter": Vector3(0.78, 0.72, 0.35),
	"bin_bags": Vector3(0.4, 0.5, 0.3)
}
const PARTS := {
	"palm": ["palm_trunk", "palm_leaves"], "tree": ["tree_trunk", "tree_leaves"], "shrub": ["shrub_leaves"], "bin_bags": ["bag"], "planter": ["planter", "planter_leaves"]
}

static var meshes := {}
static var materials := {}


static func mesh(name: String) -> Mesh:
	if not meshes.has(name):
		var file := name
		if name in ["shrub_leaves", "planter_leaves"]:
			file = "tree_leaves"
		meshes[name] = load(FOLDER + file + ".mesh.res")
	return meshes[name]


static func material(name: String) -> Material:
	if materials.has(name):
		return materials[name]
	var result: Material
	match name:
		"city":
			var shader := ShaderMaterial.new()
			shader.shader = load(FOLDER + "city.gdshader")
			shader.set_shader_parameter("color_map", load(FOLDER + "city_color.webp"))
			shader.set_shader_parameter("normal_map", load(FOLDER + "city_normal.webp"))
			shader.set_shader_parameter("roughness_of", PackedFloat32Array(ROUGHNESS))
			result = shader
		"glass", "skyline", "car", "signal":
			var shader := ShaderMaterial.new()
			shader.shader = load(FOLDER + name + ".gdshader")
			result = shader
		"palm_leaves", "tree_leaves", "shrub_leaves", "planter_leaves":
			var shader := ShaderMaterial.new()
			shader.shader = load(FOLDER + "leaf.gdshader")
			shader.set_shader_parameter("color_map", load(FOLDER + ("frond.webp" if name == "palm_leaves" else "leaves.webp")))
			shader.set_shader_parameter("sway", 1.0 if name == "palm_leaves" else 0.5)
			if name in ["shrub_leaves", "planter_leaves"]:
				shader.set_shader_parameter("tint", Color(0.72, 0.86, 0.62))
			result = shader
		"palm_trunk", "tree_trunk":
			result = material("city")
		"bench":
			var painted := StandardMaterial3D.new()
			painted.vertex_color_use_as_albedo = true
			painted.roughness = 0.62
			result = painted
		_:
			var standard := StandardMaterial3D.new()
			standard.albedo_texture = load(FOLDER + name + "_color.webp")
			standard.normal_enabled = true
			standard.normal_texture = load(FOLDER + name + "_normal.webp")
			standard.roughness = 0.35 if name == "bag" else 0.68
			result = standard
	materials[name] = result
	return result


static func instance(parent: Node3D, name: String, transform: Transform3D, range_end: float = 0.0) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh(name)
	node.material_override = material("car" if name.begins_with("car_") else name)
	node.transform = transform
	node.visibility_range_end = range_end
	parent.add_child(node)
	return node


## Places a street prop; returns its box for the shared collision body or an empty box.
static func place(parent: Node3D, kind: String, position: Vector3, yaw: float, scale: float) -> AABB:
	var basis := Basis(Vector3.UP, yaw).scaled(Vector3.ONE * scale)
	for part in PARTS.get(kind, [kind]):
		var at := Transform3D(basis, position)
		var reach := 70.0
		if part == "shrub_leaves":
			at = Transform3D(basis.scaled(Vector3(0.42, 0.42, 0.42)), position - Vector3.UP * 1.45 * scale)
		elif part == "planter_leaves":
			at = Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE) * Basis.from_scale(Vector3(0.36, 0.3, 0.17)), position - Vector3.UP * 0.42)
		if kind in ["palm", "tree", "lamp", "signal"]:
			reach = 0.0
		var node := instance(parent, part, at, reach)
		if part in ["bag", "manhole", "hydrant"]:
			node.visibility_range_end = 45.0
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if part != "manhole" else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if kind == "bin_bags":
		for i in 2:
			instance(parent, "bag", Transform3D(Basis(Vector3.UP, yaw + 1.7 * (i + 1)).scaled(Vector3.ONE * (0.85 + 0.1 * i)), position + Vector3(0.42 - 0.8 * i, 0, 0.2 * i).rotated(Vector3.UP, yaw)), 45.0)
	if not SOLID.has(kind):
		return AABB()
	var size: Vector3 = SOLID[kind]
	var half := size * scale if kind in ["palm", "tree"] else size
	var box := AABB(Vector3(-half.x, 0, -half.z), Vector3(half.x * 2.0, size.y, half.z * 2.0))
	return Transform3D(Basis(Vector3.UP, yaw), position) * box


static func car(parent: Node3D, kind: String, position: Vector3, yaw: float, paint: Color) -> MeshInstance3D:
	var node := instance(parent, "car_" + kind, Transform3D(Basis(Vector3.UP, yaw), position), 140.0)
	node.set_instance_shader_parameter("paint", paint)
	return node


static func car_size(kind: String) -> Vector3:
	var bounds := mesh("car_" + kind).get_aabb()
	return Vector3(1.9, bounds.size.y, bounds.size.z)


static func box_shape(size: Vector3) -> BoxShape3D:
	var shape := BoxShape3D.new()
	shape.size = size
	return shape


## Static body with one box, registered as an obstacle.
static func solid(parent: Node3D, box: AABB, group: String = "world_props") -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = 3 # 1: everything solid, 2: also stops the camera
	add_box(body, box)
	parent.add_child(body)
	body.add_to_group(group)
	return body


static func add_box(body: PhysicsBody3D, box: AABB) -> void:
	var collider := CollisionShape3D.new()
	collider.shape = box_shape(box.size)
	collider.position = box.get_center()
	body.add_child(collider)
