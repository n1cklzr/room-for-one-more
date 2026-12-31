class_name Errands
extends Node
## Everything a night asks of the clerk besides check-ins: phone calls,
## towels, the breaker, noises, and things that weren't there before.

## Where hook 7 is on the key board.
const HOOK_7 := Vector3(0.075, 0.009, 0.042)
const HEAR_DISTANCE: float = 1.8

var shift: Shift
var hall: Hall
var phone: DeskPhone
var steps: Follower
## Open tasks by name: "tv_too_loud", "towels", "breaker", "knocking".
var open: Dictionary[StringName, int] = {}
## Everything that was finished, in order.
var done: Array[StringName] = []
var knocking_room: int = 0
var _call: NightEvent
## A missed caller tries again after a while.
const AGAIN_AFTER: float = 20.0
const TRIES: int = 3
var _tries: int = 0
var _again: float = -1.0
var _waiting: Array[NightEvent] = []
var _towels: Array[Touchable] = []
var _panel: Touchable
var _knock_wait: float = 0.0
var _lines: Array[Array] = []
var _line_wait: float = 0.0
var _helper: Person


func _ready() -> void:
	phone.answered.connect(_on_answered)
	phone.missed.connect(_on_missed)
	phone.touch.used.connect(_use_phone)
	_panel = Touchable.box(hall.get_node("Utilities") as Node3D, "Reset the breaker", Vector3(0.16, 0.56, 0.42), Vector3(3.70, 1.45, 2.72))
	_panel.enabled = false
	_panel.used.connect(_reset_breaker)
	for i: int in [1, 3]:
		var stack := hall.get_node("Closet/TowelsPlaceholder%d" % i) as MeshInstance3D
		var touch: Touchable = Touchable.box(stack, "Take towels", Vector3(0.36, 0.32, 0.34))
		touch.used.connect(_take_towels.bind(stack, touch))
		_towels.append(touch)
	for number: int in hall.doors:
		hall.doors[number].tried.connect(_try_door.bind(number))
	steps = Follower.new()
	steps.player = shift.player
	steps.sounds = shift.sounds
	add_child(steps)


func begin(event: NightEvent) -> void:
	match event.kind:
		NightEvent.Kind.PHONE, NightEvent.Kind.TOWELS:
			_waiting.append(event)
		NightEvent.Kind.BREAKER:
			open[&"breaker"] = 0
			hall.set_power(false)
			_panel.enabled = true
			steps.active = true
			shift.sounds.play_at(&"breaker", _panel.global_position)
		NightEvent.Kind.NOISE:
			var free: Array[int] = shift.night.board.free_rooms()
			# with every room full it comes from the linen closet
			knocking_room = free[free.size() - 1] if not free.is_empty() else 0
			open[&"knocking"] = knocking_room
			_knock_wait = 0.0
		NightEvent.Kind.SWAP:
			_hang_key_7()


func _process(delta: float) -> void:
	_line_wait -= delta
	if _line_wait <= 0.0 and not _lines.is_empty():
		var next: Array = _lines.pop_front()
		_line_wait = next[0]
		(next[1] as Callable).call()
	_place_calls(delta)
	if phone.is_sounding():
		shift.sounds.play_once_at(&"phone", phone.global_position)
	for number: int in hall.doors:
		_label_door(number)
	if open.has(&"knocking"):
		_knock(delta)


# ------------------------------------------------------------------ telephone

func _use_phone() -> void:
	if phone.ringing > 0:
		phone.pick_up()
	elif not phone.busy:
		shift.offer_rooms()


## One caller at a time. Whoever isn't answered rings again, three times in all.
func _place_calls(delta: float) -> void:
	_again -= delta
	if phone.ringing > 0 or phone.busy or _again > 0.0:
		return
	if _call == null and not _waiting.is_empty():
		_call = _waiting.pop_front()
		_tries = 0
	if _call != null:
		_tries += 1
		phone.ring(_call.room, 30.0)


