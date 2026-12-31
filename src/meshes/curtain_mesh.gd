@tool
class_name CurtainMesh
extends PrimitiveMesh
## A closed pair of curtains: soft pleats that get deeper towards the hem and
## a small gap in the middle that never quite closes.

@export var size: Vector2 = Vector2(1.8, 1.8):
	set(value):
		size = value
		request_update()
@export var pleats: int = 17:
	set(value):
		pleats = value
		request_update()
@export var depth: float = 0.030:
	set(value):
		depth = value
		request_update()
@export var gap: float = 0.012:
	set(value):
		gap = value
		request_update()

const ROWS: int = 14
const PER_PLEAT: int = 10


func _create_mesh_array() -> Array:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var tangents := PackedFloat32Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var columns: int = pleats * PER_PLEAT
	for half: int in 2:
		var base: int = points.size()
		var from: float = -size.x * 0.5 if half == 0 else gap
		var to: float = -gap if half == 0 else size.x * 0.5
		for r: int in ROWS + 1:
			var down: float = float(r) / ROWS
			for c: int in columns + 1:
				var along: float = float(c) / columns
				var x: float = lerpf(from, to, along)
				points.append(Vector3(x, size.y * (0.5 - down), _fold(along, down, half)))
				var step: float = 0.5 / columns
				var slope_x: float = (_fold(along + step, down, half) - _fold(along - step, down, half)) / (2.0 * step * (to - from))
				var slope_y: float = -(_fold(along, down + 0.01, half) - _fold(along, down - 0.01, half)) / (0.02 * size.y)
				normals.append(Vector3(-slope_x, -slope_y, 1.0).normalized())
				var t: Vector3 = Vector3(1.0, 0.0, slope_x).normalized()
				tangents.append_array([t.x, t.y, t.z, 1.0])
				# cloth is wider than the window it covers
				uvs.append(Vector2(x * 1.6, down * size.y))
		for r: int in ROWS:
			for c: int in columns:
				var a: int = base + r * (columns + 1) + c
				var b: int = a + columns + 1
				indices.append_array([a, a + 1, b, a + 1, b + 1, b])
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TANGENT] = tangents
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	return arrays


func _fold(along: float, down: float, half: int) -> float:
	var phase: float = along * pleats * TAU * 0.5 + sin(along * 9.0 + half * 2.0) * 0.8
	var soft: float = sin(phase) + 0.25 * sin(phase * 2.0 + 0.7 + half)
	return soft * depth * (0.55 + 0.45 * down) * (1.0 + 0.25 * sin(along * 23.0 + half)) + 0.006 * sin(down * 4.0 + along * 12.0)
