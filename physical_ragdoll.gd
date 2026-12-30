extends RefCounted

const SIMULATED := [
	"Body", "Abdomen", "Chest", "Torso", "Neck", "Head",
	"Shoulder.L", "UpperArm.L", "LowerArm.L", "Fist.L",
	"Shoulder.R", "UpperArm.R", "LowerArm.R", "Fist.R",
	"UpperLeg.L", "LowerLeg.L", "UpperLeg.R", "LowerLeg.R"
]

## These overlap at the joints and must not push each other apart.
const CORE := ["Body", "Abdomen", "Chest", "Torso", "Neck", "Head", "Shoulder", "UpperArm", "UpperLeg"]
const RADII := {"Body": 0.13, "Abdomen": 0.13, "Chest": 0.13, "Torso": 0.14, "Neck": 0.06, "Head": 0.095, "Shoulder": 0.06, "UpperArm": 0.055, "LowerArm": 0.05, "Fist": 0.045, "UpperLeg": 0.085, "LowerLeg": 0.06}
const SWING := {"Abdomen": 18.0, "Chest": 18.0, "Torso": 18.0, "Neck": 25.0, "Head": 25.0, "Shoulder": 12.0, "UpperArm": 75.0, "LowerArm": 60.0, "Fist": 30.0, "UpperLeg": 55.0, "LowerLeg": 55.0}


static func create(skeleton: Skeleton3D, actor: PhysicsBody3D) -> PhysicalBoneSimulator3D:
	var simulator := PhysicalBoneSimulator3D.new()
	skeleton.add_child(simulator)
	var bodies := {}
	var core: Array[PhysicalBone3D] = []
	var model_scale := skeleton.global_basis.get_scale().x
	for name in SIMULATED:
		var id := skeleton.find_bone(name)
		if id < 0:
			push_error("Missing ragdoll bone: " + name)
			continue
		var child := -1
		var longest := 0.0
		for candidate in skeleton.get_bone_children(id):
			var length := skeleton.get_bone_rest(candidate).origin.length()
			if length > longest:
				longest = length
				child = candidate
		# Bones of this rig point along their own X axis; the head has no child to aim at.
		var direction := Vector3.RIGHT * 0.22 if child < 0 else skeleton.get_bone_rest(child).origin
		longest = maxf(longest, 0.09) if child >= 0 else 0.22
		var up := Vector3.UP
		if up.cross(direction).length_squared() < 0.000000001:
			up = Vector3.FORWARD
		var orientation := Basis.looking_at(direction, up)
		var half := longest * 0.5
		var physical := PhysicalBone3D.new()
		physical.name = "Physical_" + name
		physical.body_offset = Transform3D(orientation, orientation * Vector3(0, 0, -half))
		physical.joint_offset = Transform3D(Basis.IDENTITY, Vector3(0, 0, half))
		var shape := CapsuleShape3D.new()
		shape.radius = RADII.get(name.get_slice(".", 0), 0.06)
		shape.height = maxf(shape.radius * 2.0, longest * model_scale)
		var collision := CollisionShape3D.new()
		collision.shape = shape
		collision.rotation.x = PI * 0.5
		physical.add_child(collision)
		simulator.add_child(physical)
		physical.set("bone_name", name)
		physical.collision_layer = 5
		physical.collision_mask = 7
		if name != "Body":
			# Cones keep spine, elbows and knees from folding the wrong way.
			physical.joint_type = PhysicalBone3D.JOINT_TYPE_CONE
			physical.set("joint_constraints/swing_span", SWING.get(name.get_slice(".", 0), 45.0))
			physical.set("joint_constraints/twist_span", 25.0)
		physical.add_collision_exception_with(actor)
		var ancestor := skeleton.get_bone_parent(id)
		while ancestor >= 0:
			if bodies.has(ancestor):
				physical.add_collision_exception_with(bodies[ancestor])
				break
			ancestor = skeleton.get_bone_parent(ancestor)
		if CORE.has(name.get_slice(".", 0)):
			for other in core:
				physical.add_collision_exception_with(other)
			core.append(physical)
		bodies[id] = physical
	return simulator
