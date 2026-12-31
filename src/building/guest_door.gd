class_name GuestDoor
extends Node3D
## One room door: number, lock, and the light that leaks out below it.

enum Glow { DARK, LAMP, TELEVISION }

signal knocked
signal tried

@export_range(1, 12) var room: int = 1

## What shows below the door.
var glow: Glow = Glow.DARK:
	set(value):
		glow = value
		_show_glow(1.0)
## 1 = a television turned up too loud.
var loudness: float = 1.0
var swing: SwingDoor
var touch: Touchable
var _strip: MeshInstance3D
var _spill: OmniLight3D
var _material: StandardMaterial3D
var _shape: CollisionShape3D
var _noise := FastNoiseLite.new()
var _time: float = 0.0


func _ready() -> void:
	swing = get_node("Swing") as SwingDoor
	_strip = get_node("Glow") as MeshInstance3D
	_spill = get_node("Spill") as OmniLight3D
	_shape = get_node("Body/Shape") as CollisionShape3D
	_material = _strip.get_active_material(0).duplicate() as StandardMaterial3D
	_strip.material_override = _material
	var number := get_node("Number") as MeshInstance3D
	# the browser version already has each number as a plain mesh
	if number.mesh is TextMesh:
		var text := number.mesh.duplicate() as TextMesh
		text.text = str(room)
		number.mesh = text
	_noise.frequency = 1.0
	_noise.seed = room
	touch = Touchable.box(self, "Knock", Vector3(0.90, 2.0, 0.10), Vector3(0.0, 1.02, 0.03))
	touch.used.connect(func() -> void: tried.emit())
	glow = glow


func _process(delta: float) -> void:
	_shape.disabled = swing.amount > 0.15
	if glow != Glow.TELEVISION:
		return
	# a television changes picture every few seconds and never quite stands still
	_time += delta
	var cut: float = _noise.get_noise_1d(floorf(_time * 0.7) * 17.3)
	_show_glow(clampf(0.7 + cut * 0.9 + _noise.get_noise_1d(_time * 5.0) * 0.25, 0.1, 1.4))


func _show_glow(level: float) -> void:
	if _strip == null:
		return
	var colour := Color(1.0, 0.72, 0.40)
	if glow == Glow.TELEVISION:
		colour = Color(0.55, 0.70, 1.0)
	_strip.visible = glow != Glow.DARK
	_spill.visible = glow != Glow.DARK
	_material.emission = colour
	_material.emission_energy_multiplier = 1.4 * level
	_spill.light_color = colour
	_spill.light_energy = 0.10 * level
