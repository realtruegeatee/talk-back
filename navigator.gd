extends RefCounted

## Path following without a NavigationAgent: repaths a few times a second and
## only while somebody actually chases, flees or walks back to the sidewalk.

const REPATH := 0.4
const WATCH := 0.3

var map: RID
var path := PackedVector3Array()
var index := 0
var age := 99.0
var goal := Vector3.INF
# The map only knows buildings. Parked cars, furniture and people are noticed
# by no longer getting anywhere, and then walked around.
var anchor := Vector3.INF
var watch := 0.0
var detour := 0.0
var side := 1.0
var tries := 0


func clear() -> void:
	path.clear()
	goal = Vector3.INF
	age = 99.0


## Horizontal unit direction towards `target`, or zero when it is reached.
func direction(from: Vector3, target: Vector3, delta: float, reach: float = 0.4) -> Vector3:
	var offset := target - from
	offset.y = 0.0
	if offset.length() < reach:
		return Vector3.ZERO
	var ahead := _follow(from, target, offset, delta)
	_notice_obstacle(from, delta)
	if detour > 0.0:
		detour -= delta
		return (Vector3(-ahead.z, 0, ahead.x) * side + ahead * 0.2).normalized()
	return ahead


func _notice_obstacle(from: Vector3, delta: float) -> void:
	watch += delta
	if watch < WATCH:
		return
	var stuck := from.distance_to(anchor) < 0.15
	watch = 0.0
	anchor = from
	if not stuck:
		if detour <= 0.0:
			tries = maxi(0, tries - 1)
		return
	if detour > 0.0:
		side = -side # this way is blocked as well
	tries = mini(tries + 2, 8)
	detour = 0.35 + 0.2 * tries


func _follow(from: Vector3, target: Vector3, offset: Vector3, delta: float) -> Vector3:
	age += delta
	if age > REPATH and (goal.distance_squared_to(target) > 0.25 or age > 3.0):
		age = 0.0
		goal = target
		index = 1
		path.clear()
		if NavigationServer3D.map_get_iteration_id(map) > 0:
			path = NavigationServer3D.map_get_path(map, from, target, true)
	while index < path.size():
		var step := path[index] - from
		step.y = 0.0
		if step.length() > 0.45:
			return step.normalized()
		index += 1
	return offset.normalized()
