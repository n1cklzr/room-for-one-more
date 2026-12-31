extends Node
## Step 1 of the browser build, see tools/web/build.sh. Runs in a copy of the
## project, never in the project itself.
##
## Browsers can't do live bounce light, so the light of office and hall is baked
## into textures. That needs plain meshes with a second set of texture
## coordinates. This turns every still object into one and saves the results as
## res://scenes/web/office_web.scn and hall_web.scn, ready for baking.

const FOLDER: String = "res://scenes/web/"
## The PC version's eye adapts to the room. Here the rooms are baked brighter.
const ROOM_GAIN: float = 2.0

## A rough bake takes two minutes instead of forty. For testing the build only.
var _draft: bool = OS.get_cmdline_user_args().has("--draft")
## The six guest rooms share their furniture, so they share the meshes too.
var _done: Dictionary[String, ArrayMesh] = {}


func _ready() -> void:
	var failed: int = await _hall()
	if failed == OK:
		failed = await _office()
	get_tree().quit(failed)


func _office() -> int:
	var office := (load("res://scenes/office/office.tscn") as PackedScene).instantiate() as Office
	(office.get_node("Player") as Player).controllable = false
	add_child(office)
	await office.light_ready
	await get_tree().process_frame
	for node: Node in office.get_node("Interior/Window").find_children("Slat*", "MeshInstance3D", true, false):
		node.free()  # the slats are too thin for baked light, the solid blind behind them does
	_make_plain(office.get_node("Interior"), 1.0)
	_make_static(office)
	for node: Node in office.get_node("Interior").find_children("*", "Light3D", true, false):
		(node as Light3D).light_energy *= ROOM_GAIN * (0.25 if node.name == "WindowGlow" else 1.0)
	_keep(office)
	var outside: Node = office.get_node("Exterior")
	outside.scene_file_path = ""
	for node: Node in outside.find_children("*", "", true, false):
		if node.owner == outside:
			node.owner = office
	_no_live_bounce(office)
	office.voxel_gi = null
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
	# where people stand and walk: lobby, desk, and the walk past the window
	for x: float in [-1.7, -0.6, 0.6, 1.7]:
		for z: float in [-2.7, -1.6, -0.5, 0.9, 2.2]:
			for y: float in [0.3, 1.1, 1.8]:
				_probe(office, Vector3(x, y, z))
	for x: float in [-4.0, -1.0, 2.0]:
		for z: float in [-3.6, -5.0]:
			for y: float in [0.3, 1.8]:
				_probe(office, Vector3(x, y, z))
	for lamp: Vector3 in [Vector3(-0.15, 2.45, -1.5), Vector3(0.25, 1.95, 0.55)]:
		_people_lamp(office, lamp, 0.42 if lamp.z < 0.0 else 0.12)
	return _save(office, "office_web")


