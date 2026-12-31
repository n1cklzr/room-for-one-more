class_name Cctv
extends Node
## Renders one security camera at a low frame rate onto the monitor.
## Two small targets take turns, so the old frame can ghost into the new one.

@export var screen_material: ShaderMaterial
@export var cameras: Array[Marker3D] = []
@export var labels: PackedStringArray = ["CAM 1  LOBBY"]
@export_flags_3d_render var hidden_layers: int = 0
@export var monitor_light: Light3D

var active: int = 0
## Seconds since midnight shown on the picture. The night clock drives this later.
var _hall_feeds: Array[int] = []
var clock_seconds: float = 3.0 * 3600.0 + 7.0 * 60.0 + 41.0

var _views: Array[SubViewport] = []
var _eyes: Array[Camera3D] = []
var _overlay: SubViewport
var _text: Label
var _name: Label
var _turn: int = 0
var _wait: float = 0.0
var _frame: int = 0


func _ready() -> void:
	var size := Vector2i(int(Tuning.num("cctv/width")), int(Tuning.num("cctv/height")))
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.01, 0.01, 0.012)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = 0.02
	env.tonemap_mode = Environment.TONE_MAPPER_REINHARDT
	env.glow_enabled = true
	env.glow_intensity = 0.5
	var attributes := CameraAttributesPractical.new()
	if Quality.in_browser():
		attributes.exposure_multiplier = Tuning.num("browser/cctv_exposure")
	else:
		attributes.auto_exposure_enabled = true
	attributes.auto_exposure_scale = 0.16
	attributes.auto_exposure_speed = 6.0
	attributes.auto_exposure_min_sensitivity = 50.0
	attributes.auto_exposure_max_sensitivity = 1600.0
	for i: int in 2:
		var view := SubViewport.new()
		view.size = size
		view.render_target_update_mode = SubViewport.UPDATE_DISABLED
		view.positional_shadow_atlas_size = 1024
		if not Quality.in_browser():
			view.msaa_3d = Viewport.MSAA_2X
		add_child(view)
		var eye := Camera3D.new()
		eye.environment = env
		eye.attributes = attributes
		eye.cull_mask = 0xFFFFF & ~hidden_layers
		eye.fov = 62.0
		eye.near = 0.12
		view.add_child(eye)
		eye.current = true
		_views.append(view)
		_eyes.append(eye)
	_overlay = SubViewport.new()
	_overlay.size = size
	_overlay.transparent_bg = true
	_overlay.disable_3d = true
	_overlay.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_overlay)
	var font := (load("res://assets/fonts/DejaVuSansMono-Bold.ttf") as FontFile).duplicate() as FontFile
	font.antialiasing = TextServer.FONT_ANTIALIASING_NONE
	_name = _label(font, Vector2(14, 10))
	_text = _label(font, Vector2(14, float(size.y) - 26.0))
	screen_material.set_shader_parameter("feed_size", Vector2(size))
	screen_material.set_shader_parameter("overlay_tex", _overlay.get_texture())
	Tuning.reloaded.connect(_tune)
	_tune()
	_shoot()


func _label(font: Font, at: Vector2) -> Label:
	var label := Label.new()
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", 13)
	label.add_theme_color_override("font_color", Color(0.93, 0.95, 0.93))
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	label.add_theme_constant_override("outline_size", 3)
	label.position = at
	_overlay.add_child(label)
	return label


func _tune() -> void:
	for id: String in ["noise", "block", "smear"]:
		screen_material.set_shader_parameter(id, Tuning.num("cctv/" + id))


## More cameras than the office has. `hall` marks those behind the office.
func add_camera(at: Marker3D, label: String, hall: bool = false) -> void:
	cameras.append(at)
	labels.append(label)
	if hall:
		_hall_feeds.append(cameras.size() - 1)


func shows_hall() -> bool:
	return _hall_feeds.has(active)


func select(index: int) -> void:
	active = clampi(index, 0, cameras.size() - 1)


func _process(delta: float) -> void:
	clock_seconds += delta
	_wait -= delta
	if _wait <= 0.0:
		_wait += 1.0 / Tuning.num("cctv/frames_per_second")
		_shoot()


func _shoot() -> void:
	if cameras.is_empty():
		return
	_turn = 1 - _turn
	_frame += 1
	_eyes[_turn].global_transform = cameras[active].global_transform
	_views[_turn].render_target_update_mode = SubViewport.UPDATE_ONCE
	var t: int = int(clock_seconds)
	_name.text = labels[active]
	_text.text = "11-%d  %02d:%02d:%02d" % [24 if t / 3600 % 24 < 12 else 23, t / 3600 % 24, t / 60 % 60, t % 60]
	_overlay.render_target_update_mode = SubViewport.UPDATE_ONCE
	screen_material.set_shader_parameter("feed_tex", _views[_turn].get_texture())
	screen_material.set_shader_parameter("previous_tex", _views[1 - _turn].get_texture())
	screen_material.set_shader_parameter("frame", float(_frame % 997))
	if monitor_light != null:
		monitor_light.light_energy = Tuning.num("light/monitor") * (0.97 + 0.06 * fposmod(float(_frame) * 0.618, 1.0))
