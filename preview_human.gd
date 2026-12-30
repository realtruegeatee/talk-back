extends RefCounted

const MALE = preload("res://assets/preview/people/Casual_Male.fbx")
const FEMALE = preload("res://assets/preview/people/Casual_Female.fbx")
const MALE_VARIANTS = [
	MALE,
	preload("res://assets/preview/people/Casual2_Male.fbx"),
	preload("res://assets/preview/people/Casual3_Male.fbx"),
	preload("res://assets/preview/people/Casual_Bald.fbx")
]
const FEMALE_VARIANTS = [
	FEMALE,
	preload("res://assets/preview/people/Casual2_Female.fbx"),
	preload("res://assets/preview/people/Casual3_Female.fbx")
]
const ANIMATIONS = preload("res://assets/preview/people/animations1.glb")
const ANIMATIONS_2 = preload("res://assets/preview/people/animations2.glb")
const BONE_MAP := {
	"DEF-hips": "Body",
	"DEF-spine.002": "Abdomen",
	"DEF-spine.003": "Torso",
	"DEF-neck": "Neck",
	"DEF-head": "Head",
	"DEF-shoulder.L": "Shoulder.L",
	"DEF-shoulder.R": "Shoulder.R",
	"DEF-upper_arm.L": "UpperArm.L",
	"DEF-upper_arm.R": "UpperArm.R",
	"DEF-forearm.L": "LowerArm.L",
	"DEF-forearm.R": "LowerArm.R",
	"DEF-hand.L": "Fist.L",
	"DEF-hand.R": "Fist.R",
	"DEF-thigh.L": "UpperLeg.L",
	"DEF-thigh.R": "UpperLeg.R",
	"DEF-shin.L": "LowerLeg.L",
	"DEF-shin.R": "LowerLeg.R",
	"pelvis": "Body",
	"spine_02": "Abdomen",
	"spine_03": "Torso",
	"neck_01": "Neck",
	"Head": "Head",
	"clavicle_l": "Shoulder.L",
	"clavicle_r": "Shoulder.R",
	"upperarm_l": "UpperArm.L",
	"upperarm_r": "UpperArm.R",
	"lowerarm_l": "LowerArm.L",
	"lowerarm_r": "LowerArm.R",
	"hand_l": "Fist.L",
	"hand_r": "Fist.R",
	"thigh_l": "UpperLeg.L",
	"thigh_r": "UpperLeg.R",
	"calf_l": "LowerLeg.L",
	"calf_r": "LowerLeg.R"
}
static var cached_locomotion: AnimationLibrary


static func create(parent: Node3D, female: bool, skin: Color, variation: int = 0) -> Node3D:
	var scenes: Array = FEMALE_VARIANTS if female else MALE_VARIANTS
	var scene: PackedScene = scenes[(variation / 2) % scenes.size()]
	var model := scene.instantiate() as Node3D
	parent.add_child(model)
	model.scale = Vector3.ONE * 0.82
	model.position.y = 0.10
	model.tree_exiting.connect(_clear_materials.bind(model))
	_adjust_materials(model, skin, variation)
	var skeleton := find_skeleton(model)
	if skeleton:
		var head := skeleton.find_bone("Head")
		if head >= 0:
			skeleton.set_bone_pose_scale(head, Vector3.ONE * 0.55)
	return model


static func _clear_materials(node: Node) -> void:
	if node is MeshInstance3D and node.mesh:
		node.material_overlay = null
		for i in node.mesh.get_surface_count():
			node.set_surface_override_material(i, null)
	for child in node.get_children():
		_clear_materials(child)


static func change_shirt(node: Node, color: Color) -> void:
	if node is MeshInstance3D and node.mesh:
		for i in node.mesh.get_surface_count():
			var source: Material = node.mesh.surface_get_material(i)
			if source and source.resource_name == "Shirt":
				var current := node.get_surface_override_material(i) as StandardMaterial3D
				if current:
					current.albedo_color = color
					current.emission = color
	for child in node.get_children():
		change_shirt(child, color)


