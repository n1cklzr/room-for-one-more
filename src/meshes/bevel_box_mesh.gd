@tool
class_name BevelBoxMesh
extends PrimitiveMesh
## A box with rounded edges. Real edges are never perfectly sharp, and the
## bevel is what catches the light. UVs are in metres, so materials keep their
## real-world scale on every box.

@export var size: Vector3 = Vector3.ONE:
	set(v):
		size = v
		request_update()
@export_range(0.0, 0.2, 0.0005, "suffix:m") var bevel: float = 0.003:
	set(v):
		bevel = v
		request_update()
## Largest quad allowed. Area light shadows are wrong on big undivided faces.
@export_range(0.05, 10.0, 0.05, "suffix:m") var max_quad: float = 0.6:
	set(v):
		max_quad = v
		request_update()
## Turns the texture by 90 degrees, for example to run wood grain vertically.
@export var rotate_uv: bool = false:
	set(v):
		rotate_uv = v
		request_update()
@export var uv_offset: Vector2 = Vector2.ZERO:
	set(v):
		uv_offset = v
		request_update()

const FACES: Array[Array] = [
	[Vector3.RIGHT, Vector3.FORWARD], [Vector3.LEFT, Vector3.BACK],
	[Vector3.UP, Vector3.RIGHT], [Vector3.DOWN, Vector3.RIGHT],
	[Vector3.BACK, Vector3.RIGHT], [Vector3.FORWARD, Vector3.LEFT],
]


func _create_mesh_array() -> Array:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var tangents := PackedFloat32Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var half: Vector3 = size * 0.5
	var b: float = minf(bevel, minf(half.x, minf(half.y, half.z)) * 0.98)
	for face: Array in FACES:
		var n: Vector3 = face[0]
		var t: Vector3 = face[1]
		var up: Vector3 = n.cross(t)
		var us: PackedFloat32Array = _lines(absf(half.dot(t.abs())), b)
		var vs: PackedFloat32Array = _lines(absf(half.dot(up.abs())), b)
		var depth: float = half.dot(n.abs())
		var first: int = verts.size()
		for v: float in vs:
			for u: float in us:
				var p: Vector3 = n * depth + t * u + up * v
				var pn: Vector3 = n
				if b > 0.0:
					var inner: Vector3 = p.clamp(-half + Vector3.ONE * b, half - Vector3.ONE * b)
					pn = (p - inner).normalized()
					p = inner + pn * b
				verts.append(p)
				normals.append(pn)
				var pt: Vector3 = (t - pn * t.dot(pn)).normalized()
				var uv := Vector2(t.dot(p), -up.dot(p))
				if rotate_uv:
					uv = Vector2(-uv.y, uv.x)
					var pu: Vector3 = up - pn * up.dot(pn)
					pt = pu.normalized()
				tangents.append_array(PackedFloat32Array([pt.x, pt.y, pt.z, 1.0]))
				uvs.append(uv + uv_offset)
		for j: int in vs.size() - 1:
			for i: int in us.size() - 1:
				var a: int = first + j * us.size() + i
				var c: int = a + us.size()
				indices.append_array(PackedInt32Array([a, c, a + 1, a + 1, c, c + 1]))
	var out: Array = []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = verts
	out[Mesh.ARRAY_NORMAL] = normals
	out[Mesh.ARRAY_TANGENT] = tangents
	out[Mesh.ARRAY_TEX_UV] = uvs
	out[Mesh.ARRAY_INDEX] = indices
	return out


func _lines(half: float, b: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	if b > 0.0:
		out.append(-half)
	var flat: float = half - b
	var cells: int = maxi(1, ceili(flat * 2.0 / max_quad))
	for i: int in cells + 1:
		out.append(lerpf(-flat, flat, float(i) / float(cells)))
	if b > 0.0:
		out.append(half)
	return out
