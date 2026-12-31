class_name Player
extends CharacterBody3D
## First-person body: real eye height, slow walk, and a camera that is held by
## a person instead of a tripod.

@export var camera: Camera3D
@export var controllable: bool = true

## Set by the touch controls, same directions as the keys.
var stick: Vector2 = Vector2.ZERO
## Set by the shift: what the hands do and what is on the screen.
var reach: Reach
var hud: Hud
var timecard: Timecard

var _yaw: float = 0.0
var _pitch: float = 0.0
var _time: float = 0.0
var _walked: float = 0.0
var _noise := FastNoiseLite.new()


func _ready() -> void:
	_noise.frequency = 1.0
	_yaw = rotation.y
	Tuning.reloaded.connect(_apply)
	_apply()
	# a browser only hands over the mouse after a click
	if controllable and DisplayServer.get_name() != "headless" and not OS.has_feature("web"):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _apply() -> void:
	camera.fov = Tuning.num("camera/fov")
	var eye := camera.attributes as CameraAttributesPractical
	eye.auto_exposure_min_sensitivity = Tuning.num("exposure/sensitivity_min")
	eye.auto_exposure_max_sensitivity = Tuning.num("exposure/sensitivity_max")
	eye.auto_exposure_scale = Tuning.num("exposure/scale")
	eye.auto_exposure_speed = Tuning.num("exposure/speed")


func _unhandled_input(event: InputEvent) -> void:
	if not controllable:
		return
	var motion := event as InputEventMouseMotion
	if motion != null and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		turn(motion.relative * Tuning.num("camera/mouse_sensitivity"))
	elif event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseButton and event.device != InputEvent.DEVICE_ID_EMULATION:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		elif event.is_pressed() and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT and reach != null:
			reach.use()
	elif event is InputEventKey and event.is_pressed() and (event as InputEventKey).physical_keycode == KEY_F5:
		Tuning.reload()
	elif event is InputEventKey and event.is_pressed() and not event.is_echo() and (event as InputEventKey).physical_keycode == KEY_E and reach != null:
		reach.use()


## A finger tapped the picture, or the mouse clicked it.
func tap(at: Vector2) -> void:
	if timecard != null and timecard.tap():
		return
	if hud != null and hud.tap(at):
		return
	if reach == null:
		return
	var used: bool = reach.use(reach.touch_along(camera.project_ray_normal(at)) if reach.reading.is_empty() else null)
	if not used and hud != null:
		# a tap beside the list closes it
		hud.offer([])


func _physics_process(delta: float) -> void:
	var wish := Vector2.ZERO
	if controllable:
		wish.x = float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A))
		wish.y = float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W))
		wish += stick
	var dir: Vector3 = Basis(Vector3.UP, _yaw) * Vector3(wish.x, 0.0, wish.y).limit_length(1.0)
	var flat: Vector3 = Vector3(velocity.x, 0.0, velocity.z).move_toward(dir * Tuning.num("player/walk_speed"), Tuning.num("player/acceleration") * delta)
	velocity = Vector3(flat.x, velocity.y - 9.8 * delta if not is_on_floor() else 0.0, flat.z)
	move_and_slide()
	_walked += Vector2(velocity.x, velocity.z).length() * delta


func _process(delta: float) -> void:
	_time += delta
	camera.transform = hand_held(_time, _walked, Vector2(velocity.x, velocity.z).length())
	rotation.y = _yaw


## Turns by an amount in radians. While reading, tilts the papers instead.
func turn(by: Vector2) -> void:
	if reach != null and not reach.reading.is_empty():
		reach.tilt = (reach.tilt - by * 1.6).clamp(Vector2(-0.7, -0.5), Vector2(0.7, 0.5))
		return
	_yaw -= by.x
	_pitch = clampf(_pitch - by.y, -1.45, 1.45)


func look(yaw: float, pitch: float) -> void:
	_yaw = yaw
	_pitch = pitch


## Camera pose from time, distance walked and speed. Kept pure so tests and the
## video tool get exactly the same movement as the game.
func hand_held(time: float, walked: float, speed: float) -> Transform3D:
	var amount: float = Tuning.num("camera/sway_amount")
	var rate: float = Tuning.num("camera/sway_speed")
	var deg: float = Tuning.num("camera/sway_degrees") * amount
	var metres: float = Tuning.num("camera/sway_metres") * amount
	var breath: float = sin(time * TAU * Tuning.num("camera/breath_per_minute") / 60.0) * Tuning.num("camera/breath_metres") * amount
	var stride: float = clampf(speed / maxf(Tuning.num("player/walk_speed"), 0.01), 0.0, 1.0) * Tuning.num("player/step_bob") * amount
	var phase: float = walked / Tuning.num("player/step_length") * PI
	var pos := Vector3(
		_noise.get_noise_2d(time * rate, 11.0) * metres * 2.0 + sin(phase) * stride * 0.6,
		Tuning.num("camera/eye_height") + breath + _noise.get_noise_2d(time * rate, 23.0) * metres - absf(sin(phase)) * stride,
		0.0)
	var turn := Vector3(
		_pitch + deg_to_rad(_noise.get_noise_2d(time * rate, 37.0) * deg * 2.0),
		deg_to_rad(_noise.get_noise_2d(time * rate * 0.8, 53.0) * deg * 2.0),
		deg_to_rad(_noise.get_noise_2d(time * rate * 0.6, 71.0) * deg * 1.4))
	return Transform3D(Basis.from_euler(turn), pos)
