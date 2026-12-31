@tool
class_name LatheMesh
extends PrimitiveMesh
## A turned shape: bells, knobs, ashtrays, rings. The profile is (radius, height).

@export var profile: PackedVector2Array = PackedVector2Array([Vector2(0, 0), Vector2(0.05, 0), Vector2(0.05, 0.05), Vector2(0, 0.05)]):
	set(v):
		profile = v
		request_update()
@export_range(6, 128) var segments: int = 40:
	set(v):
		segments = v
		request_update()
## Neighbouring profile segments sharper than this get a hard edge.
@export_range(0.0, 180.0) var crease_degrees: float = 42.0:
	set(v):
		crease_degrees = v
		request_update()


func _create_mesh_array() -> Array:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var tangents := PackedFloat32Array()
	var seg_n := PackedVector2Array()
	for i: int in profile.size() - 1:
		var d: Vector2 = profile[i + 1] - profile[i]
		seg_n.append(Vector2(d.y, -d.x).normalized())
	var limit: float = cos(deg_to_rad(crease_degrees))
	var run: float = 0.0
	for i: int in profile.size() - 1:
		var n0: Vector2 = seg_n[i]
		var n1: Vector2 = seg_n[i]
		if i > 0 and seg_n[i - 1].dot(seg_n[i]) > limit:
			n0 = (seg_n[i - 1] + seg_n[i]).normalized()
		if i < seg_n.size() - 1 and seg_n[i + 1].dot(seg_n[i]) > limit:
			n1 = (seg_n[i + 1] + seg_n[i]).normalized()
		var first: int = verts.size()
		var length: float = profile[i].distance_to(profile[i + 1])
		for s: int in segments + 1:
			var a: float = TAU * float(s) / float(segments)
			var dir := Vector3(cos(a), 0.0, sin(a))
			for k: int in 2:
				var p: Vector2 = profile[i + k]
				var n: Vector2 = n0 if k == 0 else n1
				verts.append(dir * p.x + Vector3.UP * p.y)
				normals.append((dir * n.x + Vector3.UP * n.y).normalized())
				uvs.append(Vector2(float(s) / float(segments) * TAU * 0.05, run + length * float(k)))
				tangents.append_array(PackedFloat32Array([-sin(a), 0.0, cos(a), 1.0]))
		run += length
		for s: int in segments:
			var a: int = first + s * 2
			indices.append_array(PackedInt32Array([a, a + 2, a + 1, a + 1, a + 2, a + 3]))
	var out: Array = []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = verts
	out[Mesh.ARRAY_NORMAL] = normals
	out[Mesh.ARRAY_TANGENT] = tangents
	out[Mesh.ARRAY_TEX_UV] = uvs
	out[Mesh.ARRAY_INDEX] = indices
	return out
