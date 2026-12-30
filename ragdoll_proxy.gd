extends Node3D

const PhysicalRagdoll = preload("res://physical_ragdoll.gd")
const CaptureModifier = preload("res://ragdoll_capture.gd")
const ApplyModifier = preload("res://ragdoll_apply.gd")

var source: Skeleton3D
var proxy: Skeleton3D
var simulator: PhysicalBoneSimulator3D
var applier: SkeletonModifier3D
var poses: Array[Transform3D] = []
var ready_to_apply := false
var actor: PhysicsBody3D


func setup(actor: PhysicsBody3D, source_skeleton: Skeleton3D, impulse: Vector3) -> void:
	self.actor = actor
	source = source_skeleton
	top_level = true
	global_transform = source.global_transform.orthonormalized()
	proxy = Skeleton3D.new()
	add_child(proxy)
	var factor := source.global_basis.get_scale().x
	for i in source.get_bone_count():
		proxy.add_bone(source.get_bone_name(i))
		proxy.set_bone_parent(i, source.get_bone_parent(i))
		var rest := source.get_bone_rest(i)
		rest.origin *= factor
		proxy.set_bone_rest(i, rest)
		proxy.set_bone_pose_position(i, source.get_bone_pose_position(i) * factor)
		proxy.set_bone_pose_rotation(i, source.get_bone_pose_rotation(i))
		proxy.set_bone_pose_scale(i, source.get_bone_pose_scale(i))
		poses.append(source.global_transform * source.get_bone_global_pose(i))
	simulator = PhysicalRagdoll.create(proxy, actor)
	var capture := CaptureModifier.new()
	capture.ragdoll = self
	proxy.add_child(capture)
	applier = ApplyModifier.new()
	applier.ragdoll = self
	source.add_child(applier)
	simulator.physical_bones_start_simulation()
	var body := simulator.get_node_or_null("Physical_Torso") as PhysicalBone3D
	if body:
		body.apply_central_impulse(impulse)


func has_landed() -> bool:
	var torso := simulator.get_node_or_null("Physical_Torso") as PhysicalBone3D
	if not torso:
		return false
	var query := PhysicsRayQueryParameters3D.create(torso.global_position, torso.global_position + Vector3.DOWN * 0.3)
	var exclude: Array[RID] = [actor.get_rid()]
	for bone in simulator.get_children():
		if bone is PhysicalBone3D:
			exclude.append(bone.get_rid())
	query.exclude = exclude
	query.collision_mask = 3
	return not get_world_3d().direct_space_state.intersect_ray(query).is_empty()


## Ends the simulation. The last pose stays on the skeleton and fades out over
## `fade` seconds. Returns where the hips lie.
func stop(fade: float = 0.45) -> Vector3:
	var body := simulator.get_node_or_null("Physical_Body") as PhysicalBone3D
	var position := body.global_position if body else global_position
	ready_to_apply = false
	applier.freeze()
	simulator.physical_bones_stop_simulation()
	var tween := applier.create_tween()
	tween.tween_property(applier, "influence", 0.0, fade).set_trans(Tween.TRANS_SINE)
	tween.tween_callback(applier.queue_free)
	queue_free()
	return position


## Direction from the head to the feet, projected on the ground.
func feet_direction() -> Vector3:
	var head: Vector3 = poses[proxy.find_bone("Head")].origin
	var hips: Vector3 = poses[proxy.find_bone("Body")].origin
	var direction := hips - head
	direction.y = 0.0
	return direction.normalized() if direction.length() > 0.05 else Vector3.BACK


func shift_origin(amount: Vector3) -> void:
	global_position -= amount
	for bone in simulator.get_children():
		if bone is PhysicalBone3D:
			bone.global_position -= amount
			PhysicsServer3D.body_set_state(bone.get_rid(), PhysicsServer3D.BODY_STATE_TRANSFORM, bone.global_transform)
	for i in poses.size():
		poses[i].origin -= amount
