class_name Person
extends Node3D
## One Rocketbox person: model, skin, breathing, blinking, walking, and eyes
## and a head that look at things. What they do and say is decided elsewhere.

## Reached the last point of walk().
signal arrived

const FOLDER: String = "res://assets/rocketbox/"
## Where guests stand: next to the speaker in the glass, not behind it.
const AT_GLASS := Vector3(0.17, 0.0, -0.44)
## Render layer for lamps that only shine on people (browser version).
const LAYER: int = 1 << 3
const NOISE: Texture2D = preload("res://assets/generated/macro_noise.png")
const SKIN: Shader = preload("res://shaders/person_skin.gdshader")
const HAIR: Shader = preload("res://shaders/person_hair.gdshader")

## Folder name below assets/rocketbox.
@export var who: StringName = &"dale"
@export_range(0.0, 1.0) var wetness: float = 0.0:
	set(value):
		wetness = value
		for material: ShaderMaterial in _materials:
			material.set_shader_parameter("wetness", value)
## Seconds an eyelid stays shut, from closing to open again. People: 0.10 to 0.25.
@export var blink_length: float = 0.18
@export var gloves: bool = false
@export var motion: StringName = &"m_idle_breathe_01"

## What the eyes follow. Null looks straight ahead.
var gaze: Node3D:
	set(value):
		gaze = value
		if _head_turn != null:
			_head_turn.target = value
var walking: bool = false
var _head_turn: HeadTurn
var _path: PackedVector3Array = []
var _facing: float = 0.0
var _speeds: Dictionary[StringName, float] = {}
var _talk_left: float = 0.0
var _talk_time: float = 0.0
var _noise := FastNoiseLite.new()
var _head: MeshInstance3D
var _skeleton: Skeleton3D
var _player: AnimationPlayer
var _materials: Array[ShaderMaterial] = []
var _shapes: Dictionary[StringName, int] = {}
var _rng := RandomNumberGenerator.new()
var _next_blink: float = 1.5
var _blink_time: float = -1.0


func _ready() -> void:
	_rng.seed = hash(who)
	_noise.frequency = 1.0
	_facing = rotation.y
	add_to_group(&"people")
	var model: Node3D = (load("%s%s/%s.gltf" % [FOLDER, who, who]) as PackedScene).instantiate()
	add_child(model)
	_skeleton = model.find_children("*", "Skeleton3D", true, false)[0]
	_head = model.find_child("Head", true, false) as MeshInstance3D
	var body := model.find_child("Body", true, false) as MeshInstance3D
	for i: int in _head.mesh.get_blend_shape_count():
		_shapes[(_head.mesh as ArrayMesh).get_blend_shape_name(i)] = i
	body.set_surface_override_material(0, _skin("body"))
	for s: int in _head.mesh.get_surface_count():
		var bald: bool = not ResourceLoader.exists("%s%s/hair.png" % [FOLDER, who])
		var is_skin: bool = bald or _head.mesh.surface_get_material(s).resource_name == "head"
		_head.set_surface_override_material(s, _skin("head") if is_skin else _hair())
	for mesh: MeshInstance3D in [body, _head]:
		mesh.gi_mode = GeometryInstance3D.GI_MODE_DYNAMIC
		mesh.layers |= LAYER
	wetness = wetness
	_head_turn = HeadTurn.new()
	_head_turn.target = gaze
	_skeleton.add_child(_head_turn)
	_player = AnimationPlayer.new()
	_skeleton.get_parent().add_child(_player)
	_player.add_animation_library("", AnimationLibrary.new())
	play(motion, 0.0)


## Everything one person needs, loaded. Hold on to it and they walk in without a hitch.
static func load_all(who: StringName, voice: String) -> Array[Resource]:
	var found: Array[Resource] = [load("%s%s/%s.gltf" % [FOLDER, who, who])]
	for file: String in ["head_color.jpg", "head_normal.jpg", "head_mask.jpg", "body_color.jpg", "body_normal.jpg", "body_mask.jpg", "hair.png"]:
		var path: String = "%s%s/%s" % [FOLDER, who, file]
		if ResourceLoader.exists(path):
			found.append(load(path))
	for file: String in ResourceLoader.list_directory(FOLDER + "motion"):
		if file.begins_with(voice) and file.ends_with(".gltf"):
			found.append(load(FOLDER + "motion/" + file))
	return found


func _process(delta: float) -> void:
	_blink(delta)
	_look()
	_talk(delta)
	if walking:
		_step(delta)
	rotation.y = rotate_toward(rotation.y, _facing, absf(angle_difference(rotation.y, _facing)) * minf(delta * 4.0, 1.0))


