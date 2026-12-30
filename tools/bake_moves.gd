extends SceneTree

## godot --headless --path . --script res://tools/bake_moves.gd
## Authors the fighting moves as key poses on top of the boxing guard and
## solves arms and legs with two-bone IK. Writes assets/characters/fight.res.
##
## Model space: +Z forward, +X the actor's left, angles in degrees.
## Positive yaw turns the chest to the left, positive pitch bends forward,
## positive roll leans to the actor's right.

const Rig = preload("res://human_rig.gd")
const FPS := 60.0
const REST := {
	"hips": Vector3.ZERO, "hips_yaw": 0.0, "yaw": 0.0, "pitch": 0.0, "roll": 0.0,
	"head": Vector3.ZERO, # pitch, yaw, roll on top of "look ahead"
	"left": Vector3.ZERO, "right": Vector3.ZERO, # fist offsets from guard
	"left_pole": Vector3.ZERO, "right_pole": Vector3.ZERO, # elbow direction, zero keeps guard
	"left_twist": 0.0, "right_twist": 0.0,
	"left_foot": Vector3.ZERO, "right_foot": Vector3.ZERO, "left_heel": 0.0, "right_heel": 0.0, "right_foot_yaw": 0.0, "left_foot_yaw": 0.0
}
const OUT_LEFT := Vector3(1.0, 0.1, -0.2)
const OUT_RIGHT := Vector3(-1.0, 0.1, -0.2)
const DOWN_LEFT := Vector3(0.35, -1.0, -0.2)
const DOWN_RIGHT := Vector3(-0.35, -1.0, -0.2)

