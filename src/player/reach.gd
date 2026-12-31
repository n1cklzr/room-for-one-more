class_name Reach
extends Node3D
## The clerk's hands: finds what the eyes rest on, uses it, carries things and
## holds papers up to read. Sits below the camera.

signal aimed(thing: Touchable)
signal put_back

const LONGEST: float = 2.6
## Papers held up to read, in camera space. Tilted back so the lamps reach them.
const READ_LEFT := Transform3D(Basis(Vector3.RIGHT, -0.42), Vector3(-0.082, -0.012, -0.185))
const READ_RIGHT := Transform3D(Basis(Vector3.RIGHT, -0.42), Vector3(0.058, -0.016, -0.195))
const CARRY := Transform3D(Basis.IDENTITY, Vector3(0.16, -0.13, -0.32))
## A stack in both arms, just at the lower edge of view.
const CARRY_BIG := Transform3D(Basis.IDENTITY, Vector3(0.03, -0.47, -0.50))

var target: Touchable
var carrying: Node3D
## While something has to be finished first, papers stay up.
var locked: bool = false
var reading: Array[Paper] = []
## Extra tilt while reading, moved by the mouse or a finger.
var tilt: Vector2 = Vector2.ZERO
var _reading_light: OmniLight3D
var _homes: Dictionary[Node3D, Transform3D] = {}
var _parents: Dictionary[Node3D, Node] = {}


func _ready() -> void:
	# A page held against the lamps would be too dark to read, although a real
	# eye manages. This one shines on papers only.
	_reading_light = OmniLight3D.new()
	_reading_light.light_cull_mask = Paper.LAYER
	_reading_light.omni_range = 0.8
	_reading_light.light_specular = 0.0
	_reading_light.light_color = Color(1.0, 0.96, 0.88)
	_reading_light.light_energy = 0.0
	_reading_light.position = Vector3(0.0, 0.10, 0.05)
	add_child(_reading_light)


func _physics_process(_delta: float) -> void:
	var found: Touchable = null
	if reading.is_empty():
		found = touch_along(-global_basis.z)
	if found != target:
		target = found
		aimed.emit(target)


func _process(delta: float) -> void:
	_reading_light.light_energy = move_toward(_reading_light.light_energy, 0.0 if reading.is_empty() else Tuning.num("light/reading"), delta * 0.6)
	_reading_light.visible = _reading_light.light_energy > 0.0
	for i: int in reading.size():
		var pose: Transform3D = READ_LEFT if i == 0 and reading.size() > 1 else (READ_RIGHT if reading.size() > 1 else READ_RIGHT.translated(Vector3(-0.058, 0.0, 0.0)))
		pose.basis = pose.basis * Basis.from_euler(Vector3(tilt.y, tilt.x, 0.0))
		reading[i].transform = reading[i].transform.interpolate_with(pose, 1.0 - exp(-delta * 9.0))
	if carrying != null:
		carrying.transform = carrying.transform.interpolate_with(CARRY_BIG if carrying is MeshInstance3D else CARRY, 1.0 - exp(-delta * 9.0))
	tilt = tilt.lerp(Vector2.ZERO, 1.0 - exp(-delta * 0.8))


func touch_along(way: Vector3) -> Touchable:
	var query := PhysicsRayQueryParameters3D.create(global_position, global_position + way * LONGEST, Touchable.LAYER)
	query.collide_with_areas = true
	query.collide_with_bodies = false
	var skip: Array[RID] = []
	for i: int in 4:
		query.exclude = skip
		var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
		if hit.is_empty():
			return null
		var thing := hit["collider"] as Touchable
		if thing != null and thing.enabled and global_position.distance_to(hit["position"] as Vector3) <= thing.reach:
			return thing
		skip.append(hit["rid"] as RID)
	return null


## Uses what is under the eyes, or puts the papers down. False if nothing happened.
func use(thing: Touchable = target) -> bool:
	if not reading.is_empty():
		if not locked:
			put_down()
		return true
	if thing == null or not thing.enabled:
		return false
	thing.used.emit()
	return true


## Picks papers up to read them.
func read(papers: Array[Paper]) -> void:
	put_down()
	for paper: Paper in papers:
		_take(paper)
		reading.append(paper)
	tilt = Vector2.ZERO


func put_down() -> void:
	if reading.is_empty():
		return
	for paper: Paper in reading:
		_return(paper)
	reading.clear()
	put_back.emit()


func carry(thing: Node3D) -> void:
	_take(thing)
	carrying = thing


## Lets go of the carried thing. Back where it came from unless `place` is given.
func drop(place: Node3D = null) -> Node3D:
	var thing: Node3D = carrying
	carrying = null
	if thing != null and place == null:
		_return(thing)
	elif thing != null:
		_homes.erase(thing)
		_parents.erase(thing)
		thing.reparent(place, true)
	return thing


func _take(thing: Node3D) -> void:
	if not _homes.has(thing):
		_homes[thing] = thing.transform
		_parents[thing] = thing.get_parent()
	thing.reparent(self, true)


func _return(thing: Node3D) -> void:
	if not is_instance_valid(thing):
		return
	thing.reparent(_parents[thing], true)
	var way: Tween = thing.create_tween()
	way.tween_property(thing, "transform", _homes[thing], 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_homes.erase(thing)
	_parents.erase(thing)
