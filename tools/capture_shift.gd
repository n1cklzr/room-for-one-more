extends Node
## Plays the start of a night and takes pictures of it, as the player sees it.
## xvfb-run godot --path . res://tools/capture_shift.tscn --fixed-fps 12 -- --out=DIR [--at="11:12 PM"] [--shots=door,talk] [--size=1280x720]

const DESK := Vector3(0.12, 0.0, 0.92)

var out: String = "/tmp"
var size := Vector2i(1280, 720)
var frames: int = 9
var wanted: PackedStringArray = ["window", "door", "talk", "tray", "read", "key", "leave"]
var office: Office
var shift: Shift
var player: Player


func _ready() -> void:
	var at: String = "11:12 PM"
	for arg: String in OS.get_cmdline_user_args():
		var value: String = arg.get_slice("=", 1)
		if arg.begins_with("--out="):
			out = value
		elif arg.begins_with("--at="):
			at = value
		elif arg.begins_with("--frames="):
			frames = int(value)
		elif arg.begins_with("--shots="):
			wanted = value.split(",")
		elif arg.begins_with("--size="):
			size = Vector2i(int(value.get_slice("x", 0)), int(value.get_slice("x", 1)))
	get_window().size = Vector2i(320, 180)
	office = (load(Game.OFFICE) as PackedScene).instantiate() as Office
	player = office.get_node("Player") as Player
	player.controllable = false
	add_child(office)
	shift = Shift.new()
	shift.office = office
	shift.plan = load("res://data/nights/night_1.tres") as NightPlan
	add_child(shift)
	await office.light_ready
	player.global_position = DESK
	shift.bake_light()
	if wanted.has("timecard"):
		await _timecard()
	shift.begin()
	if at == "":
		await _errands()
		get_tree().quit()
		return
	shift.night.clock.jump_to(NightClock.minute_of(at))
	var visit: Visit = shift.visit
	_look(Vector3(-0.9, 1.45, -3.0))
	await _until(func() -> bool: return visit.person.global_position.x > -1.0)
	await _shoot("window")
	_look(Vector3(1.0, 1.35, -3.0))
	await _until(func() -> bool: return visit.person.global_position.z > -3.1)
	await _shoot("door")
	_look(Vector3(0.14, 1.52, -0.44))
	await _until(func() -> bool: return visit.stage == Visit.Stage.TALKING)
	await _wait(8)
	shift._toggle_talk()
	await _shoot("talk")
	shift.hud.offer([])
	visit._steps.clear()
	visit.ask_for_papers()
	await _until(func() -> bool: return visit.papers.size() == 2 and visit.papers[1].position.is_equal_approx(Visit.FORM_PLACE))
	_look(Vector3(-0.02, 1.07, 0.08))
	await _shoot("tray")
	shift._use_tray()
	_look(Vector3(0.0, 1.25, -0.2))
	await _wait(16)
	await _shoot("read")
	shift.reach.use()
	(shift._keys[3].find_children("*", "Touchable", true, false)[0] as Touchable).used.emit()
	_look(Vector3(0.14, 1.45, -0.44))
	await _wait(14)
	await _shoot("key")
	shift._use_tray()
	await _until(func() -> bool: return visit.stage == Visit.Stage.LEAVING and visit.person.global_position.z < -1.6)
	_look(Vector3(1.1, 1.3, -3.0))
	await _shoot("leave")
	get_tree().quit()


func _timecard() -> void:
	var card := Timecard.new()
	card.reach = shift.reach
	card.hud = shift.hud
	office.add_child(card)
	_look(Vector3(0.0, 1.25, -0.2))
	card.write("SAM HOLLOWAY")
	await _wait(18)
	await _shoot("timecard")
	card.finish()


## Everything away from the glass, without waiting for the clock.
func _errands() -> void:
	shift.speed = 0.0
	var errands: Errands = shift.errands
	if wanted.has("cctv"):
		shift._cctv.select(shift._cctv.cameras.size() - 1)
		_look((office.get_node("Interior/OnCounter/Monitor") as Node3D).global_position + Vector3.UP * 0.2)
		await _wait(6)
		await _shoot("cctv")
	if wanted.has("key7"):
		errands._hang_key_7()
		_look((office.get_node("Interior/KeyBoard") as Node3D).global_position)
		await _wait(6)
		await _shoot("key7")
	if wanted.has("towels"):
		errands.open[&"towels"] = 2
		errands._towels[0].used.emit()
		player.global_position = Vector3(6.75, 0.0, 4.35)
		_look(Vector3(6.95, 1.3, 5.42))
		await _wait(12)
		errands._try_door(2)
		await _until(func() -> bool: return errands._helper != null and hall_door(2) > 0.41)
		await _wait(6)
		await _shoot("towels")
		await _until(func() -> bool: return hall_door(2) == 0.0)
	if wanted.has("dark"):
		shift.hall.set_power(false)
		player.global_position = Vector3(4.6, 0.0, 4.66)
		_look(Vector3(15.0, 1.5, 4.66))
		await _wait(6)
		await _shoot("dark")


func hall_door(number: int) -> float:
	return shift.hall.doors[number].swing.amount


func _look(at: Vector3) -> void:
	var eyes: Vector3 = player.global_position + Vector3.UP * Tuning.num("camera/eye_height")
	var way: Vector3 = (at - eyes).normalized()
	player.look(atan2(-way.x, -way.z), asin(way.y))


func _wait(count: int) -> void:
	for i: int in count:
		await get_tree().process_frame


func _until(what: Callable) -> void:
	# nothing needs drawing on the way there
	RenderingServer.render_loop_enabled = false
	for i: int in 900:
		if what.call():
			RenderingServer.render_loop_enabled = true
			return
		await get_tree().process_frame
	RenderingServer.render_loop_enabled = true
	push_error("never happened")


## Full size only for the picture itself: the way there doesn't need the pixels.
func _shoot(shot: String) -> void:
	if not wanted.has(shot):
		return
	get_window().size = size
	for i: int in frames:
		await RenderingServer.frame_post_draw
	get_window().get_texture().get_image().save_png("%s/%s.png" % [out, shot])
	print("saved %s, %d MB graphics memory" % [shot, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576])
	get_window().size = Vector2i(320, 180)
