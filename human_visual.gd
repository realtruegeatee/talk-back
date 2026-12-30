extends RefCounted

## Builds actors from the baked Rocketbox cast (see tools/bake_*.gd).
## All meshes, skins and materials are shared; per-actor differences are
## instance uniforms, so a crowd costs no extra materials.

const FOLDER := "res://assets/characters/"
const MOTION = preload("res://assets/characters/motion.res")
const FIGHT = preload("res://assets/characters/fight.res")
const BODY_SHADER = preload("res://assets/characters/character.gdshader")
const HAIR_SHADER = preload("res://assets/characters/hair.gdshader")
const Rig = preload("res://human_rig.gd")

const PLAYER := "male_adult_06"
const MEN := [
	"male_adult_01", "male_adult_02", "male_adult_03", "male_adult_04", "male_adult_05", "male_adult_07",
	"male_adult_09", "male_adult_10", "male_adult_12", "male_adult_13", "male_adult_17", "male_adult_18",
	"business_male_02", "delivery_male_01"
]
const WOMEN := [
	"female_adult_01", "female_adult_02", "female_adult_03", "female_adult_04", "female_adult_05", "female_adult_06",
	"female_adult_07", "female_adult_08", "female_adult_12", "female_adult_14", "female_adult_17", "business_female_01"
]
const JOGGERS := {"m": "sports_male_04", "f": "sports_female_02"}
const POLICE := {"baton": "police_male_07", "taser": "security_female_01", "tactical": "police_male_02"}
const DYES := [
	Color(0.16, 0.3, 0.46), Color(0.56, 0.18, 0.15), Color(0.62, 0.5, 0.24), Color(0.2, 0.36, 0.27),
	Color(0.38, 0.24, 0.42), Color(0.68, 0.65, 0.58), Color(0.12, 0.13, 0.15), Color(0.62, 0.35, 0.2)
]

static var cache := {}


## Stable look for a pedestrian: {"kind", "female", "dye"} (dye alpha 0 keeps the original clothes).
static func casting(id: int) -> Dictionary:
	var roll := absi(hash(id * 7919 + 17))
	var female := roll % 2 == 0
	var pool: Array = WOMEN if female else MEN
	var kind: String = pool[(roll / 2) % pool.size()]
	var dye := Color(1, 1, 1, 0)
	if (roll / 64) % 3 > 0 and not kind.begins_with("business"):
		dye = DYES[(roll / 256) % DYES.size()]
	return {"kind": kind, "female": female, "dye": dye}


static func create(parent: Node3D, kind: String) -> Node3D:
	var parts: Dictionary = _parts(kind)
	var model := Node3D.new()
	model.name = "Model"
	parent.add_child(model)
	var skeleton := Skeleton3D.new()
	skeleton.name = "Skeleton3D"
	var rig: Array = Rig.rig()
	var rests: Array = parts.rests
	for i in rig.size():
		var up: int = rig[i][2]
		skeleton.add_bone(rig[i][0])
		if up >= 0:
			skeleton.set_bone_parent(i, up)
		skeleton.set_bone_rest(i, rests[i] if up < 0 else rests[up].affine_inverse() * rests[i])
	skeleton.reset_bone_poses()
	skeleton.motion_scale = parts.motion_scale
	model.add_child(skeleton)
	var body := MeshInstance3D.new()
	body.name = "Body"
	body.mesh = parts.mesh
	body.skin = parts.skin
	body.set_surface_override_material(0, parts.body)
	if body.mesh.get_surface_count() > 1:
		body.set_surface_override_material(1, parts.hair)
	body.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	skeleton.add_child(body)
	var player := AnimationPlayer.new()
	player.name = "AnimationPlayer"
	model.add_child(player)
	player.add_animation_library("", MOTION)
	player.add_animation_library("fight", FIGHT)
	return model


static func _parts(kind: String) -> Dictionary:
	if cache.has(kind):
		return cache[kind]
	var rig: Resource = load(FOLDER + kind + ".rig.res")
	var rests: Array = rig.get_meta("rests")
	var skin := Skin.new()
	for i in rests.size():
		skin.add_bind(i, rests[i].affine_inverse())
	var body := ShaderMaterial.new()
	body.shader = BODY_SHADER
	body.set_shader_parameter("color_map", load(FOLDER + kind + "_color.webp"))
	body.set_shader_parameter("normal_map", load(FOLDER + kind + "_normal.webp"))
	var hair := ShaderMaterial.new()
	hair.shader = HAIR_SHADER
	if ResourceLoader.exists(FOLDER + kind + "_hair.webp"):
		hair.set_shader_parameter("color_map", load(FOLDER + kind + "_hair.webp"))
	cache[kind] = {
		"mesh": load(FOLDER + kind + ".mesh.res"), "skin": skin, "rests": rests,
		"motion_scale": rig.get_meta("motion_scale"), "body": body, "hair": hair
	}
	return cache[kind]


static func body_of(model: Node3D) -> MeshInstance3D:
	return model.get_node("Skeleton3D/Body")


static func change_shirt(model: Node3D, color: Color) -> void:
	body_of(model).set_instance_shader_parameter("shirt_tint", color)


static func set_flash(model: Node3D, amount: float) -> void:
	body_of(model).set_instance_shader_parameter("flash", amount)


static func find_animation(model: Node3D) -> AnimationPlayer:
	return model.get_node("AnimationPlayer")


static func find_skeleton(model: Node3D) -> Skeleton3D:
	return model.get_node("Skeleton3D")


## Metres travelled per cycle of a gait clip.
static func stride(clip: String) -> float:
	return MOTION.get_animation(clip).get_meta("stride", 1.5)
