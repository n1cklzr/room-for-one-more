class_name Office
extends Node3D
## Front office: bakes bounce light when the level loads and links the lights
## that shine on the rain.

@export var voxel_gi: VoxelGI
## Everything below this node takes part in the light bake.
@export var bake_root: Node3D
@export var environment: WorldEnvironment
@export var rain: Array[GPUParticles3D] = []
## Up to three lamps that light the falling rain.
@export var rain_lamps: Array[Light3D] = []

signal light_ready


func player() -> Player:
	return get_node("Player") as Player


func _ready() -> void:
	Tuning.reloaded.connect(_tune)
	_tune()
	Quality.apply(get_tree())
	# models are placed in their own _ready, so wait one frame before baking
	await get_tree().process_frame
	# the browser version has its light baked into textures instead
	if voxel_gi != null:
		LightBaker.bake(voxel_gi, bake_root)
	light_ready.emit()
	if OS.has_feature("web"):
		# the first frames build all shaders, so the page keeps its cover until then
		for i: int in 4:
			await RenderingServer.frame_post_draw
		JavaScriptBridge.eval("window.officeReady && window.officeReady()")


func _tune() -> void:
	if Quality.in_browser():
		environment.environment.tonemap_exposure = Tuning.num("browser/exposure")
	environment.environment.volumetric_fog_density = Tuning.num("light/fog_density")
	if voxel_gi != null and voxel_gi.data != null:
		voxel_gi.data.energy = Tuning.num("light/gi_energy")
	var reach: Array[float] = [16.0, 14.0, 4.0]
	var gain: Array[float] = [5.0, 7.0, 1.6]
	var positions: Array[Vector3] = []
	var colours: Array[Vector3] = []
	for i: int in 3:
		var lamp: Light3D = rain_lamps[i] if i < rain_lamps.size() else null
		positions.append(lamp.global_position if lamp != null else Vector3.ZERO)
		var c: Color = (lamp.light_color * gain[i]) if lamp != null else Color.BLACK
		colours.append(Vector3(c.r, c.g, c.b))
	for system: GPUParticles3D in rain:
		var mat := system.material_override as ShaderMaterial
		mat.set_shader_parameter("lamp_pos", positions)
		mat.set_shader_parameter("lamp_colour", colours)
		mat.set_shader_parameter("lamp_reach", reach)
		system.amount_ratio = Tuning.num("rain/amount")
