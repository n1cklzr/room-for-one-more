class_name DeskPhone
extends Node3D
## The telephone on the desk. Rings with a flashing lamp, connects rooms.
## Its body is a placeholder; the lamp and what it does are final.

signal answered(room: int)
signal missed(room: int)
## The clerk rang a room.
signal called(room: int)

const RING: float = 2.0
const PAUSE: float = 4.0

var ringing: int = 0
## In use: whoever is on the line is still talking.
var busy: bool = false
var touch: Touchable
var _time: float = 0.0
var _patience: float = 0.0
var _lamp: MeshInstance3D
var _glow: OmniLight3D
var _material := StandardMaterial3D.new()


func _ready() -> void:
	touch = Touchable.box(self, "Call a room", Vector3(0.24, 0.16, 0.26), Vector3.ZERO)
	_lamp = MeshInstance3D.new()
	var bulb := LatheMesh.new()
	bulb.profile = PackedVector2Array([Vector2(0.006, 0.0), Vector2(0.006, 0.003), Vector2(0.004, 0.0055), Vector2(0.0, 0.0065)])
	bulb.segments = 20
	_lamp.mesh = bulb
	_material.albedo_color = Color(0.30, 0.03, 0.02)
	_material.emission_enabled = true
	_material.emission = Color(1.0, 0.10, 0.04)
	_material.emission_energy_multiplier = 0.0
	_material.roughness = 0.25
	_lamp.material_override = _material
	_lamp.position = Vector3(0.07, 0.056, 0.07)
	add_child(_lamp)
	_glow = OmniLight3D.new()
	_glow.light_color = Color(1.0, 0.12, 0.05)
	_glow.omni_range = 0.5
	_glow.light_energy = 0.0
	_glow.position = _lamp.position + Vector3.UP * 0.03
	add_child(_glow)


func ring(room: int, seconds: float = 45.0) -> void:
	ringing = room
	_time = 0.0
	_patience = seconds


func is_sounding() -> bool:
	return ringing > 0 and fposmod(_time, RING + PAUSE) < RING


func pick_up() -> void:
	if ringing > 0:
		var room: int = ringing
		ringing = 0
		answered.emit(room)


func _process(delta: float) -> void:
	var lit: float = 0.0
	if ringing > 0:
		_time += delta
		# the lamp blinks through the pauses, so nobody needs to hear the bell
		lit = 1.0 if is_sounding() and fposmod(_time, 0.14) < 0.09 else (0.35 if fposmod(_time, 1.0) < 0.5 else 0.0)
		if _time > _patience:
			var room: int = ringing
			ringing = 0
			missed.emit(room)
	elif busy:
		lit = 0.6
	_material.emission_energy_multiplier = 5.0 * lit
	_glow.light_energy = 0.05 * lit