## Fists are absolute targets here ("L" / "R"); every key lists what changes,
## everything else returns to guard. Third field: easing into the key
## (in = accelerate, out = decelerate, soft = both).
var moves := {
	"jab": [
		[0.035, {"yaw": 8.0, "L": Vector3(0.17, 1.38, 0.10), "hips": Vector3(0, -0.01, -0.02)}, "out"],
		[0.095, {"yaw": -26.0, "hips_yaw": -10.0, "hips": Vector3(0, -0.03, 0.10), "L": Vector3(0.0, 1.45, 0.92), "R": Vector3(-0.13, 1.42, 0.16), "left_twist": 60.0, "right_heel": 18.0, "pitch": 4.0, "head": Vector3(4, 0, -4)}, "in"],
		[0.125, {"yaw": -28.0, "hips_yaw": -11.0, "hips": Vector3(0, -0.03, 0.11), "L": Vector3(0.0, 1.45, 0.94), "R": Vector3(-0.13, 1.42, 0.16), "left_twist": 60.0, "right_heel": 20.0, "pitch": 5.0, "head": Vector3(4, 0, -4)}, "out"],
		[0.30, {}, "soft"]],
	"cross": [
		[0.04, {"yaw": -10.0, "R": Vector3(-0.2, 1.34, -0.04), "hips": Vector3(0, -0.02, -0.03)}, "out"],
		[0.105, {"yaw": 34.0, "hips_yaw": 30.0, "hips": Vector3(0.02, -0.05, 0.15), "R": Vector3(0.02, 1.44, 0.98), "L": Vector3(0.15, 1.42, 0.10), "right_twist": -65.0, "right_heel": 42.0, "right_foot_yaw": 35.0, "pitch": 9.0, "head": Vector3(6, 0, 5)}, "in"],
		[0.14, {"yaw": 37.0, "hips_yaw": 32.0, "hips": Vector3(0.02, -0.05, 0.17), "R": Vector3(0.05, 1.42, 1.0), "L": Vector3(0.15, 1.42, 0.10), "right_twist": -65.0, "right_heel": 45.0, "right_foot_yaw": 38.0, "pitch": 10.0, "head": Vector3(6, 0, 5)}, "out"],
		[0.36, {}, "soft"]],
	"hook": [
		[0.05, {"yaw": 22.0, "hips_yaw": 10.0, "hips": Vector3(0.05, -0.04, 0.0), "L": Vector3(0.44, 1.30, 0.12), "left_pole": OUT_LEFT}, "out"],
		[0.09, {"yaw": -10.0, "hips_yaw": -10.0, "hips": Vector3(0.02, -0.04, 0.07), "L": Vector3(0.46, 1.42, 0.50), "left_pole": OUT_LEFT, "R": Vector3(-0.12, 1.42, 0.14)}, "in"],
		[0.12, {"yaw": -38.0, "hips_yaw": -26.0, "hips": Vector3(-0.02, -0.03, 0.10), "L": Vector3(0.04, 1.46, 0.66), "left_pole": OUT_LEFT, "R": Vector3(-0.12, 1.42, 0.14), "left_heel": 32.0, "left_foot_yaw": -35.0, "head": Vector3(3, 0, 5)}, "lin"],
		[0.165, {"yaw": -52.0, "hips_yaw": -32.0, "hips": Vector3(-0.04, -0.03, 0.10), "L": Vector3(-0.26, 1.42, 0.46), "left_pole": OUT_LEFT, "R": Vector3(-0.12, 1.42, 0.14), "left_heel": 34.0, "left_foot_yaw": -40.0, "head": Vector3(3, 0, 6)}, "out"],
		[0.42, {}, "soft"]],
	"uppercut": [
		[0.065, {"yaw": -20.0, "hips_yaw": -8.0, "pitch": 18.0, "roll": 10.0, "hips": Vector3(-0.05, -0.15, 0.03), "R": Vector3(-0.22, 0.95, 0.16), "right_pole": DOWN_RIGHT, "right_twist": 70.0}, "out"],
		[0.095, {"yaw": 6.0, "hips_yaw": 10.0, "pitch": 8.0, "hips": Vector3(0, -0.07, 0.10), "R": Vector3(-0.12, 1.06, 0.48), "right_pole": DOWN_RIGHT, "right_twist": 90.0, "right_heel": 20.0}, "in"],
		[0.13, {"yaw": 28.0, "hips_yaw": 26.0, "pitch": -4.0, "hips": Vector3(0.02, 0.03, 0.14), "R": Vector3(0.0, 1.50, 0.58), "right_pole": DOWN_RIGHT, "right_twist": 100.0, "right_heel": 45.0, "right_foot_yaw": 30.0, "head": Vector3(-4, 0, 0)}, "lin"],
		[0.18, {"yaw": 34.0, "hips_yaw": 28.0, "pitch": -8.0, "hips": Vector3(0.02, 0.05, 0.14), "R": Vector3(0.05, 1.78, 0.42), "right_pole": DOWN_RIGHT, "right_twist": 100.0, "right_heel": 48.0, "right_foot_yaw": 32.0, "head": Vector3(-6, 0, 0)}, "out"],
		[0.44, {}, "soft"]],
	"body": [
		[0.05, {"yaw": -14.0, "pitch": 12.0, "hips": Vector3(-0.03, -0.12, 0.02), "R": Vector3(-0.27, 1.05, 0.02)}, "out"],
		[0.115, {"yaw": 34.0, "hips_yaw": 26.0, "pitch": 26.0, "roll": -6.0, "hips": Vector3(0.04, -0.20, 0.16), "R": Vector3(0.0, 1.06, 0.92), "L": Vector3(0.16, 1.32, 0.24), "right_twist": -40.0, "right_heel": 40.0, "right_foot_yaw": 30.0, "head": Vector3(-14, 0, 0)}, "in"],
		[0.15, {"yaw": 36.0, "hips_yaw": 28.0, "pitch": 27.0, "roll": -6.0, "hips": Vector3(0.04, -0.20, 0.18), "R": Vector3(0.02, 1.06, 0.95), "L": Vector3(0.16, 1.32, 0.24), "right_twist": -40.0, "right_heel": 42.0, "right_foot_yaw": 32.0, "head": Vector3(-14, 0, 0)}, "out"],
		[0.40, {}, "soft"]],
	"kick": [
		[0.085, {"hips": Vector3(0.10, -0.03, 0.05), "hips_yaw": 14.0, "yaw": 4.0, "pitch": 2.0, "right_foot": Vector3(0.10, 0.52, 0.55), "right_heel": -8.0, "L": Vector3(0.22, 1.34, 0.16), "R": Vector3(-0.22, 1.24, 0.04)}, "soft"],
		[0.145, {"hips": Vector3(0.10, 0.02, 0.14), "hips_yaw": 24.0, "yaw": -4.0, "pitch": -20.0, "right_foot": Vector3(0.14, 0.92, 1.20), "right_heel": -50.0, "L": Vector3(0.28, 1.26, 0.06), "R": Vector3(-0.32, 1.12, -0.08), "head": Vector3(8, 0, 0)}, "in"],
		[0.185, {"hips": Vector3(0.10, 0.02, 0.17), "hips_yaw": 26.0, "yaw": -4.0, "pitch": -22.0, "right_foot": Vector3(0.14, 0.92, 1.24), "right_heel": -50.0, "L": Vector3(0.28, 1.26, 0.06), "R": Vector3(-0.32, 1.12, -0.08), "head": Vector3(8, 0, 0)}, "out"],
		[0.29, {"hips": Vector3(0.06, -0.03, 0.09), "hips_yaw": 10.0, "pitch": 0.0, "right_foot": Vector3(0.08, 0.36, 0.42), "L": Vector3(0.22, 1.32, 0.14), "R": Vector3(-0.22, 1.24, 0.02)}, "soft"],
		[0.50, {}, "soft"]],
	"charged": [
		[0.10, {"yaw": -52.0, "hips_yaw": -18.0, "pitch": 4.0, "hips": Vector3(-0.06, -0.10, -0.10), "R": Vector3(-0.52, 1.32, -0.30), "right_pole": OUT_RIGHT, "L": Vector3(0.05, 1.40, 0.36), "head": Vector3(0, 0, -4)}, "soft"],
		[0.15, {"yaw": -30.0, "hips_yaw": 4.0, "pitch": 8.0, "hips": Vector3(-0.02, -0.12, 0.04), "R": Vector3(-0.60, 1.44, 0.14), "right_pole": OUT_RIGHT, "L": Vector3(0.14, 1.36, 0.28), "right_heel": 24.0}, "in"],
		[0.20, {"yaw": 44.0, "hips_yaw": 36.0, "pitch": 16.0, "hips": Vector3(0.05, -0.12, 0.24), "R": Vector3(0.02, 1.46, 0.98), "right_pole": OUT_RIGHT, "L": Vector3(0.28, 1.20, 0.05), "right_twist": -50.0, "right_heel": 48.0, "right_foot_yaw": 45.0, "left_foot": Vector3(0, 0, 0.12), "head": Vector3(6, 0, 6)}, "lin"],
		[0.28, {"yaw": 66.0, "hips_yaw": 44.0, "pitch": 24.0, "hips": Vector3(0.08, -0.16, 0.28), "R": Vector3(0.48, 1.16, 0.72), "right_pole": OUT_RIGHT, "L": Vector3(0.34, 1.14, 0.0), "right_twist": -50.0, "right_heel": 50.0, "right_foot_yaw": 50.0, "left_foot": Vector3(0, 0, 0.12), "head": Vector3(8, 0, 6)}, "out"],
		[0.40, {"yaw": 40.0, "hips_yaw": 26.0, "pitch": 16.0, "hips": Vector3(0.05, -0.10, 0.16), "R": Vector3(0.24, 1.18, 0.50), "right_heel": 30.0, "right_foot_yaw": 28.0, "left_foot": Vector3(0, 0, 0.10)}, "soft"],
		[0.66, {}, "soft"]],
	"wild": [
		[0.17, {"yaw": -46.0, "hips_yaw": -14.0, "roll": 8.0, "hips": Vector3(-0.05, -0.03, -0.08), "R": Vector3(-0.55, 1.45, -0.22), "right_pole": OUT_RIGHT, "L": Vector3(0.24, 1.18, 0.24)}, "soft"],
		[0.27, {"yaw": 48.0, "hips_yaw": 28.0, "pitch": 14.0, "hips": Vector3(0.04, -0.06, 0.20), "R": Vector3(0.10, 1.46, 0.86), "right_pole": OUT_RIGHT, "L": Vector3(0.38, 1.05, -0.08), "right_heel": 40.0, "right_foot_yaw": 40.0}, "in"],
		[0.36, {"yaw": 68.0, "hips_yaw": 36.0, "pitch": 22.0, "hips": Vector3(0.06, -0.08, 0.22), "R": Vector3(0.50, 1.10, 0.56), "right_pole": OUT_RIGHT, "L": Vector3(0.38, 1.02, -0.10), "right_heel": 42.0, "right_foot_yaw": 42.0}, "out"],
		[0.72, {}, "soft"]],
	"shove": [
		[0.12, {"pitch": -4.0, "hips": Vector3(0, -0.05, -0.05), "L": Vector3(0.18, 1.26, 0.10), "R": Vector3(-0.18, 1.26, 0.10), "left_twist": 40.0, "right_twist": -40.0}, "soft"],
		[0.21, {"pitch": 18.0, "hips": Vector3(0, -0.07, 0.22), "L": Vector3(0.16, 1.32, 0.88), "R": Vector3(-0.16, 1.32, 0.88), "left_twist": 60.0, "right_twist": -60.0, "right_heel": 38.0}, "in"],
		[0.28, {"pitch": 20.0, "hips": Vector3(0, -0.07, 0.24), "L": Vector3(0.16, 1.32, 0.90), "R": Vector3(-0.16, 1.32, 0.90), "left_twist": 60.0, "right_twist": -60.0, "right_heel": 40.0}, "out"],
		[0.60, {}, "soft"]],
	"dodge_left": [
		[0.13, {"hips": Vector3(0.24, -0.16, 0.0), "roll": -24.0, "yaw": -12.0, "pitch": 12.0, "head": Vector3(0, 0, -8)}, "out"],
		[0.26, {"hips": Vector3(0.26, -0.18, 0.04), "roll": -26.0, "yaw": -14.0, "pitch": 14.0, "head": Vector3(0, 0, -8)}, "soft"],
		[0.48, {}, "soft"]],
	"dodge_right": [
		[0.13, {"hips": Vector3(-0.24, -0.16, 0.0), "roll": 24.0, "yaw": 12.0, "pitch": 12.0, "head": Vector3(0, 0, 8)}, "out"],
		[0.26, {"hips": Vector3(-0.26, -0.18, 0.04), "roll": 26.0, "yaw": 14.0, "pitch": 14.0, "head": Vector3(0, 0, 8)}, "soft"],
		[0.48, {}, "soft"]],
	"dodge_back": [
		[0.12, {"hips": Vector3(0, -0.06, -0.20), "pitch": -24.0, "head": Vector3(12, 0, 0), "L": Vector3(0.2, 1.36, -0.02), "R": Vector3(-0.2, 1.30, -0.14)}, "out"],
		[0.25, {"hips": Vector3(0, -0.07, -0.22), "pitch": -26.0, "head": Vector3(12, 0, 0), "L": Vector3(0.2, 1.36, -0.04), "R": Vector3(-0.2, 1.30, -0.16)}, "soft"],
		[0.48, {}, "soft"]],
	# hit_left: struck on the actor's left side of the face, and so on.
	"hit_left": [
		[0.05, {"yaw": -30.0, "roll": 14.0, "pitch": 6.0, "head": Vector3(6, -34, 20), "hips": Vector3(-0.08, -0.05, -0.05), "L": Vector3(0.26, 1.20, 0.22), "R": Vector3(-0.30, 1.10, 0.08)}, "out"],
		[0.14, {"yaw": -36.0, "roll": 18.0, "pitch": 12.0, "head": Vector3(10, -28, 16), "hips": Vector3(-0.12, -0.09, -0.08), "L": Vector3(0.28, 1.10, 0.20), "R": Vector3(-0.34, 1.02, 0.06), "left_heel": 14.0}, "out"],
		[0.42, {}, "soft"]],
	"hit_right": [
		[0.05, {"yaw": 30.0, "roll": -14.0, "pitch": 6.0, "head": Vector3(6, 34, -20), "hips": Vector3(0.08, -0.05, -0.05), "L": Vector3(0.30, 1.12, 0.12), "R": Vector3(-0.26, 1.18, 0.12)}, "out"],
		[0.14, {"yaw": 36.0, "roll": -18.0, "pitch": 12.0, "head": Vector3(10, 28, -16), "hips": Vector3(0.12, -0.09, -0.08), "L": Vector3(0.34, 1.04, 0.08), "R": Vector3(-0.28, 1.10, 0.10), "right_heel": 14.0}, "out"],
		[0.42, {}, "soft"]],
	"hit_front": [
		[0.05, {"pitch": -16.0, "head": Vector3(-30, 6, 0), "hips": Vector3(0, -0.04, -0.12), "L": Vector3(0.30, 1.22, 0.16), "R": Vector3(-0.32, 1.12, 0.06)}, "out"],
		[0.15, {"pitch": -22.0, "head": Vector3(-20, 6, 0), "hips": Vector3(0, -0.08, -0.19), "L": Vector3(0.36, 1.12, 0.12), "R": Vector3(-0.38, 1.04, 0.0), "right_foot": Vector3(-0.02, 0, -0.16)}, "out"],
		[0.44, {}, "soft"]],
	"hit_body": [
		[0.06, {"pitch": 34.0, "head": Vector3(14, 0, 0), "hips": Vector3(0, -0.08, -0.16), "L": Vector3(0.14, 1.02, 0.26), "R": Vector3(-0.12, 0.98, 0.24)}, "out"],
		[0.20, {"pitch": 42.0, "head": Vector3(20, 0, 0), "hips": Vector3(0, -0.14, -0.20), "L": Vector3(0.10, 0.95, 0.26), "R": Vector3(-0.10, 0.92, 0.24)}, "out"],
		[0.55, {}, "soft"]],
	"hit_back": [
		[0.06, {"pitch": -20.0, "head": Vector3(-20, 0, 0), "hips": Vector3(0, -0.03, 0.14), "L": Vector3(0.40, 1.20, 0.05), "R": Vector3(-0.42, 1.16, -0.02)}, "out"],
		[0.18, {"pitch": 14.0, "hips": Vector3(0, -0.08, 0.20), "L": Vector3(0.32, 1.10, 0.30), "R": Vector3(-0.32, 1.06, 0.24), "right_foot": Vector3(0, 0, 0.12)}, "soft"],
		[0.46, {}, "soft"]],
	"block_hit": [
		[0.05, {"pitch": -6.0, "hips": Vector3(0, -0.04, -0.09), "L": Vector3(0.09, 1.50, 0.20), "R": Vector3(-0.09, 1.50, 0.18), "head": Vector3(10, 0, 0)}, "out"],
		[0.30, {"L": Vector3(0.09, 1.48, 0.26), "R": Vector3(-0.09, 1.48, 0.24), "head": Vector3(8, 0, 0)}, "soft"]],
	"block": [
		[0.0, {"L": Vector3(0.09, 1.48, 0.26), "R": Vector3(-0.09, 1.48, 0.24), "head": Vector3(8, 0, 0), "hips": Vector3(0, -0.03, 0)}, "soft"],
		[0.55, {"L": Vector3(0.09, 1.47, 0.27), "R": Vector3(-0.09, 1.47, 0.25), "head": Vector3(8, 0, 0), "hips": Vector3(0, -0.045, 0)}, "soft"],
		[1.10, {"L": Vector3(0.09, 1.48, 0.26), "R": Vector3(-0.09, 1.48, 0.24), "head": Vector3(8, 0, 0), "hips": Vector3(0, -0.03, 0)}, "soft"]],
	"guard": [
		[0.0, {}, "soft"],
		[0.24, {"hips": Vector3(0.012, -0.028, 0.01), "yaw": 2.0, "L": Vector3(0.165, 1.35, 0.19), "R": Vector3(-0.12, 1.31, 0.05)}, "soft"],
		[0.48, {"hips": Vector3(0.02, 0.0, 0.0), "yaw": 0.0}, "soft"],
		[0.72, {"hips": Vector3(-0.012, -0.028, 0.01), "yaw": -2.5, "L": Vector3(0.17, 1.35, 0.20), "R": Vector3(-0.115, 1.32, 0.04)}, "soft"],
		[0.96, {}, "soft"]]
}
const LOOPING := ["block", "guard"]
const CONTACT := {"jab": 0.095, "cross": 0.105, "hook": 0.12, "uppercut": 0.13, "body": 0.115, "kick": 0.15, "charged": 0.20, "wild": 0.27, "shove": 0.21}

