extends SceneTree

## godot --headless --path . --script res://tools/bake_animations.gd -- --source=<rocketbox>/Assets/Animations --avatar=<Male_Adult_01.fbx>
## Writes assets/characters/motion.res, one AnimationLibrary for every actor.
## Gaits are resampled to one cycle per second starting at the left heel
## strike; their real stride is stored as meta "stride" (metres per cycle), so
## the game can drive them by ground speed without foot sliding.

const Common = preload("res://tools/bake_common.gd")
const PREFIX := "all_animations_max_motextr_"
const HEIGHT := {"m": 0.895, "f": 0.923}
const REFERENCE_HEIGHT := 0.90
const GAITS := {
	"walk": "walk_neutral", "walk_b": "walk_neutral_02", "walk_slow": "walk_slow_01", "stroll": "walk_stroll_01",
	"walk_fast": "walk_fast_02", "walk_cool": "walk_cool_01", "walk_drunk": "walk_drunk", "walk_hurt": "walk_bruised",
	"jog": "run_slow_01", "run": "run_neutral", "sprint": "run_fast_01"
}
const LOOPS := {
	"idle": "idle_breathe_01", "idle_b": "idle_neutral_01", "idle_c": "idle_neutral_03", "idle_look": "idle_look_around_01",
	"idle_wait": "idle_waiting_01", "idle_scratch": "idle_scratch_head_01", "idle_stretch": "idle_stretch_arms_01",
	"idle_leg": "idle_shake_leg_01", "idle_angry": "idle_angry_01", "idle_nervous": "idle_nervous_01", "idle_cough": "idle_cough_01",
	"idle_yawn": "idle_yawn_01", "talk": "gestic_talk_neutral_01", "talk_b": "gestic_talk_relaxed_01", "talk_excited": "gestic_talk_excited_01",
	"talk_angry": "gestic_talk_angry_01", "listen": "gestic_listen_neutral_01", "listen_yes": "gestic_listen_accept_01",
	"listen_no": "gestic_listen_deny_01", "laugh": "gestic_laugh_loud", "shrug": "gestic_shrug_01", "think": "gestic_thoughtful_01",
	"phone": "cell_phone_talk_01", "text": "cell_phone_textmessage", "photo": "take_picture", "clap": "claphands_01",
	"cheer": "cheer_01", "cheer_b": "cheer_03", "dance": "dancing_neutral", "dance_cool": "dancing_cool", "dance_silly": "dancing_silly",
	"wave": "wave_01", "headphones": "headphones_idle", "drink": "drink_drinking", "drink_idle": "drink_idle",
	"paper": "newspaper_hand_idle", "sit": "sit_chair_idle_neutral_01", "sit_breathe": "sit_chair_breathe_01",
	"sit_look": "sit_chair_idle_look_around", "sit_wait": "sit_chair_idle_waiting_01", "sit_think": "sit_chair_gestic_thoughtful",
	"sit_shrug": "sit_chair_gestic_shrug_01", "cower": "crouch_idle"
}
## clip -> [file, clip, start, end, loop]
const UAL := {
	"jab": [1, "Punch_Jab"], "cross": [1, "Punch_Cross"], "hook": [2, "Melee_Hook"], "hook_recover": [2, "Melee_Hook_Rec"],
	"guard": [1, "Punch_Enter"], "hit_chest": [1, "Hit_Chest"], "hit_head": [1, "Hit_Head"], "knockback": [2, "Hit_Knockback"],
	"push": [1, "Push"], "roll": [1, "Roll"], "jump_start": [1, "Jump_Start"], "jump_loop": [1, "Jump"], "jump_land": [1, "Jump_Land"],
	"block": [2, "Idle_Shield"], "get_up": [2, "LayToIdle"], "bash": [2, "Shield_OneShot"], "slash": [2, "Sword_Regular_A"],
	"throw": [2, "OverhandThrow"], "aim": [1, "Pistol_Aim_Neutral"], "shoot": [1, "Pistol_Shoot"], "pick_up": [1, "PickUp_Table"], "death": [1, "Death01"], "carry": [2, "Walk_Carry"]
}
const UAL_LOOP := ["jump_loop", "block", "carry", "aim"]
const UAL_BONES := {
	"Body": ["DEF-hips", "pelvis"], "Abdomen": ["DEF-spine.001", "spine_01"], "Chest": ["DEF-spine.002", "spine_02"],
	"Torso": ["DEF-spine.003", "spine_03"], "Neck": ["DEF-neck", "neck_01"], "Head": ["DEF-head", "Head"]
}
const UAL_SIDED := {
	"Shoulder": ["DEF-shoulder.", "clavicle_"], "UpperArm": ["DEF-upper_arm.", "upperarm_"], "LowerArm": ["DEF-forearm.", "lowerarm_"],
	"Fist": ["DEF-hand.", "hand_"], "UpperLeg": ["DEF-thigh.", "thigh_"], "LowerLeg": ["DEF-shin.", "calf_"],
	"Foot": ["DEF-foot.", "foot_"], "Toe": ["DEF-toe.", "ball_"]
}

