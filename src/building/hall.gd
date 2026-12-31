class_name Hall
extends Node3D
## The passage behind the office and the hall with the guest rooms.

@export var voxel_gi: VoxelGI
## Walls, floor and ceiling: what the light bounces off.
@export var shell: Node3D

## Browser version only: the light baked into textures, and the lamps that
## shine on people, who aren't part of it.
@export var baked: LightmapGI
@export var people_lamps: Array[Light3D] = []

## False while the breaker is out. The exit sign has its own battery.
var powered: bool = true
var doors: Dictionary[int, GuestDoor] = {}
var rooms: Dictionary[int, Node3D] = {}
var closet: SwingDoor
var _lamps: Array[TunedLight] = []
var _baked_light: LightmapGIData
var _reflecting: Dictionary[ReflectionProbe, float] = {}


func _ready() -> void:
	closet = get_node("Closet/Swing") as SwingDoor
	for node: Node in get_node("Rooms").get_children():
		var number: int = String(node.name).to_int()
		if node is GuestDoor:
			doors[number] = node as GuestDoor
		else:
			rooms[number] = node as Node3D
	for lamp: Node in get_node("Lights").find_children("Tuned", "TunedLight", true, false):
		_lamps.append(lamp as TunedLight)
	open_panel.call_deferred(false)


func bake_light() -> void:
	if voxel_gi == null or Quality.in_browser():
		return
	LightBaker.bake(voxel_gi, self)
	# all rooms are built the same, so one bake serves them all
	var data: VoxelGIData = null
	for number: int in rooms:
		var bounce := rooms[number].get_node("Bounce") as VoxelGI
		if data == null:
			rooms[number].visible = true
			LightBaker.bake(bounce, rooms[number])
			rooms[number].visible = false
			data = bounce.data
		bounce.data = data


func _process(_delta: float) -> void:
	# a room only exists while its door is open
	for number: int in doors:
		rooms[number].visible = doors[number].swing.amount > 0.0 or _inside(number)


## The lid of the breaker panel. Closed until the clerk needs it.
func open_panel(open: bool = true) -> void:
	for piece: Node in get_node("Utilities/BreakerPanel").find_children("*door*", "MeshInstance3D", true, false):
		piece.create_tween().tween_property(piece, "rotation", Vector3(0.0, -1.9 if open else 0.0, 0.0), 0.5)


func set_power(on: bool) -> void:
	powered = on
	if baked != null:
		if _baked_light == null:
			_baked_light = baked.light_data
		baked.light_data = _baked_light if on else null
	for lamp: Light3D in people_lamps:
		lamp.visible = on
	# reflections were photographed with the lights on
	for node: Node in find_children("Probe*", "ReflectionProbe", false, false):
		var probe := node as ReflectionProbe
		if not _reflecting.has(probe):
			_reflecting[probe] = probe.intensity
		probe.intensity = _reflecting[probe] * (1.0 if on else 0.04)
	for lamp: TunedLight in _lamps:
		lamp.set_level(1.0 if on else 0.0)


## Is the clerk standing in this room?
func _inside(number: int) -> bool:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return false
	var at: Vector3 = rooms[number].global_transform.affine_inverse() * camera.global_position
	return at.x > 0.0 and at.x < 3.8 and at.z < 0.06 and at.z > -6.2
