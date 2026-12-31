class_name LightBaker
extends RefCounted
## Bakes bounce light for one zone when it loads.


## The baker only understands standard materials, so custom shaders are swapped
## for a plain stand-in of the same average colour while it runs.
static func bake(light: VoxelGI, root: Node3D) -> void:
	var swapped: Dictionary[MeshInstance3D, Material] = {}
	var stand_ins: Dictionary[Material, StandardMaterial3D] = {}
	for node: Node in root.find_children("*", "MeshInstance3D", true, false):
		var piece := node as MeshInstance3D
		if piece.mesh == null or piece.mesh.get_surface_count() == 0:
			continue
		var mat := piece.get_active_material(0) as ShaderMaterial
		if mat == null or piece.gi_mode != GeometryInstance3D.GI_MODE_STATIC:
			continue
		if not stand_ins.has(mat):
			var plain := StandardMaterial3D.new()
			plain.albedo_color = _average(mat)
			stand_ins[mat] = plain
		swapped[piece] = piece.material_override
		piece.material_override = stand_ins[mat]
	light.bake(root)
	for piece: MeshInstance3D in swapped:
		piece.material_override = swapped[piece]
	light.data.interior = true
	light.data.use_two_bounces = true
	light.data.propagation = 0.75
	light.data.normal_bias = 0.8
	light.data.energy = Tuning.num("light/gi_energy")


static func _average(mat: ShaderMaterial) -> Color:
	var tint_value: Variant = mat.get_shader_parameter("tint")
	var tint: Color = tint_value if tint_value is Color else Color.WHITE
	var tex := mat.get_shader_parameter("albedo_tex") as Texture2D
	if tex == null:
		return tint
	var image: Image = tex.get_image()
	if image.is_compressed():
		image.decompress()
	image.resize(1, 1, Image.INTERPOLATE_TRILINEAR)
	return (image.get_pixel(0, 0).srgb_to_linear() * tint.srgb_to_linear()).linear_to_srgb()
