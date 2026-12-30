extends SkeletonModifier3D

## Procedural layer on top of the clips: turns the upper body towards an aim
## direction while the legs walk elsewhere, and lets the head follow a target.

const SPINE := ["Abdomen", "Chest", "Torso"]

var twist := 0.0
var lean := 0.0
var look_at_point := Vector3.ZERO
var look_weight := 0.0

var _spine := PackedInt32Array()
var _neck := -1
var _head := -1
var _look := Vector2.ZERO


func _process_modification() -> void:
	var skeleton := get_skeleton()
	if _head < 0:
		for name in SPINE:
			_spine.append(skeleton.find_bone(name))
		_neck = skeleton.find_bone("Neck")
		_head = skeleton.find_bone("Head")
	if absf(twist) > 0.005 or absf(lean) > 0.005:
		var part := Basis(Vector3.UP, twist / 3.0) * Basis(Vector3.RIGHT, lean / 3.0)
		for bone in _spine:
			_rotate(skeleton, bone, part)
	if look_weight > 0.01:
		var head := skeleton.get_bone_global_pose(_head)
		var offset := skeleton.to_local(look_at_point) - head.origin
		var yaw := clampf(atan2(offset.x, offset.z), -1.15, 1.15)
		var pitch := clampf(-atan2(offset.y, Vector2(offset.x, offset.z).length()), -0.5, 0.5)
		if offset.z < -0.2 and absf(yaw) > 1.1:
			yaw = 0.0
			pitch = 0.0
		_look = _look.lerp(Vector2(yaw, pitch), 0.12)
		_rotate(skeleton, _neck, Basis(Vector3.UP, _look.x * 0.4 * look_weight))
		_rotate(skeleton, _head, Basis(Vector3.UP, _look.x * 0.5 * look_weight) * Basis(Vector3.RIGHT, _look.y * 0.8 * look_weight))


## Rotates a bone around its own origin with a rotation given in model space.
func _rotate(skeleton: Skeleton3D, bone: int, turn: Basis) -> void:
	var parent := skeleton.get_bone_global_pose(skeleton.get_bone_parent(bone)).basis.orthonormalized()
	var local := parent.inverse() * turn * parent
	skeleton.set_bone_pose_rotation(bone, (local * Basis(skeleton.get_bone_pose_rotation(bone))).get_rotation_quaternion())
