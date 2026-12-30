extends SceneTree

## godot --headless --path . --script res://tools/bake_characters.gd -- --source=<rocketbox>/Assets/Avatars --cast=<list file>
## Writes assets/characters/<name>.res (skinned mesh with LODs, two surfaces:
## 0 = body+head atlas, 1 = alpha-tested hair) and <name>.rig.res.
## Raw geometry goes to --raw=<dir> for tools/bake_textures.py.

const Common = preload("res://tools/bake_common.gd")
const OUT := "res://assets/characters/"
const REFERENCE_HEIGHT := 0.90


func _initialize() -> void:
	var source := Common.argument("source")
	var raw := Common.argument("raw")
	DirAccess.make_dir_recursive_absolute(raw)
	DirAccess.make_dir_recursive_absolute(OUT)
	for line in FileAccess.get_file_as_string(Common.argument("cast")).split("\n", false):
		var name := line.get_file()
		_bake(name.to_lower(), "%s/%s/Export/%s.fbx" % [source, line, name], raw)
	quit()


func _bake(name: String, path: String, raw: String) -> void:
	var scene := Common.load_fbx(path)
	var skeleton := Common.find(scene, "Skeleton3D") as Skeleton3D
	var instance := Common.find(scene, "ImporterMeshInstance3D") as ImporterMeshInstance3D
	var rig: Array = Common.rig()
	var rests: Array[Transform3D] = []
	var index_of := {}
	for i in rig.size():
		var id := skeleton.find_bone(rig[i][1])
		assert(id >= 0, "%s misses %s" % [name, rig[i][1]])
		index_of[rig[i][1]] = i
		rests.append(skeleton.get_bone_global_rest(id).orthonormalized())
	# Every source bone maps to itself or to its closest kept ancestor.
	var remap := PackedInt32Array()
	for b in skeleton.get_bone_count():
		var id := b
		while id >= 0 and not index_of.has(skeleton.get_bone_name(id)):
			id = skeleton.get_bone_parent(id)
		remap.append(index_of[skeleton.get_bone_name(id)] if id >= 0 else 0)
	var skin := instance.skin
	var bind_bone := PackedInt32Array()
	var upright := Transform3D()
	for b in skin.get_bind_count():
		var id := skin.get_bind_bone(b)
		if id < 0:
			id = skeleton.find_bone(skin.get_bind_name(b))
		bind_bone.append(remap[id])
		# Rest * bind is the constant that turns the Z-up FBX mesh upright.
		var current := skeleton.get_bone_global_rest(id) * skin.get_bind_pose(b)
		if b == 0:
			upright = current
		assert(current.is_equal_approx(upright) or current.origin.distance_to(upright.origin) < 0.002, "Bind pose is not the rest pose in " + name)
	var mesh := instance.mesh
	var groups := {"solid": _empty(), "hair": _empty()}
	for s in mesh.get_surface_count():
		var label := mesh.get_surface_name(s).to_lower()
		var material := mesh.get_surface_material(s)
		if material:
			label += material.resource_name.to_lower()
		var arrays := mesh.get_surface_arrays(s)
		var part := "body" if label.contains("body") else ("hair" if label.contains("opacity") else "head")
		_append(groups["hair" if part == "hair" else "solid"], arrays, part, bind_bone, upright.orthonormalized())
	var output := ImporterMesh.new()
	for key in ["solid", "hair"]:
		var group: Dictionary = groups[key]
		if group.vertex.is_empty():
			continue
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = group.vertex
		arrays[Mesh.ARRAY_NORMAL] = group.normal
		arrays[Mesh.ARRAY_TANGENT] = group.tangent
		arrays[Mesh.ARRAY_TEX_UV] = group.uv
		arrays[Mesh.ARRAY_BONES] = group.bones
		arrays[Mesh.ARRAY_WEIGHTS] = group.weights
		arrays[Mesh.ARRAY_INDEX] = group.index
		output.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, null, key)
	output.generate_lods(60.0, 25.0, [])
	var result := output.get_mesh()
	assert(ResourceSaver.save(result, OUT + name + ".mesh.res", ResourceSaver.FLAG_COMPRESS) == OK)
	var data := Resource.new()
	data.set_meta("rests", rests)
	data.set_meta("motion_scale", rests[0].origin.y / REFERENCE_HEIGHT)
	assert(ResourceSaver.save(data, OUT + name + ".rig.res") == OK)
	var solid: Dictionary = groups.solid
	var file := FileAccess.open(raw + "/" + name + ".bin", FileAccess.WRITE)
	file.store_32(solid.vertex.size())
	file.store_32(solid.index.size())
	file.store_buffer(solid.uv.to_byte_array())
	file.store_buffer(solid.bones.to_byte_array())
	file.store_buffer(solid.weights.to_byte_array())
	file.store_buffer(solid.index.to_byte_array())
	var lods := []
	for i in output.get_surface_lod_count(0):
		lods.append(output.get_surface_lod_indices(0, i).size() / 3)
	print("%s solid=%d hair=%d lods=%s pelvis=%.3f" % [name, solid.index.size() / 3, groups.hair.index.size() / 3, lods, rests[0].origin.y])
	scene.free()


func _empty() -> Dictionary:
	return {"vertex": PackedVector3Array(), "normal": PackedVector3Array(), "tangent": PackedFloat32Array(), "uv": PackedVector2Array(), "bones": PackedInt32Array(), "weights": PackedFloat32Array(), "index": PackedInt32Array()}


func _append(group: Dictionary, arrays: Array, part: String, bind_bone: PackedInt32Array, upright: Transform3D) -> void:
	var base: int = group.vertex.size()
	for vertex in arrays[Mesh.ARRAY_VERTEX]:
		group.vertex.append(upright * vertex)
	for normal in arrays[Mesh.ARRAY_NORMAL]:
		group.normal.append(upright.basis * normal)
	var tangents: PackedFloat32Array = arrays[Mesh.ARRAY_TANGENT]
	for i in range(0, tangents.size(), 4):
		var tangent := upright.basis * Vector3(tangents[i], tangents[i + 1], tangents[i + 2])
		group.tangent.append_array([tangent.x, tangent.y, tangent.z, tangents[i + 3]])
	for uv in arrays[Mesh.ARRAY_TEX_UV]:
		if part == "hair":
			group.uv.append(uv)
		else:
			# Atlas: body in the left half, head in the right half.
			group.uv.append(Vector2(fposmod(uv.x, 1.00001) * 0.5 + (0.0 if part == "body" else 0.5), uv.y))
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var per: int = bones.size() / arrays[Mesh.ARRAY_VERTEX].size()
	for v in arrays[Mesh.ARRAY_VERTEX].size():
		var merged := {}
		for k in per:
			var weight := weights[v * per + k]
			if weight > 0.0:
				var bone := bind_bone[bones[v * per + k]]
				merged[bone] = merged.get(bone, 0.0) + weight
		var keys := merged.keys()
		keys.sort_custom(func(a: int, b: int) -> bool: return merged[a] > merged[b])
		var total := 0.0
		for k in mini(4, keys.size()):
			total += merged[keys[k]]
		for k in 4:
			group.bones.append(keys[k] if k < keys.size() else 0)
			group.weights.append(merged[keys[k]] / total if k < keys.size() else 0.0)
	for i in arrays[Mesh.ARRAY_INDEX]:
		group.index.append(base + i)
