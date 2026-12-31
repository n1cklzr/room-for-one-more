class_name Touchable
extends Area3D
## Something the clerk can use by hand: looks for nothing, just says what it is
## and reports when it is used.

signal used

const LAYER: int = 1 << 4

@export var prompt: String = ""
@export var enabled: bool = true
## Metres from the eyes.
@export var reach: float = 1.9


## A box to touch, `size` metres large, at `at` in the parent's space.
static func box(parent: Node3D, text: String, size: Vector3, at: Vector3 = Vector3.ZERO) -> Touchable:
	var area := Touchable.new()
	area.prompt = text
	var shape := CollisionShape3D.new()
	var form := BoxShape3D.new()
	form.size = size
	shape.shape = form
	area.add_child(shape)
	area.position = at
	parent.add_child(area)
	return area


func _ready() -> void:
	collision_layer = LAYER
	collision_mask = 0
	monitoring = false
