class_name WallClock
extends Node
## Sets the hands of the library wall clock. The parent is its ModelPick.

@export_range(0.0, 24.0) var hours: float = 3.0 + 7.0 / 60.0:
	set(value):
		hours = value
		_show()

## Where each hand points in the model as it was made, clockwise from twelve.
var _rest: Dictionary[MeshInstance3D, float] = {}


func _ready() -> void:
	# children are ready before their parent, and the parent loads the model
	if not get_parent().is_node_ready():
		await get_parent().ready
	for piece: Node in get_parent().find_children("*hand*", "MeshInstance3D", true, false):
		_rest[piece as MeshInstance3D] = _tip_angle((piece as MeshInstance3D).mesh)
	_show()


func _show() -> void:
	for piece: MeshInstance3D in _rest:
		var turns: float = hours / 12.0
		if piece.name.contains("minute"):
			turns = hours
		elif piece.name.contains("second"):
			turns = hours * 60.0
		piece.rotation.z = _rest[piece] - turns * TAU


static func _tip_angle(mesh: Mesh) -> float:
	var tip := Vector3.ZERO
	for v: Vector3 in mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array:
		if Vector2(v.x, v.y).length() > Vector2(tip.x, tip.y).length():
			tip = v
	return atan2(tip.x, tip.y)
