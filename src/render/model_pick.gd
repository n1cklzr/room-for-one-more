@tool
class_name ModelPick
extends Node3D
## Places one piece out of a library model that contains many, and lets the
## scene adjust it without touching the original file.

@export var source: PackedScene
## Keep only nodes whose name starts with one of these. End with $ for an exact
## name. Empty keeps everything.
@export var keep: PackedStringArray = []
enum Centre { OFF, BASE, MIDDLE }

## Moves the kept pieces so their base or their middle sits on this node.
@export var recentre: Centre = Centre.OFF
@export var tint: Color = Color.WHITE
@export var roughness_scale: float = 1.0
## Replace materials by name.
@export var materials: Dictionary[String, Material] = {}
@export_flags_3d_render var layers: int = 1
@export var gi: GeometryInstance3D.GIMode = GeometryInstance3D.GI_MODE_STATIC
@export var cast_shadow: bool = true

var pieces: Array[MeshInstance3D] = []


func _ready() -> void:
	if source == null:
		return
	var model: Node = source.instantiate()
	add_child(model)
	_collect(model)
	if recentre != Centre.OFF and not pieces.is_empty():
		var box := AABB()
		for i: int in pieces.size():
			var b: AABB = (global_transform.affine_inverse() * pieces[i].global_transform) * pieces[i].get_aabb()
			box = b if i == 0 else box.merge(b)
		(model as Node3D).position -= Vector3(box.get_center().x, box.position.y if recentre == Centre.BASE else box.get_center().y, box.get_center().z)


func _collect(node: Node) -> void:
	for child: Node in node.get_children():
		_collect(child)
	var mesh_node := node as MeshInstance3D
	if mesh_node == null:
		return
	if not keep.is_empty():
		var wanted: bool = false
		for prefix: String in keep:
			wanted = wanted or (mesh_node.name == prefix.trim_suffix("$") if prefix.ends_with("$") else mesh_node.name.begins_with(prefix))
		if not wanted:
			mesh_node.visible = false
			mesh_node.queue_free()
			return
	pieces.append(mesh_node)
	mesh_node.layers = layers
	mesh_node.gi_mode = gi
	mesh_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i: int in mesh_node.mesh.get_surface_count():
		var mat: Material = mesh_node.mesh.surface_get_material(i)
		if mat == null:
			continue
		if materials.has(mat.resource_name):
			mesh_node.set_surface_override_material(i, materials[mat.resource_name])
		elif tint != Color.WHITE or roughness_scale != 1.0:
			var own := mat.duplicate() as BaseMaterial3D
			if own != null:
				own.albedo_color = own.albedo_color * tint
				own.roughness = clampf(own.roughness * roughness_scale, 0.0, 1.0)
				mesh_node.set_surface_override_material(i, own)