func _on_missed(_room: int) -> void:
	shift.sounds.stop(&"phone")
	_again = AGAIN_AFTER
	if _tries >= TRIES:
		_call = null


func _on_answered(room: int) -> void:
	shift.sounds.stop(&"phone")
	shift.sounds.play_at(&"handset", phone.global_position)
	if _call == null:
		return
	var event: NightEvent = _call
	_call = null
	phone.busy = true
	_you("Front desk.")
	for line: String in event.lines:
		_say("Room %d" % room, line)
	_then(0.0, func() -> void:
		phone.busy = false
		open[event.id] = event.room)


## The clerk picked a room to call.
func call_room(room: int) -> void:
	if phone.busy:
		return
	phone.busy = true
	shift.sounds.play_at(&"handset", phone.global_position)
	var guest: GuestProfile = shift.guest_in(room)
	_then(3.2, func() -> void: shift.sounds.play_at(&"dial_tone", phone.global_position))
	if guest == null or not shift.is_in_room(room):
		_say("", "It rings for a while. Nobody picks up.")
	elif room == 5 and open.has(&"tv_too_loud"):
		_say("Room 5", guest.greeting[0])
		_you("Front desk. Could you turn the TV down a little?")
		_say("Room 5", guest.answers[&"why"])
		_then(0.0, func() -> void:
			hall.doors[5].loudness = 0.35
			_finish(&"tv_too_loud"))
	else:
		_say("Room %d" % room, guest.on_call)
	_then(0.0, func() -> void: phone.busy = false)


# ------------------------------------------------------------------ hall

func _label_door(number: int) -> void:
	var door: GuestDoor = hall.doors[number]
	if shift.night == null:
		return
	# nobody knocks while someone stands in the door
	door.touch.enabled = _helper == null or _helper.get_parent() != hall.rooms[number]
	if shift.night.board.guest_in(number) == &"":
		door.touch.prompt = "Close the door" if door.swing.held_open else "Look inside room %d" % number
	elif open.has(&"towels") and open[&"towels"] == number and shift.reach.carrying != null and shift.reach.carrying.name.begins_with("Towels"):
		door.touch.prompt = "Knock. You have the towels"
	else:
		door.touch.prompt = "Knock"


func _try_door(number: int) -> void:
	var door: GuestDoor = hall.doors[number]
	if shift.night.board.guest_in(number) == &"":
		door.swing.held_open = not door.swing.held_open
		shift.sounds.play_at(&"door_open" if door.swing.held_open else &"door_shut", door.global_position + Vector3.UP)
		return
	shift.sounds.play_at(&"knock", door.global_position + Vector3.UP * 1.3)
	var carrying: Node3D = shift.reach.carrying
	if open.get(&"towels", 0) == number and carrying != null and carrying.name.begins_with("Towels"):
		_deliver(number, carrying)
	elif _lines.is_empty():
		var guest: GuestProfile = shift.guest_in(number)
		_then(1.4, func() -> void: pass)
		_say("Room %d" % number if shift.is_in_room(number) else "", guest.on_knock if shift.is_in_room(number) else "Nobody answers.")


func _take_towels(stack: MeshInstance3D, touch: Touchable) -> void:
	if shift.reach.carrying != null:
		shift.hang_back()
	touch.enabled = false
	shift.reach.carry(stack)