## "m_" or "f_", as in the names of the movements.
func voice() -> String:
	return "f_" if String(motion).begins_with("f_") else "m_"


## Walks through the points, then turns to look along `face` (radians).
func walk(points: PackedVector3Array, face: float = 0.0, pace: StringName = &"walk_neutral_01") -> void:
	_path = points.duplicate()
	_path.append(Vector3(face, 0.0, 0.0))
	walking = _path.size() > 1
	play(StringName(voice() + pace), 0.35)


func stop() -> void:
	walking = false
	_path.clear()
	play(motion, 0.4)


func _step(delta: float) -> void:
	var left: Vector3 = _path[0] - global_position
	left.y = 0.0
	var speed: float = _speeds.get(StringName(_player.current_animation), 1.0)
	var stride: float = speed * delta
	if left.length() <= stride:
		global_position = Vector3(_path[0].x, global_position.y, _path[0].z)
		_path.remove_at(0)
		if _path.size() == 1:
			_facing = _path[0].x
			stop()
			arrived.emit()
		return
	global_position += left.normalized() * stride
	_facing = atan2(left.x, left.z)


## Turns on the spot.
func face_towards(angle: float) -> void:
	_facing = angle


## Moves the mouth for a while, as if speaking.
func talk(seconds: float) -> void:
	_talk_left = seconds
	_talk_time = 0.0


func is_talking() -> bool:
	return _talk_left > 0.0


## Syllables: the jaw opens four to five times a second, lips change slower.
func _talk(delta: float) -> void:
	if _talk_left <= 0.0:
		return
	_talk_left -= delta
	_talk_time += delta
	var strength: float = smoothstep(0.0, 0.15, _talk_time) * smoothstep(0.0, 0.2, _talk_left)
	var pause: float = smoothstep(-0.45, -0.2, _noise.get_noise_1d(_talk_time * 0.9))
	var open: float = maxf(sin(_talk_time * TAU * 4.4 + _noise.get_noise_1d(_talk_time * 2.0 + 50.0) * 5.0), 0.0) * strength * pause
	var round_lips: float = clampf(_noise.get_noise_1d(_talk_time * 2.6 + 90.0) * 2.0, 0.0, 1.0)
	shape(&"JawOpen", open * 0.28)
	shape(&"aa", open * (1.0 - round_lips) * 0.45)
	shape(&"O", open * round_lips * 0.55)
	shape(&"E", clampf(-_noise.get_noise_1d(_talk_time * 3.1 + 20.0) * 1.4, 0.0, 1.0) * strength * pause * 0.4)
	shape(&"PP", smoothstep(0.75, 1.0, -sin(_talk_time * TAU * 1.3)) * strength * 0.5)


## Starts a movement and fades over from the last one.
func play(id: StringName, fade: float = 0.5) -> void:
	var library: AnimationLibrary = _player.get_animation_library("")
	if not library.has_animation(id):
		library.add_animation(id, _fitted(id))
	_player.play(id, fade)


## A movement from the library, rewritten for this person's skeleton.
func _fitted(id: StringName) -> Animation:
	var source: Node = (load("%smotion/%s.gltf" % [FOLDER, id]) as PackedScene).instantiate()
	var player := source.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	var animation: Animation = player.get_animation(id).duplicate(true)
	source.free()
	animation.loop_mode = Animation.LOOP_LINEAR
	var hips: Node3D = _skeleton.get_parent()
	for t: int in range(animation.get_track_count() - 1, -1, -1):
		# without a body, the file stores its bones as plain nodes
		var path: NodePath = animation.track_get_path(t)
		var bone: String = path.get_name(path.get_name_count() - 1)
		var index: int = _skeleton.find_bone(bone)
		if bone == String(hips.name):
			animation.track_set_path(t, ^".")
			if animation.track_get_type(t) == Animation.TYPE_POSITION_3D:
				_speeds[id] = _stay_in_place(animation, t) * hips.position.y / 0.9
				_fit_height(animation, t, hips.position.y)
		elif index < 0 or _is_face(index):
			animation.remove_track(t)
		else:
			animation.track_set_path(t, NodePath("%s:%s" % [_skeleton.name, bone]))
	return animation


## Takes the way forward out of a walk and returns its speed, so the person's
## own movement can put it back without the feet sliding.
func _stay_in_place(animation: Animation, track: int) -> float:
	var last: int = animation.track_get_key_count(track) - 1
	var start: Vector3 = animation.track_get_key_value(track, 0)
	var way: Vector3 = (animation.track_get_key_value(track, last) as Vector3) - start
	way.y = 0.0
	if way.length() < 0.5:
		return 0.0
	for k: int in last + 1:
		var place: Vector3 = animation.track_get_key_value(track, k)
		animation.track_set_key_value(track, k, place - way * (animation.track_get_key_time(track, k) / animation.length))
	return way.length() / animation.length