var rig: Array
var rests: Array
var id := {}
var base: Array[Transform3D] = []
var library := AnimationLibrary.new()


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	rig = Rig.rig()
	for i in rig.size():
		id[rig[i][0]] = i
	rests = load("res://assets/characters/male_adult_06.rig.res").get_meta("rests")
	base = _stance()
	for name in moves:
		_bake(name, moves[name])
	assert(ResourceSaver.save(library, "res://assets/characters/fight.res", ResourceSaver.FLAG_COMPRESS) == OK)
	print("moves: ", library.get_animation_list().size(), " guard fists ", base[id["Fist.L"]].origin, base[id["Fist.R"]].origin, " feet ", base[id["Foot.L"]].origin, base[id["Foot.R"]].origin)
	quit()


## Global pose of the last frame of the retargeted "guard" clip.
func _stance() -> Array[Transform3D]:
	var clip: Animation = load("res://assets/characters/motion.res").get_animation("guard")
	var pose: Array[Transform3D] = []
	for i in rig.size():
		var parent: int = rig[i][2]
		var rest: Transform3D = rests[i] if parent < 0 else rests[parent].affine_inverse() * rests[i]
		var track := clip.find_track(NodePath("Skeleton3D:" + rig[i][0]), Animation.TYPE_ROTATION_3D)
		rest.basis = Basis(clip.rotation_track_interpolate(track, clip.length))
		if parent < 0:
			rest.origin = clip.position_track_interpolate(clip.find_track(NodePath("Skeleton3D:Body"), Animation.TYPE_POSITION_3D), clip.length) * (rests[0].origin.y / 0.9)
			pose.append(rest)
		else:
			pose.append(pose[parent] * rest)
	return pose