static func _adjust_materials(node: Node, skin: Color, variation: int) -> void:
	if node is MeshInstance3D and node.mesh:
		for i in node.mesh.get_surface_count():
			var source: Material = node.mesh.surface_get_material(i)
			if source is StandardMaterial3D:
				var material := source.duplicate() as StandardMaterial3D
				if source.resource_name == "Skin":
					material.albedo_color = skin
				elif source.resource_name == "Face":
					material.albedo_color = skin.darkened(0.35)
				elif variation != 0 and source.resource_name == "Shirt":
					var shirts := [Color(0.2, 0.43, 0.58), Color(0.75, 0.32, 0.24), Color(0.83, 0.68, 0.35), Color(0.36, 0.55, 0.42), Color(0.56, 0.38, 0.6), Color(0.8, 0.76, 0.67)]
					material.albedo_color = shirts[variation % shirts.size()]
				elif variation != 0 and source.resource_name == "Pants":
					var pants := [Color(0.19, 0.25, 0.28), Color(0.45, 0.34, 0.25), Color(0.33, 0.39, 0.43), Color(0.58, 0.5, 0.38)]
					material.albedo_color = pants[(variation / 3) % pants.size()]
				elif variation != 0 and source.resource_name == "Hair":
					var hair := [Color(0.12, 0.08, 0.06), Color(0.29, 0.16, 0.1), Color(0.65, 0.43, 0.18), Color(0.48, 0.22, 0.12)]
					material.albedo_color = hair[(variation / 7) % hair.size()]
				material.emission_enabled = true
				material.emission = material.albedo_color
				material.emission_energy_multiplier = 0.28
				node.set_surface_override_material(i, material)
	for child in node.get_children():
		_adjust_materials(child, skin, variation)


static func find_animation(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node
	for child in node.get_children():
		var result := find_animation(child)
		if result:
			return result
	return null


static func find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node
	for child in node.get_children():
		var result := find_skeleton(child)
		if result:
			return result
	return null


static func add_locomotion(model: Node3D) -> void:
	var destination := find_skeleton(model)
	var player := find_animation(model)
	if not destination or not player:
		push_error("Cannot retarget motion: character skeleton or animation player is missing")
		return
	if cached_locomotion:
		player.add_animation_library("locomotion", cached_locomotion)
		return
	var library := AnimationLibrary.new()
	_retarget(model, player, destination, ANIMATIONS, ["Sprint", "Jog_Fwd", "Jump_Start", "Jump", "Jump_Land", "Punch_Jab", "Punch_Cross", "Push", "Roll", "Sitting_Enter", "Sitting_Exit", "Sitting_Idle", "Sitting_Talking", "Idle_Talking"], library)
	_retarget(model, player, destination, ANIMATIONS_2, ["Melee_Hook", "Hit_Knockback", "Idle_TalkingPhone", "Idle_Shield"], library)
	cached_locomotion = library
	player.add_animation_library("locomotion", library)


static func _retarget(model: Node3D, player: AnimationPlayer, destination: Skeleton3D, source_scene: PackedScene, clips: Array, library: AnimationLibrary) -> void:
	var source_model := source_scene.instantiate() as Node3D
	model.add_child(source_model)
	source_model.visible = false
	var source := find_skeleton(source_model)
	var source_player := find_animation(source_model)
	if not source or not source_player:
		push_error("Cannot retarget motion: source skeleton or animations are missing")
		source_model.queue_free()
		return
	for name in clips:
		if not source_player.has_animation(name):
			push_error("Missing source animation: " + name)
			continue
		var original := source_player.get_animation(name)
		var result := Animation.new()
		result.length = original.length
		result.loop_mode = Animation.LOOP_LINEAR if name in ["Sprint", "Jog_Fwd", "Jump", "Sitting_Idle", "Sitting_Talking", "Idle_Talking", "Idle_TalkingPhone", "Idle_Shield"] else Animation.LOOP_NONE
		for track in original.get_track_count():
			if original.track_get_type(track) != Animation.TYPE_ROTATION_3D:
				continue
			var components := str(original.track_get_path(track)).split(":")
			if components.size() != 2 or not BONE_MAP.has(components[1]):
				continue
			var source_bone: String = components[1]
			var destination_bone: String = BONE_MAP[source_bone]
			var source_id := source.find_bone(source_bone)
			var destination_id := destination.find_bone(destination_bone)
			var source_rest := source.get_bone_rest(source_id).basis.get_rotation_quaternion()
			var destination_rest := destination.get_bone_rest(destination_id).basis.get_rotation_quaternion()
			var source_global := source.global_basis.orthonormalized().get_rotation_quaternion() * source.get_bone_global_rest(source_id).basis.get_rotation_quaternion()
			var destination_global := destination.global_basis.orthonormalized().get_rotation_quaternion() * destination.get_bone_global_rest(destination_id).basis.get_rotation_quaternion()
			var alignment := destination_global.inverse() * source_global
			var target := result.add_track(Animation.TYPE_ROTATION_3D)
			var target_path := player.get_node(player.root_node).get_path_to(destination)
			result.track_set_path(target, NodePath(str(target_path) + ":" + destination_bone))
			for key in original.track_get_key_count(track):
				var pose: Quaternion = original.track_get_key_value(track, key)
				var delta := source_rest.inverse() * pose
				var converted := destination_rest * alignment * delta * alignment.inverse()
				result.rotation_track_insert_key(target, original.track_get_key_time(track, key), converted.normalized())
		library.add_animation(name, result)
	source_model.queue_free()