func _hall() -> int:
	var hall := (load("res://scenes/motel/hall.tscn") as PackedScene).instantiate() as Hall
	add_child(hall)
	# the lid of the breaker panel closes by itself
	await get_tree().create_timer(1.0).timeout
	hall.set_process(false)
	for number: int in hall.rooms:
		hall.rooms[number].visible = true
	await get_tree().process_frame
	for part: String in ["Shell", "Closet", "Utilities", "Details", "Lights"]:
		_make_plain(hall.get_node(part), 1.8)
	_make_plain(hall.get_node("Rooms"), 2.6)
	# All rooms are built the same, so only the first one is painted with light.
	# The baker plugin gives the others a share in it.
	for number: int in hall.rooms:
		hall.rooms[number].visible = number == 1
	_make_static(hall)
	for node: Node in hall.find_children("*", "Light3D", true, false):
		var lamp := node as Light3D
		# the exit sign has a battery, and the strips below the doors change
		if lamp is OmniLight3D:
			lamp.light_bake_mode = Light3D.BAKE_DISABLED
			if lamp.name == "ExitLight":
				# all there is during the power cut: no bounce light helps it here
				lamp.light_energy = 0.9
				(lamp as OmniLight3D).omni_range = 13.0
				(lamp as OmniLight3D).omni_attenuation = 1.0
		else:
			lamp.light_energy *= ROOM_GAIN
	_keep(hall)
	for node: Node in hall.get_node("Rooms").get_children():
		node.scene_file_path = ""
		for child: Node in node.find_children("*", "", true, false):
			if child.owner == node:
				child.owner = hall
	_no_live_bounce(hall)
	hall.voxel_gi = null
	# one reflection zone each for passage and hall
	hall.get_node("ProbeHallB").free()
	var probe := hall.get_node("ProbeHallA") as ReflectionProbe
	probe.position = Vector3(8.86, 1.22, 4.66)
	probe.size = Vector3(13.3, 2.5, 1.6)
	probe.origin_offset = Vector3(-1.0, 0.2, 0.0)
	for zone: String in ["ProbePassage", "ProbeHallA"]:
		(hall.get_node(zone) as ReflectionProbe).blend_distance = 0.05
	for x: int in 9:
		for y: float in [0.3, 1.1, 1.8]:
			_probe(hall, Vector3(2.7 + x * 1.55, y, 4.3))
			_probe(hall, Vector3(2.7 + x * 1.55, y, 5.0))
	for y: float in [0.3, 1.1, 1.8]:
		for z: float in [1.3, 2.4, 3.4]:
			_probe(hall, Vector3(2.6, y, z))
			_probe(hall, Vector3(3.4, y, z))
	# somebody may stand behind each door
	for number: int in hall.rooms:
		var lamp: OmniLight3D = _people_lamp(hall, hall.rooms[number].global_transform * Vector3(1.0, 2.25, 0.75), 0.4)
		hall.people_lamps.append(lamp)
	var bake: LightmapGI = _save_light(hall, "hall_web")
	hall.baked = bake
	return _save(hall, "hall_web")


## Unwraps every still mesh below a node, so light can be painted on it.
func _make_plain(root: Node, coarser: float) -> void:
	var baked: int = 0
	var triangles: int = 0
	var texels: float = 0.0
	for node: Node in root.find_children("*", "MeshInstance3D", true, false):
		var piece := node as MeshInstance3D
		if not piece.is_visible_in_tree() or piece.is_queued_for_deletion() or _see_through(piece):
			piece.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			continue
		var texel: float = _texel(piece) * (2.5 if _draft else 1.4) * coarser
		var id: String = "%d %s %.4f" % [piece.mesh.get_rid().get_id(), piece.global_basis.get_scale().snappedf(0.001), texel]
		var plain: ArrayMesh = _done.get(id)
		if plain == null:
			plain = _plain(piece)
			if plain.lightmap_unwrap(piece.global_transform, texel) != OK:
				push_error("could not unwrap %s" % piece.get_path())
				continue
			_done[id] = plain
		texels += float(plain.lightmap_size_hint.x * plain.lightmap_size_hint.y)
		triangles += plain.get_faces().size() / 3
		piece.mesh = plain
		piece.gi_mode = GeometryInstance3D.GI_MODE_STATIC
		baked += 1
	print("%s: %d meshes to bake, %d triangles, %.2f million texels" % [root.name, baked, triangles, texels / 1e6])


func _make_static(root: Node) -> void:
	for node: Node in root.find_children("*", "Light3D", true, false):
		# the sign's own light only belongs on the wet ground and stays live
		if (node as Light3D).light_bake_mode != Light3D.BAKE_DISABLED:
			(node as Light3D).light_bake_mode = Light3D.BAKE_STATIC
	for node: Node in root.find_children("*", "", true, false):
		var tuned := node as TunedLight
		if tuned != null:
			tuned.dying = false  # baked light can't flicker