func _complete(key: Dictionary) -> Dictionary:
	var full := REST.duplicate()
	full.merge(key, true)
	full["left"] = key["L"] - base[id["Fist.L"]].origin if key.has("L") else Vector3.ZERO
	full["right"] = key["R"] - base[id["Fist.R"]].origin if key.has("R") else Vector3.ZERO
	return full


func _bake(name: String, keys: Array) -> void:
	var times := [0.0]
	var poses := [_complete({})]
	var eases := ["soft"]
	for key in keys:
		if key[0] == 0.0:
			poses[0] = _complete(key[1])
			continue
		times.append(key[0])
		poses.append(_complete(key[1]))
		eases.append(key[2])
	var length: float = times[-1]
	var frames := roundi(length * FPS)
	var animation := Animation.new()
	animation.length = length
	animation.step = 1.0 / FPS
	animation.loop_mode = Animation.LOOP_LINEAR if name in LOOPING else Animation.LOOP_NONE
	for bone in rig:
		animation.track_set_path(animation.add_track(Animation.TYPE_ROTATION_3D), NodePath("Skeleton3D:" + bone[0]))
	var root_track := animation.add_track(Animation.TYPE_POSITION_3D)
	animation.track_set_path(root_track, NodePath("Skeleton3D:Body"))
	var last: Array[Quaternion] = []
	for f in frames + 1:
		var time := length * f / frames
		var k := 1
		while k < times.size() - 1 and time > times[k]:
			k += 1
		var u := clampf((time - times[k - 1]) / (times[k] - times[k - 1]), 0.0, 1.0)
		match eases[k]:
			"in": u = u * u * (1.6 - 0.6 * u)
			"out": u = 1.0 - (1.0 - u) * (1.0 - u)
			"soft": u = u * u * (3.0 - 2.0 * u)
		var state := {}
		for channel in REST:
			state[channel] = lerp(poses[k - 1][channel], poses[k][channel], u)
		var pose := _solve(state)
		for b in rig.size():
			var parent: int = rig[b][2]
			var local: Basis = pose[b].basis if parent < 0 else pose[parent].basis.inverse() * pose[b].basis
			var value := local.orthonormalized().get_rotation_quaternion()
			if last.size() > b and last[b].dot(value) < 0.0:
				value = -value
			if last.size() > b:
				last[b] = value
			else:
				last.append(value)
			animation.rotation_track_insert_key(b, time, value)
		animation.position_track_insert_key(root_track, time, pose[0].origin * (0.9 / rests[0].origin.y))
	animation.optimize(0.002, 0.003, 4)
	if CONTACT.has(name):
		animation.set_meta("contact", CONTACT[name])
	library.add_animation(name, animation)