## Recorded with one actor, so taller and shorter people need other hips.
func _fit_height(animation: Animation, track: int, own_height: float) -> void:
	var recorded: Vector3 = animation.track_get_key_value(track, 0)
	for k: int in animation.track_get_key_count(track):
		var place: Vector3 = animation.track_get_key_value(track, k)
		animation.track_set_key_value(track, k, place * (own_height / maxf(recorded.y, 0.1)) if recorded.y > 0.6 else place)


## The face belongs to the face shapes, not to the old face bones.
func _is_face(bone: int) -> bool:
	var parent: int = _skeleton.get_bone_parent(bone)
	while parent >= 0:
		if _skeleton.get_bone_name(parent) == "Bip01 Head":
			return true
		parent = _skeleton.get_bone_parent(parent)
	return false


## 0 to 1. Names as in the model: EyeBlinkLeft, JawOpen, aa, O and so on.
func shape(id: StringName, amount: float) -> void:
	if _shapes.has(id):
		_head.set_blend_shape_value(_shapes[id], amount)


func shape_value(id: StringName) -> float:
	return _head.get_blend_shape_value(_shapes[id]) if _shapes.has(id) else 0.0


func eye_height() -> float:
	return _bone_position("Bip01 LEye").y


func feet_height() -> float:
	return minf(_bone_position("Bip01 L Foot").y, _bone_position("Bip01 R Foot").y)


func _skin(part: String) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = SKIN
	for kind: Array in [["colour_tex", "color"], ["normal_tex", "normal"], ["mask_tex", "mask"]]:
		material.set_shader_parameter(kind[0], load("%s%s/%s_%s.jpg" % [FOLDER, who, part, kind[1]]))
	material.set_shader_parameter("noise_tex", NOISE)
	material.set_shader_parameter("head", part == "head")
	material.set_shader_parameter("gloves", float(gloves))
	_materials.append(material)
	return material


func _hair() -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = HAIR
	material.set_shader_parameter("hair_tex", load("%s%s/hair.png" % [FOLDER, who]))
	_materials.append(material)
	return material


func _blink(delta: float) -> void:
	_next_blink -= delta
	if _next_blink <= 0.0:
		_next_blink = _rng.randf_range(2.0, 6.0)
		_blink_time = 0.0
	if _blink_time < 0.0:
		return
	_blink_time += delta / blink_length
	# lids fall faster than they rise
	var shut: float = smoothstep(0.0, 0.35, _blink_time) * (1.0 - smoothstep(0.5, 1.0, _blink_time))
	shape(&"EyeBlinkLeft", shut)
	shape(&"EyeBlinkRight", shut)
	if _blink_time >= 1.0:
		_blink_time = -1.0


func _look() -> void:
	var side: float = 0.0
	var up: float = 0.0
	if gaze != null:
		var head: Transform3D = _skeleton.global_transform * _skeleton.get_bone_global_pose(_skeleton.find_bone("Bip01 Head"))
		var eyes: Vector3 = _bone_position("Bip01 LEye").lerp(_bone_position("Bip01 REye"), 0.5)
		var way: Vector3 = (gaze.global_position - eyes).normalized()
		var ahead: Vector3 = _face_direction(head)
		side = clampf(ahead.signed_angle_to(way, Vector3.UP) / deg_to_rad(30.0), -1.0, 1.0)
		up = clampf((asin(way.y) - asin(ahead.y)) / deg_to_rad(22.0), -1.0, 1.0)
	# positive side = towards the person's own left
	shape(&"EyeLookOutLeft", maxf(side, 0.0))
	shape(&"EyeLookInRight", maxf(side, 0.0))
	shape(&"EyeLookInLeft", maxf(-side, 0.0))
	shape(&"EyeLookOutRight", maxf(-side, 0.0))
	for eye: String in ["Left", "Right"]:
		shape(StringName("EyeLookUp" + eye), maxf(up, 0.0))
		shape(StringName("EyeLookDown" + eye), maxf(-up, 0.0))


## Where the nose points: the head's turn away from its rest pose, applied to
## the way the person stands. The models face +Z.
func _face_direction(head: Transform3D) -> Vector3:
	var rest: Basis = _skeleton.global_basis * _skeleton.get_bone_global_rest(_skeleton.find_bone("Bip01 Head")).basis
	var turn: Basis = head.basis.orthonormalized() * rest.orthonormalized().inverse()
	return (turn * global_basis * Vector3.BACK).normalized()


func _bone_position(bone: String) -> Vector3:
	return _skeleton.global_transform * _skeleton.get_bone_global_pose(_skeleton.find_bone(bone)).origin
