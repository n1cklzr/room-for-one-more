extends SceneTree
## Converts Rocketbox people and movements from FBX to text glTF.
## godot --headless --path . -s tools/people/convert.gd -- person SOURCE.fbx res://assets/rocketbox/dale/dale.gltf
## godot --headless --path . -s tools/people/convert.gd -- motion SOURCE.fbx res://assets/rocketbox/motion/name.gltf

const SURFACES: Array[String] = ["body", "head", "hair"]


func _init() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	for i: int in range(0, args.size(), 3):
		var kind: String = args[i]
		var root: Node3D = _load(args[i + 1])
		if kind == "person":
			_split_person(root)
		else:
			_clean_motion(root, args[i + 2].get_file().get_basename())
		_save(root, args[i + 2])
		root.free()
	quit()


func _load(path: String) -> Node3D:
	var document := FBXDocument.new()
	var state := FBXState.new()
	state.handle_binary_image_mode = GLTFState.HANDLE_BINARY_IMAGE_MODE_DISCARD_TEXTURES
	var error: Error = document.append_from_file(path, state)
	assert(error == OK, path)
	return document.generate_scene(state) as Node3D


## The body needs no face shapes, so it becomes its own mesh.
func _split_person(root: Node3D) -> void:
	for player: Node in root.find_children("*", "AnimationPlayer", true, false):
		player.free()
	var old: MeshInstance3D = root.find_children("*", "MeshInstance3D", true, false)[0]
	var source := old.mesh as ArrayMesh
	var wanted: PackedInt32Array = []
	for i: int in source.get_blend_shape_count():
		var shape: String = _shape_name(source, i)
		if shape.begins_with("AA_VI_") or shape.begins_with("AK_"):
			wanted.append(i)
	var body := ArrayMesh.new()
	var head := ArrayMesh.new()
	for i: int in wanted:
		head.add_blend_shape(_shape_name(source, i).get_slice("_", 3) if _shape_name(source, i).begins_with("AA_VI_") \
				else _shape_name(source, i).get_slice("_", 2))
	head.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
	for s: int in source.get_surface_count():
		var arrays: Array = source.surface_get_arrays(s)
		var part: String = _part_of(source.surface_get_material(s).resource_name)
		var material := StandardMaterial3D.new()
		material.resource_name = part
		if part == "body":
			body.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			body.surface_set_material(0, material)
		else:
			var all_shapes: Array[Array] = source.surface_get_blend_shape_arrays(s)
			var shapes: Array[Array] = []
			for i: int in wanted:
				shapes.append(all_shapes[i])
			head.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, shapes)
			head.surface_set_material(head.get_surface_count() - 1, material)
	for part: Array in [["Body", body], ["Head", head]]:
		var instance := MeshInstance3D.new()
		instance.name = part[0]
		instance.mesh = part[1]
		instance.skin = old.skin
		old.get_parent().add_child(instance)
		instance.owner = root
		instance.transform = old.transform
		instance.skeleton = old.skeleton
	print(old.name, ": ", source.get_blend_shape_count(), " shapes -> ", wanted.size())
	old.free()


func _shape_name(mesh: ArrayMesh, index: int) -> String:
	return String(mesh.get_blend_shape_name(index)).get_slice(".", 1)


func _part_of(material: String) -> String:
	for part: String in ["body", "head"]:
		if material.contains(part):
			return part
	return "hair"


## Keeps only turning bones, plus the travel of the hips. Everyone keeps their
## own proportions, and the face belongs to the face shapes.
func _clean_motion(root: Node3D, motion_name: String) -> void:
	for mesh: Node in root.find_children("*", "MeshInstance3D", true, false):
		mesh.free()
	var player: AnimationPlayer = root.find_children("*", "AnimationPlayer", true, false)[0]
	var library: AnimationLibrary = player.get_animation_library("")
	var animation: Animation = library.get_animation(library.get_animation_list()[0]).duplicate()
	var counts: Dictionary[String, int] = {}
	for t: int in range(animation.get_track_count() - 1, -1, -1):
		var bone: String = animation.track_get_path(t).get_concatenated_subnames()
		var turns: bool = animation.track_get_type(t) == Animation.TYPE_ROTATION_3D
		var hips: bool = animation.track_get_type(t) == Animation.TYPE_POSITION_3D and bone in ["Bip01", "Bip01 Pelvis"]
		var key: String = "%d kept" % animation.track_get_type(t)
		if not (turns or hips) or bone.ends_with("Nub") or not bone.begins_with("Bip01") or bone.contains("Footsteps"):
			animation.remove_track(t)
			key = "%d dropped" % animation.track_get_type(maxi(t - 1, 0))
		counts[key] = counts.get(key, 0) + 1
	for old: StringName in library.get_animation_list():
		library.remove_animation(old)
	library.add_animation(motion_name, animation)
	print(motion_name, ": ", snappedf(animation.length, 0.01), " s, tracks ", counts)


func _save(root: Node3D, path: String) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	assert(document.append_from_scene(root, state) == OK)
	assert(document.write_to_filesystem(state, path) == OK)