func _turn(yaw: float, pitch: float, roll: float) -> Basis:
	return Basis(Vector3.UP, deg_to_rad(yaw)) * Basis(Vector3.RIGHT, deg_to_rad(pitch)) * Basis(Vector3.BACK, deg_to_rad(roll))


func _solve(state: Dictionary) -> Array[Transform3D]:
	var pose: Array[Transform3D] = base.duplicate()
	var hips := Basis(Vector3.UP, deg_to_rad(state.hips_yaw))
	pose[0] = Transform3D(hips * base[0].basis, base[0].origin + state.hips)
	var bend := hips
	for name in ["Abdomen", "Chest", "Torso"]:
		var i: int = id[name]
		pose[i].origin = pose[rig[i][2]] * (base[rig[i][2]].affine_inverse() * base[i].origin)
		bend = bend * _turn(state.yaw / 3.0, state.pitch / 3.0, state.roll / 3.0)
		pose[i].basis = bend * base[i].basis
	# The head mostly keeps looking at the opponent.
	var gaze := Basis(bend.get_rotation_quaternion().slerp(Quaternion.IDENTITY, 0.8)) * _turn(state.head.y, state.head.x, state.head.z)
	var neck: int = id["Neck"]
	pose[neck].origin = pose[id["Torso"]] * (base[id["Torso"]].affine_inverse() * base[neck].origin)
	pose[neck].basis = Basis(bend.get_rotation_quaternion().slerp(gaze.get_rotation_quaternion(), 0.5)) * base[neck].basis
	var head: int = id["Head"]
	pose[head].origin = pose[neck] * (base[neck].affine_inverse() * base[head].origin)
	pose[head].basis = gaze * base[head].basis
	for side in ["L", "R"]:
		var word := "left" if side == "L" else "right"
		var clavicle: int = id["Shoulder." + side]
		var torso: int = id["Torso"]
		pose[clavicle] = pose[torso] * (base[torso].affine_inverse() * base[clavicle])
		var upper: int = id["UpperArm." + side]
		pose[upper].origin = pose[clavicle] * (base[clavicle].affine_inverse() * base[upper].origin)
		var target: Vector3 = base[id["Fist." + side]].origin + state[word]
		# Reaching pulls the shoulder blade forward a little.
		var reach: Vector3 = target - pose[upper].origin
		pose[upper].origin += reach.normalized() * clampf(reach.length() - 0.44, 0.0, 0.06)
		var pole: Vector3 = state[word + "_pole"]
		var guard_pole: Vector3 = bend * _bend_direction(base[upper].origin, base[id["LowerArm." + side]].origin, base[id["Fist." + side]].origin)
		pole = guard_pole.lerp(bend * pole.normalized(), clampf(pole.length(), 0.0, 1.0)) if pole.length() > 0.01 else guard_pole
		_limb(pose, upper, id["LowerArm." + side], id["Fist." + side], target, pole)
		var fist: int = id["Fist." + side]
		var axis: Vector3 = (pose[fist].origin - pose[id["LowerArm." + side]].origin).normalized()
		var twist: float = deg_to_rad(state[word + "_twist"])
		pose[id["LowerArm." + side]].basis = Basis(axis, twist * 0.5) * pose[id["LowerArm." + side]].basis
		# Straighten the wrist as the punch extends.
		pose[fist].basis = Basis(axis, twist) * pose[fist].basis
		for i in rig.size():
			if i > fist and i <= fist + 10:
				var up: int = rig[i][2]
				pose[i] = pose[up] * (base[up].affine_inverse() * base[i])
		var thigh: int = id["UpperLeg." + side]
		var calf: int = id["LowerLeg." + side]
		var foot: int = id["Foot." + side]
		var toe: int = id["Toe." + side]
		pose[thigh].origin = pose[0] * (base[0].affine_inverse() * base[thigh].origin)
		var heel: float = deg_to_rad(state[word + "_heel"])
		var pivot := Basis(Vector3.UP, deg_to_rad(state[word + "_foot_yaw"])) * Basis(base[foot].basis.orthonormalized() * Vector3.ZERO + Vector3.RIGHT, heel)
		var ball: Vector3 = base[toe].origin + state[word + "_foot"]
		var ankle: Vector3 = ball + pivot * (base[foot].origin - base[toe].origin)
		var knee: Vector3 = Basis(Vector3.UP, deg_to_rad(state.hips_yaw + state[word + "_foot_yaw"]) * 0.5) * _bend_direction(base[thigh].origin, base[calf].origin, base[foot].origin)
		_limb(pose, thigh, calf, foot, ankle, knee)
		pose[foot].basis = pivot * base[foot].basis
		pose[toe].origin = pose[foot] * (base[foot].affine_inverse() * base[toe].origin)
		pose[toe].basis = (Basis(Vector3.UP, deg_to_rad(state[word + "_foot_yaw"])) if heel > 0.0 else pivot) * base[toe].basis
	return pose


