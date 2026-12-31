extends Node
## Graphics presets. HIGH is the target for an RX 6600 at 1080p and 60 fps.

enum Preset { LOW, MEDIUM, HIGH, ULTRA }

signal changed(preset: Preset)

## render scale, half-res GI, GI quality, SSR, SSR half size, shadowed area lights, fog size, mirror scale
const TABLE: Dictionary[Preset, Dictionary] = {
	Preset.LOW: {"scale": 0.67, "gi_half": true, "gi_high": false, "ssr": false, "ssr_half": true, "area_shadows": 1, "fog": 48, "mirror": 0.5, "ssil": false, "shadow": 1},
	Preset.MEDIUM: {"scale": 0.77, "gi_half": true, "gi_high": false, "ssr": true, "ssr_half": true, "area_shadows": 2, "fog": 64, "mirror": 0.5, "ssil": false, "shadow": 2},
	Preset.HIGH: {"scale": 1.0, "gi_half": false, "gi_high": false, "ssr": true, "ssr_half": true, "area_shadows": 4, "fog": 96, "mirror": 1.0, "ssil": true, "shadow": 3},
	Preset.ULTRA: {"scale": 1.0, "gi_half": false, "gi_high": true, "ssr": true, "ssr_half": false, "area_shadows": 6, "fog": 128, "mirror": 1.0, "ssil": true, "shadow": 5},
}

var preset: Preset = Preset.HIGH


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--quality="):
			var wanted: String = arg.get_slice("=", 1).to_upper()
			if Preset.has(wanted):
				preset = Preset[wanted] as Preset


func setting(id: String) -> Variant:
	return TABLE[preset][id]


func mirror_scale() -> float:
	return float(str(setting("mirror")))


func set_preset(value: Preset) -> void:
	preset = value
	apply(get_tree())


## Applies the preset to everything in the tree that takes part.
func apply(tree: SceneTree) -> void:
	var view: Viewport = tree.root
	var scale: float = TABLE[preset]["scale"]
	view.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR2 if scale < 1.0 else Viewport.SCALING_3D_MODE_BILINEAR
	view.scaling_3d_scale = scale
	view.use_taa = scale >= 1.0
	RenderingServer.gi_set_use_half_resolution(TABLE[preset]["gi_half"] as bool)
	RenderingServer.voxel_gi_set_quality(RenderingServer.VOXEL_GI_QUALITY_HIGH if TABLE[preset]["gi_high"] else RenderingServer.VOXEL_GI_QUALITY_LOW)
	RenderingServer.environment_set_ssr_half_size(TABLE[preset]["ssr_half"] as bool)
	var fog: int = TABLE[preset]["fog"]
	RenderingServer.environment_set_volumetric_fog_volume_size(fog, fog)
	RenderingServer.positional_soft_shadow_filter_set_quality(TABLE[preset]["shadow"] as RenderingServer.ShadowQuality)
	for n: Node in tree.get_nodes_in_group("world_environment"):
		var env: Environment = (n as WorldEnvironment).environment
		env.ssr_enabled = TABLE[preset]["ssr"]
		env.ssil_enabled = TABLE[preset]["ssil"]
	# lights carry a priority: the most important ones keep their shadows
	var lights: Array[Node] = tree.get_nodes_in_group("area_light")
	lights.sort_custom(func(a: Node, b: Node) -> bool: return int(str(a.get_meta("priority", 99))) < int(str(b.get_meta("priority", 99))))
	for i: int in lights.size():
		(lights[i] as Light3D).shadow_enabled = i < int(str(TABLE[preset]["area_shadows"]))
	changed.emit(preset)