var rig: Array
var library := AnimationLibrary.new()
var rests: Array[Transform3D] = []


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	rig = Common.rig()
	var avatar := Common.load_fbx(Common.argument("avatar"))
	var body := Common.find(avatar, "Skeleton3D") as Skeleton3D
	for bone in rig:
		rests.append(body.get_bone_global_rest(body.find_bone(bone[1])).orthonormalized())
	avatar.free()
	var source := Common.argument("source")
	for sex in ["m", "f"]:
		for key in GAITS:
			_rocketbox("%s_%s" % [sex, key], _path(source, sex, GAITS[key]), sex, true)
		for key in LOOPS:
			_rocketbox("%s_%s" % [sex, key], _path(source, sex, LOOPS[key]), sex, false)
		_rocketbox(sex + "_sit_down", _path(source, sex, "sit_down_chair_01"), sex, false, false)
		_rocketbox(sex + "_stand_up", _path(source, sex, "sit_stand_up_chair_01"), sex, false, false)
	for index in [1, 2]:
		_ual(index)
	assert(ResourceSaver.save(library, "res://assets/characters/motion.res", ResourceSaver.FLAG_COMPRESS) == OK)
	print("clips: ", library.get_animation_list().size())
	quit()


func _path(source: String, sex: String, clip: String) -> String:
	for kind in ["static", "xy", "xyz"]:
		var path := "%s/%s%s/%s_%s.max.fbx" % [source, PREFIX, kind, sex, clip]
		if FileAccess.file_exists(path):
			return path
	var other := "f" if sex == "m" else "m"
	assert(not clip.is_empty())
	print("  using other sex for ", clip)
	return _path(source, other, clip) if not clip.ends_with("?") else ""


func _rocketbox(name: String, path: String, sex: String, gait: bool, loop: bool = true) -> void:
	var scene := Common.load_fbx(path)
	root.add_child(scene)
	var skeleton := Common.find(scene, "Skeleton3D") as Skeleton3D
	var player := Common.find(scene, "AnimationPlayer") as AnimationPlayer
	var helper := scene.get_node_or_null("MotionExtractionHelper") as Node3D
	var clip := player.get_animation_list()[0]
	var length := player.get_animation(clip).length
	player.play(clip)
	var ids := PackedInt32Array()
	for bone in rig:
		ids.append(skeleton.find_bone(bone[1]))
	player.seek(0.0, true)
	var origin := helper.position if helper else Vector3.ZERO
	player.seek(length, true)
	var travel := (helper.position if helper else Vector3.ZERO) - origin
	travel.y = 0.0
	var phase := 0.0
	if gait:
		var best := -INF
		var foot := skeleton.find_bone("Bip01 L Foot")
		var hips := skeleton.find_bone("Bip01 Pelvis")
		for i in 60:
			player.seek(length * i / 60.0, true)
			var reach := skeleton.get_bone_global_pose(foot).origin.z - skeleton.get_bone_global_pose(hips).origin.z
			if reach > best:
				best = reach
				phase = i / 60.0
	var frames := 30 if gait else maxi(2, roundi(length * 15.0))
	var samples: Array = []
	for i in frames + 1:
		var part := float(i) / frames
		var time := fposmod(part + phase, 1.0) * length if gait else part * length
		player.seek(minf(time, length - 0.0001), true)
		var pose: Array[Transform3D] = []
		for id in ids:
			pose.append(skeleton.get_bone_global_pose(id).orthonormalized())
		var offset := origin
		if gait:
			offset += travel * (time / length)
		elif not loop:
			offset = Vector3.ZERO
		elif helper:
			offset = helper.position
		pose[0].origin -= Vector3(offset.x, 0.0, offset.z)
		samples.append(pose)
	if loop:
		samples[frames] = samples[0]
	var result := _store(name, samples, 1.0 if gait else length, loop, REFERENCE_HEIGHT / HEIGHT[sex])
	if gait:
		result.set_meta("stride", travel.length() * REFERENCE_HEIGHT / HEIGHT[sex])
		result.set_meta("natural", length)
	scene.free()


func _store(name: String, samples: Array, length: float, loop: bool, factor: float) -> Animation:
	var animation := Animation.new()
	animation.length = length
	animation.loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
	animation.step = length / (samples.size() - 1)
	for b in rig.size():
		var track := animation.add_track(Animation.TYPE_ROTATION_3D)
		animation.track_set_path(track, NodePath("Skeleton3D:" + rig[b][0]))
		var parent: int = rig[b][2]
		var values: Array[Quaternion] = []
		var moving := false
		for pose in samples:
			var local: Basis = pose[b].basis if parent < 0 else pose[parent].basis.inverse() * pose[b].basis
			var value := local.get_rotation_quaternion()
			if not values.is_empty():
				if values[-1].dot(value) < 0.0:
					value = -value
				moving = moving or values[0].angle_to(value) > 0.004
			values.append(value)
		for i in values.size() if moving else 1:
			animation.rotation_track_insert_key(track, length * i / (samples.size() - 1), values[i])
	var root_track := animation.add_track(Animation.TYPE_POSITION_3D)
	animation.track_set_path(root_track, NodePath("Skeleton3D:Body"))
	for i in samples.size():
		animation.position_track_insert_key(root_track, length * i / (samples.size() - 1), samples[i][0].origin * factor)
	animation.optimize(0.002, 0.003, 4)
	library.add_animation(name, animation)
	return animation


