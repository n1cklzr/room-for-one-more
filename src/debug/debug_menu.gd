class_name DebugMenu
extends CanvasLayer
## F1: skip time, send any guest, start any event, fly around, change quality.
## Only in debug builds, or on the web page with ?debug at the end of the address.

const FLY_SPEED: float = 2.4

var shift: Shift
var _panel := PanelContainer.new()
var _list := VBoxContainer.new()
var _state := Label.new()
var _wings: Camera3D


static func allowed() -> bool:
	if OS.has_feature("web"):
		return str(JavaScriptBridge.eval("location.search")).contains("debug")
	return OS.is_debug_build()


func _ready() -> void:
	layer = 30
	_panel.position = Vector2(12, 12)
	_panel.visible = false
	add_child(_panel)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(330, 0)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.add_child(_list)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_panel.add_child(scroll)
	_panel.draw.connect(func() -> void: scroll.custom_minimum_size.y = get_viewport().get_visible_rect().size.y - 40.0)
	_list.add_child(_state)
	_button("Skip one hour", func() -> void: skip(60))
	_button("Skip ten minutes", func() -> void: skip(10))
	_button("Speed: 1 / 4 / 20 times", func() -> void: shift.speed = {1.0: 4.0, 4.0: 20.0}.get(shift.speed, 1.0))
	_button("Free camera on / off", fly)
	_button("Next quality preset", next_quality)
	_title("Start an event")
	for event: NightEvent in shift.plan.events:
		if event.kind != NightEvent.Kind.ARRIVAL:
			_button("%s  %s" % [event.time, event.id], start.bind(event))
	_title("Send a guest")
	for file: String in ResourceLoader.list_directory("res://data/guests"):
		var guest := load("res://data/guests/" + file) as GuestProfile
		_button(guest.full_name, func() -> void: send(guest))
	if DisplayServer.is_touchscreen_available():
		var opener := Button.new()
		opener.text = "debug"
		opener.position = Vector2(350, 8)
		opener.pressed.connect(toggle)
		add_child(opener)


func _process(delta: float) -> void:
	if _panel.visible and shift.night != null:
		_state.text = "%s   $%d   %d fps   %s" % [shift.night.clock.text(), shift.night.ledger.cash, Engine.get_frames_per_second(), Quality.Preset.find_key(Quality.preset)]
	if _wings != null:
		var way := Vector3(
			float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)),
			float(Input.is_physical_key_pressed(KEY_E)) - float(Input.is_physical_key_pressed(KEY_Q)),
			float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))
		_wings.global_position += _wings.global_basis * way * FLY_SPEED * delta * (4.0 if Input.is_key_pressed(KEY_SHIFT) else 1.0)


func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and key.physical_keycode == KEY_F1:
		toggle()
		get_viewport().set_input_as_handled()
	var motion := event as InputEventMouseMotion
	if motion != null and _wings != null and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_wings.rotation.y -= motion.relative.x * Tuning.num("camera/mouse_sensitivity")
		_wings.rotation.x = clampf(_wings.rotation.x - motion.relative.y * Tuning.num("camera/mouse_sensitivity"), -1.5, 1.5)


func toggle() -> void:
	_panel.visible = not _panel.visible
	if not DisplayServer.is_touchscreen_available():
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if _panel.visible else Input.MOUSE_MODE_CAPTURED


func skip(minutes: int) -> void:
	if shift.running:
		shift.night.clock.jump_to(mini(int(shift.night.clock.minutes) + minutes, NightClock.LENGTH))


func send(guest: GuestProfile) -> void:
	if shift.running:
		shift.night.send(guest)


func start(event: NightEvent) -> void:
	if shift.running:
		shift.errands.begin(event)


func next_quality() -> void:
	Quality.set_preset((Quality.preset + 1) % Quality.Preset.size() as Quality.Preset)


func fly() -> void:
	if _wings != null:
		_wings.queue_free()
		_wings = null
		shift.player.camera.make_current()
		shift.player.controllable = true
		return
	_wings = Camera3D.new()
	_wings.fov = shift.player.camera.fov
	_wings.attributes = shift.player.camera.attributes
	add_child(_wings)
	_wings.global_transform = shift.player.camera.global_transform
	_wings.make_current()
	shift.player.controllable = false


func _button(text: String, what: Callable) -> void:
	var button := Button.new()
	button.text = text
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(what)
	_list.add_child(button)


func _title(text: String) -> void:
	var label := Label.new()
	label.text = text
	_list.add_child(label)