## The door opens a hand's width and somebody takes the towels.
func _deliver(number: int, towels: Node3D) -> void:
	open.erase(&"towels")
	var door: GuestDoor = hall.doors[number]
	var guest: GuestProfile = shift.guest_in(number)
	_then(2.0, func() -> void: pass)
	_then(1.6, func() -> void:
		_helper = Person.new()
		_helper.who = guest.look
		_helper.motion = &"f_idle_neutral_01"
		hall.rooms[number].add_child(_helper)
		# behind the gap: the hinge is on the other side
		_helper.position = Vector3(1.12, 0.0, -0.62)
		_helper.rotation.y = 0.15
		_helper.gaze = shift.player.camera
		door.swing.open_seconds = 5.0
		door.swing.limit = 0.42
		door.swing.held_open = true
		shift.sounds.play_at(&"door_open", door.global_position + Vector3.UP))
	_say(guest.full_name.get_slice(" ", 0), guest.on_key, func() -> void: _helper.talk(1.2))
	_then(0.8, func() -> void:
		shift.reach.drop(hall)
		var way: Tween = towels.create_tween()
		way.tween_property(towels, "global_position", _helper.global_position + Vector3.UP * 1.1, 0.7).set_trans(Tween.TRANS_CUBIC)
		way.tween_callback(towels.hide)
		shift.night.ledger.earn(int(Tuning.num("money/towels")), "Towels, room %d" % number))
	_then(2.2, func() -> void: door.swing.held_open = false)
	_then(0.0, func() -> void:
		shift.sounds.play_at(&"door_shut", door.global_position + Vector3.UP)
		_helper.queue_free()
		_helper = null
		door.swing.limit = 1.0
		door.swing.open_seconds = 1.5
		_finish(&"towels"))


func _reset_breaker() -> void:
	_panel.enabled = false
	hall.open_panel()
	hall.set_power(true)
	steps.active = false
	shift.sounds.play_at(&"breaker", _panel.global_position)
	_finish(&"breaker")


## Three knocks from inside, a pause, three knocks. Silence once you stand at the door.
func _knock(delta: float) -> void:
	var place: Vector3 = _knock_place()
	if shift.player.camera.global_position.distance_to(place) < HEAR_DISTANCE:
		_finish(&"knocking")
		return
	_knock_wait -= delta
	if _knock_wait <= 0.0:
		_knock_wait = 4.5
		shift.sounds.play_at(&"knock_inside", place)
		if not shift.hud.is_talking():
			shift.hud.say("", "(Knocking. Somewhere down the hall.)")


func _knock_place() -> Vector3:
	return hall.doors[knocking_room].global_position + Vector3.UP * 1.2 if knocking_room > 0 else Vector3(3.0, 1.2, 0.95)


## A key for a room this motel doesn't have.
func _hang_key_7() -> void:
	var board := shift.office.get_node("Interior/KeyBoard") as Node3D
	var key := (board.get_node("Key3") as Node3D).duplicate(0) as Node3D if board.has_node("Key3") else shift.spare_key()
	for touch: Node in key.find_children("*", "Touchable", true, false):
		key.remove_child(touch)
		touch.free()
	key.name = &"Key7"
	# not part of the baked light, so it has to take what is in the air
	for piece: Node in key.find_children("*", "MeshInstance3D", true, false):
		(piece as MeshInstance3D).gi_mode = GeometryInstance3D.GI_MODE_DYNAMIC
	board.add_child(key)
	key.visible = true
	key.transform = Transform3D(Basis(Vector3.BACK, 0.05), HOOK_7)
	var tag := key.get_node("Tag") as MeshInstance3D
	var paint := tag.get_active_material(0).duplicate() as StandardMaterial3D
	# the tags share one picture, four across: 7 is the third in the second row
	paint.uv1_offset = Vector3(2.5 / 4.0, 1.5 / 3.0, 0.0)
	tag.set_surface_override_material(0, paint)
	var touch: Touchable = Touchable.box(key, "Key 7", Vector3(0.11, 0.13, 0.05), Vector3(0.0, -0.045, 0.01))
	touch.used.connect(func() -> void:
		if not done.has(&"key_7"):
			_finish(&"key_7")
		shift.hud.hush()
		shift.hud.say("You", "There is no room 7."))


# ------------------------------------------------------------------ lines

func _finish(what: StringName) -> void:
	open.erase(what)
	done.append(what)


func _then(seconds: float, what: Callable) -> void:
	_lines.append([seconds, what])


func _you(line: String) -> void:
	_say("You", line)


func _say(who: String, line: String, also: Callable = Callable()) -> void:
	_then(Hud.reading_time(line), func() -> void:
		shift.hud.hush()
		shift.hud.say(who, line)
		if also.is_valid():
			also.call())