func _bend_direction(root_point: Vector3, middle: Vector3, tip: Vector3) -> Vector3:
	var axis := (tip - root_point).normalized()
	var offset := middle - root_point
	return (offset - axis * offset.dot(axis)).normalized()


func _limb(pose: Array[Transform3D], upper: int, lower: int, end: int, target: Vector3, pole: Vector3) -> void:
	var a := base[upper].origin.distance_to(base[lower].origin)
	var b := base[lower].origin.distance_to(base[end].origin)
	var from := pose[upper].origin
	var line := target - from
	var distance := clampf(line.length(), absf(a - b) + 0.02, (a + b) * 0.992)
	var axis := line.normalized()
	var along := (a * a - b * b + distance * distance) / (2.0 * distance)
	var side := (pole - axis * pole.dot(axis)).normalized()
	var middle := from + axis * along + side * sqrt(maxf(0.0, a * a - along * along))
	var tip := from + axis * distance
	var hinge_base := (base[lower].origin - base[upper].origin).cross(base[end].origin - base[lower].origin).normalized()
	var hinge := (middle - from).cross(tip - middle).normalized()
	pose[upper].basis = _frame(middle - from, hinge) * _frame(base[lower].origin - base[upper].origin, hinge_base).inverse() * base[upper].basis
	pose[lower].origin = middle
	var turn := _frame(tip - middle, hinge) * _frame(base[end].origin - base[lower].origin, hinge_base).inverse()
	pose[lower].basis = turn * base[lower].basis
	pose[end].origin = tip
	pose[end].basis = turn * base[end].basis


func _frame(direction: Vector3, normal: Vector3) -> Basis:
	var x := direction.normalized()
	var z := normal.normalized()
	return Basis(x, z.cross(x), z)