func _no_live_bounce(root: Node) -> void:
	for node: Node in root.find_children("*", "VoxelGI", true, false):
		node.free()


## Remembers the light at one spot, for people and things that move.
func _probe(root: Node, at: Vector3) -> void:
	var probe := LightmapProbe.new()
	probe.name = "LightAt"
	root.add_child(probe, true)
	probe.global_position = at
	probe.owner = root


## Lamps that are in the textures don't shine on people, so these do.
func _people_lamp(root: Node, at: Vector3, energy: float) -> OmniLight3D:
	var lamp := OmniLight3D.new()
	lamp.name = "PeopleLamp"
	lamp.light_color = Color(0.93, 1.0, 0.88)
	lamp.light_energy = energy
	lamp.omni_range = 3.0  # must not reach through the wall into the rain
	lamp.light_cull_mask = Person.LAYER
	lamp.light_bake_mode = Light3D.BAKE_DISABLED
	root.add_child(lamp, true)
	lamp.global_position = at
	lamp.owner = root
	return lamp


func _save_light(root: Node, id: String) -> LightmapGI:
	var bake := LightmapGI.new()
	bake.name = "BakedLight"
	bake.quality = LightmapGI.BAKE_QUALITY_LOW if _draft else LightmapGI.BAKE_QUALITY_MEDIUM
	bake.bounces = 2 if _draft else 4
	bake.environment_mode = LightmapGI.ENVIRONMENT_MODE_DISABLED
	bake.generate_probes_subdiv = LightmapGI.GENERATE_PROBES_DISABLED
	bake.max_texture_size = 2048
	bake.use_denoiser = true
	var path: String = FOLDER + id + ".lmbake"
	var data := LightmapGIData.new()
	ResourceSaver.save(data, path)
	data.take_over_path(path)
	bake.light_data = data
	root.add_child(bake)
	bake.owner = root
	return bake


func _save(root: Node, id: String) -> int:
	if not root.has_node("BakedLight"):
		_save_light(root, id)
	var packed := PackedScene.new()
	var failed: int = packed.pack(root)
	if failed == OK:
		failed = ResourceSaver.save(packed, FOLDER + id + ".scn")
	print("%s saved: %s" % [id, error_string(failed)])
	root.free()
	return failed


## Everything in this node's own scene and in the library models is stored.
## Things scripts create for themselves at start are not.
func _keep(root: Node) -> void:
	for node: Node in root.find_children("*", "", true, false):
		var pick := node as ModelPick
		if pick != null:
			for child: Node in pick.find_children("*", "", true, false):
				if not child.is_queued_for_deletion():
					child.owner = root
			for child: Node in pick.get_children():
				child.scene_file_path = ""
				child.owner = root
			pick.set_script(null)


func _see_through(piece: MeshInstance3D) -> bool:
	var mat: Material = piece.get_active_material(0)
	if mat is BaseMaterial3D:
		return mat.resource_name.to_lower().contains("glass")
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
	sign_light.light_cull_mask = 2  # no shadows here, so it would shine through the front wall
	(sign_light.get_node("Tuned") as TunedLight).share = 0.35
	# One reflection zone for the whole office. The PC version has two and fills
	# the gap at the glass screen with live reflections.
	office.get_node("ProbeDesk").free()
	var probe := office.get_node("ProbeLobby") as ReflectionProbe
	probe.position = Vector3(0.0, 1.3, -0.2)
	probe.size = Vector3(4.6, 2.9, 6.4)
	probe.origin_offset = Vector3(0.1, 0.25, -0.6)
	probe.blend_distance = 0.05
	probe.intensity = 1.8  # makes up for the highlights that baked lamps no longer give
	var camera: Camera3D = (office.get_node("Player") as Player).camera
	var eye := camera.attributes.duplicate() as CameraAttributesPractical
	eye.auto_exposure_enabled = false
	camera.attributes = eye
