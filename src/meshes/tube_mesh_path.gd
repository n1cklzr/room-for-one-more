@tool
class_name TubePathMesh
extends PrimitiveMesh
## Bent round tubing along one or more paths: neon, hooks, rails, cables.

@export var paths: Array[PackedVector3Array] = [PackedVector3Array([Vector3.ZERO, Vector3.UP])]:
	set(v):
		paths = v
		request_update()
@export_range(0.0005, 0.2, 0.0005, "suffix:m") var radius: float = 0.006:
	set(v):
		radius = v
		request_update()
@export_range(3, 32) var sides: int = 10:
	set(v):
		sides = v
		request_update()
## Corners are rounded with this radius, the way glass and metal really bend.
@export_range(0.0, 0.5, 0.001, "suffix:m") var bend: float = 0.02:
	set(v):
		bend = v
		request_update()


func _create_mesh_array() -> Array:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	for path: PackedVector3Array in paths:
		_add_tube(_rounded(path), verts, normals, uvs, indices)
	var out: Array = []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = verts
	out[Mesh.ARRAY_NORMAL] = normals
	out[Mesh.ARRAY_TEX_UV] = uvs
	out[Mesh.ARRAY_INDEX] = indices
	return out


func _rounded(path: PackedVector3Array) -> PackedVector3Array:
	if bend <= 0.0 or path.size() < 3:
		return path
	var out := PackedVector3Array([path[0]])
	for i: int in range(1, path.size() - 1):
		var a: Vector3 = path[i - 1] - path[i]
		var b: Vector3 = path[i + 1] - path[i]
		var r: float = minf(bend, minf(a.length(), b.length()) * 0.48)
		var p0: Vector3 = path[i] + a.normalized() * r
		var p1: Vector3 = path[i] + b.normalized() * r
		for k: int in 7:
			var t: float = float(k) / 6.0
			out.append(p0.lerp(path[i], t).lerp(path[i].lerp(p1, t), t))
	out.append(path[path.size() - 1])
	return out


func _add_tube(p: PackedVector3Array, verts: PackedVector3Array, normals: PackedVector3Array, uvs: PackedVector2Array, indices: PackedInt32Array) -> void:
	var dir: Vector3 = (p[1] - p[0]).normalized()
	var side: Vector3 = dir.cross(Vector3.UP if absf(dir.y) < 0.9 else Vector3.RIGHT).normalized()
	var first: int = verts.size()
	var run: float = 0.0
	for i: int in p.size():
		var d: Vector3
		if i == 0:
			d = (p[1] - p[0]).normalized()
		elif i == p.size() - 1:
			d = (p[i] - p[i - 1]).normalized()
			run += p[i].distance_to(p[i - 1])
		else:
			d = ((p[i] - p[i - 1]).normalized() + (p[i + 1] - p[i]).normalized()).normalized()
			run += p[i].distance_to(p[i - 1])
		side = (side - d * side.dot(d)).normalized()
		var up: Vector3 = side.cross(d)
		for s: int in sides + 1:
			var a: float = TAU * float(s) / float(sides)
			var n: Vector3 = side * cos(a) + up * sin(a)
			verts.append(p[i] + n * radius)
			normals.append(n)
			uvs.append(Vector2(float(s) / float(sides) * TAU * radius, run))
	var ring: int = sides + 1
	for i: int in p.size() - 1:
		for s: int in sides:
			var a: int = first + i * ring + s
			indices.append_array(PackedInt32Array([a, a + 1, a + ring, a + 1, a + ring + 1, a + ring]))
	for end: int in 2:
		var ring_start: int = first + (0 if end == 0 else (p.size() - 1) * ring)
		var n: Vector3 = (p[0] - p[1]).normalized() if end == 0 else (p[p.size() - 1] - p[p.size() - 2]).normalized()
		var c: int = verts.size()
		for s: int in ring:
			verts.append(verts[ring_start + s])
			normals.append(n)
			uvs.append(Vector2.ZERO)
		for s: int in range(1, sides - 1):
			indices.append_array(PackedInt32Array([c, c + s + 1, c + s] if end == 0 else [c, c + s, c + s + 1]))
