extends RefCounted

## The game rig: a 42-bone subset of the 3ds Max biped used by Microsoft
## Rocketbox. Shared by the game and the offline bake scripts in tools/.

const FINGERS := ["Thumb", "Index", "Middle", "Ring", "Pinky"]


## [name, biped name, parent index]
static func rig() -> Array:
	var bones := [
		["Body", "Bip01 Pelvis", -1],
		["Abdomen", "Bip01 Spine", 0],
		["Chest", "Bip01 Spine1", 1],
		["Torso", "Bip01 Spine2", 2],
		["Neck", "Bip01 Neck", 3],
		["Head", "Bip01 Head", 4],
	]
	for side in ["L", "R"]:
		var shoulder := bones.size()
		bones.append(["Shoulder." + side, "Bip01 %s Clavicle" % side, 3])
		bones.append(["UpperArm." + side, "Bip01 %s UpperArm" % side, shoulder])
		bones.append(["LowerArm." + side, "Bip01 %s Forearm" % side, shoulder + 1])
		bones.append(["Fist." + side, "Bip01 %s Hand" % side, shoulder + 2])
		for i in 5:
			var first := bones.size()
			bones.append(["%s1.%s" % [FINGERS[i], side], "Bip01 %s Finger%d" % [side, i], shoulder + 3])
			bones.append(["%s2.%s" % [FINGERS[i], side], "Bip01 %s Finger%d1" % [side, i], first])
	for side in ["L", "R"]:
		var thigh := bones.size()
		bones.append(["UpperLeg." + side, "Bip01 %s Thigh" % side, 0])
		bones.append(["LowerLeg." + side, "Bip01 %s Calf" % side, thigh])
		bones.append(["Foot." + side, "Bip01 %s Foot" % side, thigh + 1])
		bones.append(["Toe." + side, "Bip01 %s Toe0" % side, thigh + 2])
	return bones
