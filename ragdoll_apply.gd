extends SkeletonModifier3D

## Shows the simulated pose on the real skeleton. `influence` fades it out again
## while the get-up animation takes over.

var ragdoll: Node3D
var poses: Array[Transform3D] = []
var frozen := false


func freeze() -> void:
	frozen = true
	poses = ragdoll.poses.duplicate()


func _process_modification() -> void:
	if not frozen:
		if not is_instance_valid(ragdoll) or not ragdoll.ready_to_apply:
			return
		poses = ragdoll.poses
	var skeleton := get_skeleton()
	var inverse_rotation := skeleton.global_basis.orthonormalized().inverse()
	for i in skeleton.get_bone_count():
		var world_pose: Transform3D = poses[i]
		skeleton.set_bone_global_pose(i, Transform3D(inverse_rotation * world_pose.basis, skeleton.to_local(world_pose.origin)))
