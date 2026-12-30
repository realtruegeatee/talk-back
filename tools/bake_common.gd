extends RefCounted

## Helpers shared by the offline bake scripts.

const Rig = preload("res://human_rig.gd")
const FINGERS := Rig.FINGERS


static func rig() -> Array:
	return Rig.rig()


static func load_fbx(path: String) -> Node3D:
	var document := FBXDocument.new()
	var state := FBXState.new()
	state.handle_binary_image = FBXState.HANDLE_BINARY_DISCARD_TEXTURES
	if document.append_from_file(path, state) != OK:
		push_error("Cannot read " + path)
		return null
	return document.generate_scene(state, 30.0, false, false)


static func find(node: Node, type: String) -> Node:
	if node.is_class(type):
		return node
	for child in node.get_children():
		var result := find(child, type)
		if result:
			return result
	return null


static func argument(name: String, fallback: String = "") -> String:
	for value in OS.get_cmdline_user_args():
		if value.begins_with("--%s=" % name):
			return value.get_slice("=", 1)
	return fallback
