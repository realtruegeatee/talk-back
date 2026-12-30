extends SceneTree

## Turns Poly Haven glTF models into single-surface meshes with LODs.
## godot --headless --path . --script res://tools/bake_props.gd -- --source=<folder of glTF folders>

const OUT := "res://assets/world/"
## name: [source, node name filter, forbidden words, offset, scale, triangle budget, texture stem]
const PROPS := {
	"lamp": ["street_lamp_01", "", [], Vector3.ZERO, 1.4, 2200, "street_lamp_01"],
	"hydrant": ["fire_hydrant", "", ["aged", "chain"], Vector3(0.3, 0, 0), 1.05, 1500, "fire_hydrant"],
	"trash": ["metal_trash_can", "", ["rust", "lid"], Vector3(-0.5, 0, 0), 1.05, 1200, "metal_trash_can"],
	"table": ["outdoor_table_chair_set_01", "table", ["chair_0"], Vector3(0.085, 0, 0.075), 1.0, 1800, "outdoor_table_chair_set_01_table"],
	"chair": ["outdoor_table_chair_set_01", "chair_02", [], Vector3(-0.07, 0, 0.5), 1.0, 2000, "outdoor_table_chair_set_01_chair"],
	"planter": ["planter_box_01", "", [], Vector3.ZERO, 1.7, 2500, "planter_box_01"],
	"utility": ["utility_box_01", "", [], Vector3.ZERO, 1.1, 1500, "utility_box_01"],
	"aircon": ["exterior_aircon_unit", "", ["rust"], Vector3(0.5, 0, 0), 1.0, 1500, "exterior_aircon_unit_01"],
	"manhole": ["water_manhole_cover", "", [], Vector3.ZERO, 1.1, 700, "water_manhole_cover"],
	"bag": ["trashbag", "", [], Vector3.ZERO, 1.0, 1200, "trashbag"]
}


func _initialize() -> void:
	var source := ""
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--source="):
			source = argument.trim_prefix("--source=")
	for name in PROPS:
		_bake(source, name, PROPS[name])
	_bench()
	quit()


## Slatted park bench: wooden boards on two cast frames, coloured per vertex.
func _bench() -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var wood := Color(0.30, 0.17, 0.09)
	var iron := Color(0.035, 0.04, 0.04)
	for i in 5:
		_bar(tool, Vector3(1.7, 0.032, 0.075), Vector3(0, 0.45 + 0.004 * i, 0.20 - i * 0.092), 0.0, wood * (0.85 + 0.08 * (i % 3)))
	for i in 4:
		_bar(tool, Vector3(1.7, 0.08, 0.03), Vector3(0, 0.56 + i * 0.095, -0.255 - i * 0.026), -0.27, wood * (0.82 + 0.09 * (i % 3)))
	for x in [-0.72, 0.0, 0.72]:
		_bar(tool, Vector3(0.05, 0.44, 0.05), Vector3(x, 0.22, 0.2), 0.0, iron)
		_bar(tool, Vector3(0.05, 0.92, 0.05), Vector3(x, 0.45, -0.27), -0.14, iron)
		_bar(tool, Vector3(0.05, 0.04, 0.5), Vector3(x, 0.42, -0.02), 0.0, iron)
	for x in [-0.8, 0.8]:
		_bar(tool, Vector3(0.05, 0.035, 0.46), Vector3(x, 0.66, 0.0), 0.0, iron)
		_bar(tool, Vector3(0.04, 0.22, 0.04), Vector3(x, 0.55, 0.2), 0.0, iron)
	tool.index()
	ResourceSaver.save(tool.commit(), OUT + "bench.mesh.res", ResourceSaver.FLAG_COMPRESS)


func _bar(tool: SurfaceTool, size: Vector3, position: Vector3, tilt: float, color: Color) -> void:
	var box := BoxMesh.new()
	box.size = size
	var part := SurfaceTool.new()
	part.create_from(box, 0)
	var arrays := part.commit_to_arrays()
	var tint := PackedColorArray()
	tint.resize(arrays[Mesh.ARRAY_VERTEX].size())
	color.a = 1.0
	tint.fill(color)
	arrays[Mesh.ARRAY_COLOR] = tint
	arrays[Mesh.ARRAY_TANGENT] = null
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	tool.append_from(mesh, 0, Transform3D(Basis(Vector3.RIGHT, tilt), position))


