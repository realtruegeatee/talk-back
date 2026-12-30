extends Node

## Animation graph of the player.
##   idle/guard -> gaits driven by ground speed -> guard and block arms
##   -> two alternating one-shots for every action.
## The one-shots alternate so that chained punches cross-fade into each other.

const HumanVisual = preload("res://human_visual.gd")
const HumanRig = preload("res://human_rig.gd")
const BodyModifier = preload("res://body_modifier.gd")
const GAITS := ["m_walk", "m_walk_fast", "m_run", "m_sprint"]
const GAIT_SPEEDS := [1.4, 2.0, 3.3, 6.2]
const LOWER := ["Body", "UpperLeg", "LowerLeg", "Foot", "Toe"]

var model: Node3D
var tree: AnimationTree
var graph: AnimationNodeBlendTree
var body: SkeletonModifier3D
var current := ""
var slot := 0
var strides := PackedFloat32Array()
var phase := 0.0
var guard := 0.0
var guard_target := 0.0
var block := 0.0
var block_target := 0.0
var moving := 0.0
var speed := 0.0
var backwards := false
var idle_time := 0.0


func setup(character: Node3D) -> void:
	model = character
	graph = AnimationNodeBlendTree.new()
	_clip("idle", "m_idle")
	_clip("guard", "fight/guard")
	_clip("guard_arms", "fight/guard")
	_clip("block", "fight/block")
	var gait := AnimationNodeBlendSpace1D.new()
	gait.min_space = 0.0
	gait.max_space = GAIT_SPEEDS[-1]
	gait.sync = true
	for i in GAITS.size():
		var node := AnimationNodeAnimation.new()
		node.animation = GAITS[i]
		gait.add_blend_point(node, GAIT_SPEEDS[i])
		strides.append(HumanVisual.stride(GAITS[i]))
	graph.add_node("gait", gait)
	_scale("gait_rate", "gait")
	_blend("stance", "idle", "guard")
	_blend("move", "stance", "gait_rate")
	graph.get_node("move").sync = true
	_blend("arms", "move", "guard_arms", true)
	_blend("shield", "arms", "block", true)
	var source := "shield"
	for i in 2:
		var name := "shot%d" % i
		_clip(name + "_clip", "fight/jab")
		_scale(name + "_rate", name + "_clip")
		var shot := AnimationNodeOneShot.new()
		_filter(shot)
		graph.add_node(name, shot)
		graph.connect_node(name, 0, source)
		graph.connect_node(name, 1, name + "_rate")
		source = name
	graph.connect_node("output", 0, source)
	tree = AnimationTree.new()
	tree.name = "AnimationTree"
	tree.tree_root = graph
	model.add_child(tree)
	tree.anim_player = tree.get_path_to(HumanVisual.find_animation(model))
	tree.active = true
	body = BodyModifier.new()
	HumanVisual.find_skeleton(model).add_child(body)


func _clip(name: String, clip: String) -> void:
	var node := AnimationNodeAnimation.new()
	node.animation = clip
	graph.add_node(name, node)


func _scale(name: String, input: String) -> void:
	graph.add_node(name, AnimationNodeTimeScale.new())
	graph.connect_node(name, 0, input)


func _blend(name: String, first: String, second: String, upper: bool = false) -> void:
	var node := AnimationNodeBlend2.new()
	if upper:
		_filter(node)
		node.filter_enabled = true
	graph.add_node(name, node)
	graph.connect_node(name, 0, first)
	graph.connect_node(name, 1, second)


func _filter(node: AnimationNode) -> void:
	for bone in HumanRig.rig():
		if not LOWER.has(bone[0].get_slice(".", 0)):
			node.set_filter_path(NodePath("Skeleton3D:" + bone[0]), true)


## Starts an action. `upper` keeps the legs walking underneath.
func play(clip: String, fade_in: float = 0.08, fade_out: float = 0.16, rate: float = 1.0, upper: bool = false) -> void:
	tree.set("parameters/shot%d/request" % slot, AnimationNodeOneShot.ONE_SHOT_REQUEST_FADE_OUT)
	graph.get_node("shot%d" % slot).fadeout_time = maxf(fade_in, 0.05)
	slot = 1 - slot
	graph.get_node("shot%d_clip" % slot).animation = clip
	var shot: AnimationNodeOneShot = graph.get_node("shot%d" % slot)
	shot.fadein_time = fade_in
	shot.fadeout_time = fade_out
	shot.filter_enabled = upper
	tree.set("parameters/shot%d_rate/scale" % slot, rate)
	tree.set("parameters/shot%d/request" % slot, AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
	current = clip


func set_rate(rate: float) -> void:
	tree.set("parameters/shot%d_rate/scale" % slot, rate)


## Ends the running action (looping ones such as sitting never end alone).
func release(fade: float = 0.18) -> void:
	if current.is_empty():
		return
	graph.get_node("shot%d" % slot).fadeout_time = fade
	tree.set("parameters/shot%d/request" % slot, AnimationNodeOneShot.ONE_SHOT_REQUEST_FADE_OUT)
	current = ""


func is_busy() -> bool:
	return bool(tree.get("parameters/shot%d/active" % slot))


## Speed at which the blended gait covers ground in one cycle per second.
func stride_at(value: float) -> float:
	for i in range(1, GAIT_SPEEDS.size()):
		if value <= GAIT_SPEEDS[i]:
			var part := clampf(inverse_lerp(GAIT_SPEEDS[i - 1], GAIT_SPEEDS[i], value), 0.0, 1.0)
			return lerpf(strides[i - 1], strides[i], part)
	return strides[-1]


func _process(delta: float) -> void:
	if not is_instance_valid(tree) or delta <= 0.0:
		return
	guard = move_toward(guard, guard_target, delta * 5.0)
	block = move_toward(block, block_target, delta * 11.0)
	moving = lerpf(moving, clampf((speed - 0.12) / 0.7, 0.0, 1.0), 1.0 - exp(-14.0 * delta))
	var rate := speed / stride_at(speed)
	phase = fposmod(phase + rate * delta * (-1.0 if backwards else 1.0), 1.0)
	tree.set("parameters/gait/blend_position", speed)
	tree.set("parameters/gait_rate/scale", rate * (-1.0 if backwards else 1.0))
	tree.set("parameters/move/blend_amount", moving)
	tree.set("parameters/stance/blend_amount", guard)
	tree.set("parameters/arms/blend_amount", guard * moving * clampf(1.0 - (speed - 3.6) / 1.5, 0.0, 1.0))
	tree.set("parameters/shield/blend_amount", block)
	# Now and then a relaxed idle instead of the same breathing loop.
	idle_time = idle_time + delta if moving < 0.05 and guard < 0.05 and not is_busy() else 0.0
	if idle_time > 9.0:
		idle_time = 0.0
		play(["m_idle_look", "m_idle_stretch", "m_idle_leg", "m_idle_scratch"][randi() % 4], 0.35, 0.4)