## Universal Animation Library: retarget through a shared T-pose in model space.
func _ual(index: int) -> void:
	var scene: Node3D = load("res://assets/preview/people/animations%d.glb" % index).instantiate()
	root.add_child(scene)
	var skeleton := Common.find(scene, "Skeleton3D") as Skeleton3D
	var player := Common.find(scene, "AnimationPlayer") as AnimationPlayer
	var ids := PackedInt32Array()
	for bone in rig:
		ids.append(_ual_bone(skeleton, bone[0], index - 1))
	player.play("A_TPose")
	player.seek(0.05, true)
	var to_model := (scene.global_transform.affine_inverse() * skeleton.global_transform)
	var reference: Array[Transform3D] = []
	for id in ids:
		reference.append((to_model * skeleton.get_bone_global_pose(id)).orthonormalized() if id >= 0 else Transform3D())
	# Bring the avatar's bind pose into the same T-pose, bone by bone.
	var target: Array[Basis] = []
	for b in rig.size():
		var basis := rests[b].basis
		var tip := _tip(b)
		if ids[b] >= 0 and tip >= 0 and ids[tip] >= 0:
			var ours := (rests[tip].origin - rests[b].origin).normalized()
			var theirs := (reference[tip].origin - reference[b].origin).normalized()
			basis = Basis(Quaternion(ours, theirs)) * basis
		elif ids[b] >= 0 and rig[b][2] >= 0:
			# Leaf bones follow the correction of their parent.
			basis = target[rig[b][2]] * rests[rig[b][2]].basis.inverse() * basis
		target.append(basis)
	var hips := reference[0].origin
	for key in UAL:
		if UAL[key][0] != index:
			continue
		player.play(UAL[key][1])
		var length := player.get_animation(UAL[key][1]).length
		var frames := maxi(2, roundi(length * 30.0))
		var samples: Array = []
		for i in frames + 1:
			player.seek(minf(length * i / frames, length - 0.0001), true)
			var pose: Array[Transform3D] = []
			for b in rig.size():
				if ids[b] >= 0:
					var current := (to_model * skeleton.get_bone_global_pose(ids[b])).orthonormalized()
					var turn := current.basis * reference[b].basis.inverse()
					var where := current.origin * (rests[0].origin.y / hips.y) if b == 0 else Vector3.ZERO
					pose.append(Transform3D(turn * target[b], where))
				else:
					var parent: int = rig[b][2]
					pose.append(Transform3D(pose[parent].basis * rests[parent].basis.inverse() * rests[b].basis, Vector3.ZERO))
			samples.append(pose)
		_store(key, samples, length, UAL_LOOP.has(key), REFERENCE_HEIGHT / HEIGHT.m)
	scene.free()


func _tip(b: int) -> int:
	var name: String = rig[b][0]
	var side := name.right(2)
	var tips := {"Body": "Abdomen", "Abdomen": "Chest", "Chest": "Torso", "Torso": "Neck", "Neck": "Head",
		"Shoulder" + side: "UpperArm" + side, "UpperArm" + side: "LowerArm" + side, "LowerArm" + side: "Fist" + side, "Fist" + side: "Middle1" + side,
		"UpperLeg" + side: "LowerLeg" + side, "LowerLeg" + side: "Foot" + side, "Foot" + side: "Toe" + side}
	for finger in Common.FINGERS:
		tips[finger + "1" + side] = finger + "2" + side
	if not tips.has(name):
		return -1
	for i in rig.size():
		if rig[i][0] == tips[name]:
			return i
	return -1


func _ual_bone(skeleton: Skeleton3D, name: String, style: int) -> int:
	if UAL_BONES.has(name):
		return skeleton.find_bone(UAL_BONES[name][style])
	var side := name.right(1)
	var stem := name.trim_suffix("." + side)
	if UAL_SIDED.has(stem):
		return skeleton.find_bone(UAL_SIDED[stem][style] + (side if style == 0 else side.to_lower()))
	var finger := stem.left(-1).to_lower()
	var joint := stem.right(1)
	if style == 0:
		return skeleton.find_bone("DEF-%s.0%s.%s" % [finger if finger == "thumb" else "f_" + finger, joint, side])
	return skeleton.find_bone("%s_0%s_%s" % [finger, joint, side.to_lower()])
