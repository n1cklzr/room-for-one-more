extends Node
## Step 1 of the browser build, see tools/web/build.sh. Runs in a copy of the
## project, never in the project itself.
##
## Browsers can't do live bounce light, so the room's light is baked into
## textures. That needs plain meshes with a second set of texture coordinates.
## This turns every still object inside the office into one and saves the result
## as res://scenes/web/office_web.scn, ready for baking.

const OUT: String = "res://scenes/web/office_web.scn"
const ROOM_GAIN: float = 2.0
const DATA: String = "res://scenes/web/office_web.lmbake"


## A rough bake takes two minutes instead of forty. For testing the build only.
var _draft: bool = OS.get_cmdline_user_args().has("--draft")


func _ready() -> void:
	var office := (load("res://scenes/office/office.tscn") as PackedScene).instantiate() as Office
	(office.get_node("Player") as Player).controllable = false
	add_child(office)
	await office.light_ready
	await get_tree().process_frame
	var baked: int = 0
	var triangles: int = 0
	var texels: float = 0.0
	for node: Node in office.get_node("Interior").find_children("*", "MeshInstance3D", true, false):
		var piece := node as MeshInstance3D
		if piece.name.begins_with("Slat") or not piece.is_visible_in_tree() or piece.is_queued_for_deletion() or _see_through(piece):
			piece.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			continue
		var plain := _plain(piece)
		if plain.lightmap_unwrap(piece.global_transform, _texel(piece) * (2.5 if _draft else 1.0)) != OK:
			push_error("could not unwrap %s" % piece.get_path())
			continue
		texels += float(plain.lightmap_size_hint.x * plain.lightmap_size_hint.y)
		triangles += plain.get_faces().size() / 3
		piece.mesh = plain
		piece.gi_mode = GeometryInstance3D.GI_MODE_STATIC
		baked += 1
	print("%d meshes to bake, %d triangles, %.2f million texels" % [baked, triangles, texels / 1e6])
	for node: Node in office.find_children("*", "Light3D", true, false):
		(node as Light3D).light_bake_mode = Light3D.BAKE_STATIC
	for node: Node in office.get_node("Interior").find_children("*", "Light3D", true, false):
		# The PC version's eye adapts to the room. Here the room is baked brighter.
		(node as Light3D).light_energy *= ROOM_GAIN
	for node: Node in office.get_node("Interior").find_children("Slat*", "MeshInstance3D", true, false):
		# too thin to bake, so the baker plugin leaves the lamps on for these alone
		(node as MeshInstance3D).layers |= 1 << 9
	for node: Node in office.find_children("*", "", true, false):
		var tuned := node as TunedLight
		if tuned != null:
			tuned.dying = false  # baked light can't flicker
	_keep(office)
	var live: VoxelGI = office.voxel_gi
	office.voxel_gi = null
	live.free()
	(office.get_node("Player") as Player).controllable = true
	_browser_look(office)

	var touch := TouchControls.new()
	touch.name = "TouchControls"
	touch.player = office.get_node("Player") as Player
	var pacer := FramePacer.new()
	pacer.name = "FramePacer"
	for extra: Node in [touch, pacer]:
		office.add_child(extra)
		extra.owner = office

	var bake := LightmapGI.new()
	bake.name = "BakedLight"
	bake.quality = LightmapGI.BAKE_QUALITY_LOW if _draft else LightmapGI.BAKE_QUALITY_MEDIUM
	bake.bounces = 2 if _draft else 4
	bake.environment_mode = LightmapGI.ENVIRONMENT_MODE_DISABLED
	bake.generate_probes_subdiv = LightmapGI.GENERATE_PROBES_DISABLED
	bake.max_texture_size = 2048
	bake.use_denoiser = true
	var data := LightmapGIData.new()
	ResourceSaver.save(data, DATA)
	data.take_over_path(DATA)
	bake.light_data = data
	office.add_child(bake)
	bake.owner = office

	var packed := PackedScene.new()
	var failed: int = packed.pack(office)
	if failed == OK:
		failed = ResourceSaver.save(packed, OUT)
	print("saved: %s" % error_string(failed))
	get_tree().quit(failed)


## Everything in this node's own scene and in the library models is stored.
## Things scripts create for themselves at start are not.
func _keep(office: Office) -> void:
	for node: Node in office.find_children("*", "", true, false):
		if node is WallClock:
			node.free()
	for node: Node in office.find_children("*", "", true, false):
		var pick := node as ModelPick
		if pick != null:
			for child: Node in pick.find_children("*", "", true, false):
				if not child.is_queued_for_deletion():
					child.owner = office
			for child: Node in pick.get_children():
				child.scene_file_path = ""
				child.owner = office
			pick.set_script(null)
	var outside: Node = office.get_node("Exterior")
	outside.scene_file_path = ""
	for node: Node in outside.find_children("*", "", true, false):
		if node.owner == outside:
			node.owner = office


func _see_through(piece: MeshInstance3D) -> bool:
	var mat: Material = piece.get_active_material(0)
	var plain := mat as BaseMaterial3D
	if plain != null:
		return plain.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED and plain.transparency != BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	var own := mat as ShaderMaterial
	return own != null and (own.shader.resource_path.contains("glass") or own.shader.resource_path.contains("tube"))


## Finer light on small things that are seen from close by.
func _texel(piece: MeshInstance3D) -> float:
	var size: float = (piece.global_transform * piece.get_aabb()).get_longest_axis_size()
	if size > 1.2:
		return 0.018
	return 0.010 if size > 0.35 else 0.006


func _plain(piece: MeshInstance3D) -> ArrayMesh:
	var made := ArrayMesh.new()
	for i: int in piece.mesh.get_surface_count():
		made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, piece.mesh.surface_get_arrays(i))
		made.surface_set_material(i, piece.mesh.surface_get_material(i))
	return made


func _browser_look(office: Office) -> void:
	var env: Environment = office.environment.environment.duplicate() as Environment
	env.ssr_enabled = false
	env.ssil_enabled = false
	env.volumetric_fog_enabled = false
	env.ssao_enabled = false  # the baked light already has it
	office.environment.environment = env
	# browsers ignore the letter mask on the sign's light, so it needs no make-up gain
	var sign_light: Light3D = office.get_node("Exterior/NeonSign/Glow") as Light3D
	sign_light.set("area_texture", null)
	(sign_light.get_node("Tuned") as TunedLight).share = 1.0
	# without the eye adapting, the neon would burn out to white
	for node: Node in office.get_node("Exterior/NeonSign").find_children("*", "MeshInstance3D", true, false):
		var piece := node as MeshInstance3D
		for i: int in piece.get_surface_override_material_count():
			var tube := piece.get_surface_override_material(i) as ShaderMaterial
			if tube != null and tube.shader.resource_path.contains("neon"):
				var dimmer := tube.duplicate() as ShaderMaterial
				dimmer.set_shader_parameter("energy", float(str(tube.get_shader_parameter("energy"))) * 0.4)
				piece.set_surface_override_material(i, dimmer)
	var camera: Camera3D = (office.get_node("Player") as Player).camera
	var eye := camera.attributes.duplicate() as CameraAttributesPractical
	eye.auto_exposure_enabled = false
	camera.attributes = eye
