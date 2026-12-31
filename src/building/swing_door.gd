class_name SwingDoor
extends Node
## A door on a hinge. Turns its pieces around the hinge without moving them in
## the scene tree, opens for people who come close, and closes slowly like a
## door with a tired closer.

signal opened
signal closed

## Everything that swings. All of them share one parent.
@export var pieces: Array[NodePath] = []
## Hinge position in the parent's space.
@export var hinge: Vector3
## Open angle in degrees. The sign decides the direction.
@export var angle: float = 82.0
@export var opens_for_people: bool = true
@export var reach: float = 1.15
@export var open_seconds: float = 0.8
@export var close_seconds: float = 2.6

## 0 = shut, 1 = wide open.
var amount: float = 0.0
var held_open: bool = false
## How far it may open: 1 = all the way.
var limit: float = 1.0
var _was_open: bool = false
var _rest: Dictionary[Node3D, Transform3D] = {}
## Where the closed door stands, on the floor.
var _middle: Vector3 = Vector3.ZERO


func _ready() -> void:
	for path: NodePath in pieces:
		var piece := get_node(path) as Node3D
		_rest[piece] = piece.transform
		_middle += piece.global_position * Vector3(1, 0, 1) / pieces.size()


func _process(delta: float) -> void:
	var wanted: bool = held_open or (opens_for_people and _someone_close())
	var before: float = amount
	amount = move_toward(amount, limit if wanted else 0.0, delta / (open_seconds if wanted else close_seconds))
	if amount != before:
		var turn := Transform3D(Basis(Vector3.UP, deg_to_rad(angle) * smoothstep(0.0, 1.0, amount)), Vector3.ZERO)
		var swing: Transform3D = Transform3D(Basis.IDENTITY, hinge) * turn * Transform3D(Basis.IDENTITY, -hinge)
		for piece: Node3D in _rest:
			piece.transform = swing * _rest[piece]
	if wanted and not _was_open:
		_was_open = true
		opened.emit()
	elif amount == 0.0 and _was_open:
		_was_open = false
		closed.emit()


func _someone_close() -> bool:
	for node: Node in get_tree().get_nodes_in_group(&"people"):
		var person := node as Person
		if person.walking and (person.global_position * Vector3(1, 0, 1)).distance_to(_middle) < reach:
			return true
	return false