func _bake(source: String, name: String, data: Array) -> void:
	var folder := source.path_join(data[0])
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	assert(document.append_from_file(folder.path_join(data[0] + ".gltf"), state) == OK)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_collect(document.generate_scene(state), Transform3D.IDENTITY.scaled(Vector3.ONE * data[4]).translated_local(data[3]), data, tool)
	tool.index()
	tool.generate_tangents()
	var arrays := tool.commit_to_arrays()
	arrays[Mesh.ARRAY_COLOR] = null
	arrays[Mesh.ARRAY_TEX_UV2] = null
	var importer := ImporterMesh.new()
	importer.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays)
	importer.generate_lods(25.0, 60.0, [])
	var best: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var levels := {}
	for i in importer.get_surface_lod_count(0):
		var indices := importer.get_surface_lod_indices(0, i)
		if best.size() / 3 > data[5]:
			best = indices
		else:
			levels[importer.get_surface_lod_size(0, i)] = indices
	arrays[Mesh.ARRAY_INDEX] = best
	arrays = _compact(arrays, levels)
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], levels)
	ResourceSaver.save(mesh, OUT + name + ".mesh.res", ResourceSaver.FLAG_COMPRESS)
	for map in {"diff": "color", "nor_gl": "normal"}:
		var image := Image.load_from_file(folder.path_join("textures/%s_%s_1k.jpg" % [data[6], map]))
		image.resize(512, 512, Image.INTERPOLATE_LANCZOS)
		image.save_webp(OUT + name + ("_color.webp" if map == "diff" else "_normal.webp"), true, 0.88)
	print(name, " tris ", best.size() / 3, " lods ", levels.values().map(func(l: PackedInt32Array) -> int: return l.size() / 3), " ", mesh.get_aabb())


func _collect(node: Node, transform: Transform3D, data: Array, tool: SurfaceTool) -> void:
	if node is Node3D:
		transform = transform * node.transform
	if node is ImporterMeshInstance3D or node is MeshInstance3D:
		var label := String(node.name)
		var wanted: bool = data[1].is_empty() or label.contains(data[1])
		for word in data[2]:
			wanted = wanted and not label.contains(word)
		if wanted:
			var mesh: ArrayMesh = node.mesh.get_mesh() if node is ImporterMeshInstance3D else node.mesh
			for s in mesh.get_surface_count():
				if data[0] == "exterior_aircon_unit" and s > 0:
					continue
				tool.append_from(mesh, s, transform)
	for child in node.get_children():
		_collect(child, transform, data, tool)


## Drops vertices that only the discarded full-detail level used.
func _compact(arrays: Array, levels: Dictionary) -> Array:
	var remap := {}
	var order := PackedInt32Array()
	var lists: Array = [arrays[Mesh.ARRAY_INDEX]]
	lists.append_array(levels.values())
	for list in lists:
		for i in list:
			if not remap.has(i):
				remap[i] = order.size()
				order.append(i)
	var result := []
	result.resize(Mesh.ARRAY_MAX)
	for slot in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TEX_UV]:
		var from: Variant = arrays[slot]
		var to: Variant = PackedVector2Array() if slot == Mesh.ARRAY_TEX_UV else PackedVector3Array()
		for i in order:
			to.append(from[i])
		result[slot] = to
	var tangents := PackedFloat32Array()
	for i in order:
		for k in 4:
			tangents.append(arrays[Mesh.ARRAY_TANGENT][i * 4 + k])
	result[Mesh.ARRAY_TANGENT] = tangents
	var renumber := func(list: PackedInt32Array) -> PackedInt32Array:
		var out := PackedInt32Array()
		for i in list:
			out.append(remap[i])
		return out
	result[Mesh.ARRAY_INDEX] = renumber.call(arrays[Mesh.ARRAY_INDEX])
	for key in levels.keys():
		levels[key] = renumber.call(levels[key])
	return result
