class_name WindowMirror
extends Node3D
## Real reflections in the street windows. A second camera sits where the
## player's reflection would be and renders the room without the front wall.
## Later, monsters get their own delayed copy that only this camera can see.

## The plane of the glass faces along this node's +Z, into the room.
@export var glass: Array[MeshInstance3D] = []
@export_flags_3d_render var hidden_layers: int = 0
const DIM: float = 0.125

var _view: SubViewport
var _camera: Camera3D


func _ready() -> void:
	_view = SubViewport.new()
	_view.use_hdr_2d = true
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_view.positional_shadow_atlas_size = 2048
	add_child(_view)
	_camera = Camera3D.new()
	_camera.cull_mask = 0xFFFFF & ~hidden_layers
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color.BLACK
	env.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	_camera.environment = env
	# the glass shader multiplies this back up, which keeps bright lamps unclipped
	var attributes := CameraAttributesPractical.new()
	attributes.exposure_multiplier = DIM
	_camera.attributes = attributes
	_view.add_child(_camera)
	_camera.current = true
	for pane: MeshInstance3D in glass:
		var mat := pane.get_active_material(0) as ShaderMaterial
		mat.set_shader_parameter("mirror_tex", _view.get_texture())
		mat.set_shader_parameter("mirror_gain", 1.0 / DIM)


func _process(_delta: float) -> void:
	var main: Camera3D = get_viewport().get_camera_3d()
	if main == null:
		return
	# the real pixel size, not the stretched canvas size
	var size := Vector2i(Vector2(get_window().size) * Quality.mirror_scale())
	if _view.size != size:
		_view.size = size
	var plane := Plane(global_basis.z.normalized(), global_position)
	var here: Transform3D = main.global_transform
	var needed: bool = plane.is_point_over(here.origin) and _any_glass_in(main.get_frustum())
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS if needed else SubViewport.UPDATE_DISABLED
	if not needed:
		return
	var n: Vector3 = plane.normal
	var pos: Vector3 = here.origin - n * 2.0 * plane.distance_to(here.origin)
	var fwd: Vector3 = here.basis.z.bounce(n)
	var up: Vector3 = here.basis.y.bounce(n)
	# rebuilt as a normal right-handed camera; the shader flips the image instead
	_camera.global_transform = Transform3D(Basis(up.cross(fwd), up, fwd), pos)
	_camera.fov = main.fov
	_camera.near = main.near
	_camera.far = 40.0


## The second render is the most expensive thing in the office, so it stops when
## no window is on screen.
func _any_glass_in(frustum: Array[Plane]) -> bool:
	for pane: MeshInstance3D in glass:
		var box: AABB = pane.global_transform * pane.get_aabb()
		var seen: bool = true
		for side: Plane in frustum:
			var inside: bool = false
			for i: int in 8:
				inside = inside or not side.is_point_over(box.get_endpoint(i))
			seen = seen and inside
		if seen:
			return true
	return false
