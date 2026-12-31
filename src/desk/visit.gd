class_name Visit
extends Node3D
## One guest at the desk: from the walkway outside to the glass, through the
## papers and questions, and out again. The rules live in Night.

signal gone
## Their list of questions is on screen.
signal listed

enum Stage { COMING, TALKING, LEAVING }

const START := Vector3(-3.9, 0.0, -4.05)
const WAY_IN: Array[Vector3] = [Vector3(1.05, 0.0, -4.05), Vector3(1.375, 0.0, -3.45), Vector3(1.33, 0.0, -2.45), Vector3(0.75, 0.0, -1.35), Person.AT_GLASS]
const WAY_OUT: Array[Vector3] = [Vector3(0.75, 0.0, -1.35), Vector3(1.33, 0.0, -2.45), Vector3(1.375, 0.0, -3.45), Vector3(1.8, 0.0, -4.05), Vector3(5.2, 0.0, -4.05)]
## Papers lie on the tray, readable from the desk side.
const FLAT := Basis(Vector3.RIGHT, -PI / 2.0)
const ID_PLACE := Vector3(-0.115, 1.0745, 0.085)
const FORM_PLACE := Vector3(0.045, 1.0740, 0.075)
const LOBBY_SIDE := Vector3(0.0, 0.0, -0.20)

var guest: GuestProfile
var night: Night
var hud: Hud
var reach: Reach
var player: Player
var person: Person
var stage: Stage = Stage.COMING
var papers: Array[Paper] = []
var touch: Touchable
var _asked_for_id: bool = false
var _steps: Array[Array] = []
var _wait: float = 0.0
var _gaze_left: float = 2.0
var _eye_contact: bool = true
var _glance := Marker3D.new()
var _nervous: bool = false
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = hash(guest.full_name)
	person = Person.new()
	person.who = guest.look
	person.motion = guest.idle
	person.wetness = guest.wetness
	person.blink_length = guest.blink_length
	person.gloves = guest.soft_tells.has(&"gloves")
	person.position = START
	person.rotation.y = PI / 2.0
	add_child(person)
	add_child(_glance)
	_glance.position = _somewhere_else()
	touch = Touchable.box(person, "Talk", Vector3(0.62, 0.95, 0.42), Vector3(0.0, 1.42, 0.0))
	touch.reach = 2.6
	touch.enabled = false
	touch.used.connect(_toggle_list)
	night.waiting = false
	person.arrived.connect(_at_glass, CONNECT_ONE_SHOT)
	person.walk(PackedVector3Array(WAY_IN), -0.06)


func _process(delta: float) -> void:
	_wait -= delta
	while _wait <= 0.0 and not _steps.is_empty():
		var step: Array = _steps.pop_front()
		_wait = step[0]
		(step[1] as Callable).call()
	if stage == Stage.TALKING:
		_look_around(delta)
		if hud.is_offering() and (player.global_position.z > 2.4 or absf(player.global_position.x - person.global_position.x) > 1.9):
			hud.offer([])
		if not _nervous and night.at_glass == guest and night.patience_left() < 0.35:
			_nervous = true
			person.motion = StringName(person.voice() + "idle_nervous_01")
			person.play(person.motion, 1.0)


func who() -> String:
	return guest.full_name if not papers.is_empty() else guest.stranger


## The clerk's options, in the order of the list on screen.
func options() -> Array[StringName]:
	var list: Array[StringName] = []
	if not _asked_for_id:
		list.append(&"id")
	for topic: StringName in GuestProfile.TOPICS:
		if not night.asked.has(topic):
			list.append(topic)
	list.append(&"refuse")
	return list


func pick(what: StringName) -> void:
	if stage != Stage.TALKING or night.at_glass != guest:
		return
	hud.offer([])
	match what:
		&"id": ask_for_papers()
		&"refuse": refuse()
		_:
			_you(GuestProfile.TOPICS[what])
			var answer: String = night.ask(what)
			if guest.soft_tells.has(&"long_pauses"):
				_then(1.8, func() -> void: _look_away())
			_speak(answer)


func ask_for_papers() -> void:
	if _asked_for_id or stage != Stage.TALKING:
		return
	_asked_for_id = true
	_you("ID, please. And fill this in for me.")
	_then(1.5, func() -> void: person.play(StringName(person.voice() + "documents_take"), 0.4))
	_then(1.0, func() -> void: _hand_over(Paper.Kind.ID_CARD, ID_PLACE))
	_then(4.2, func() -> void: person.play(StringName(person.voice() + "documents_note"), 0.5))
	_then(0.6, func() -> void:
		_hand_over(Paper.Kind.REGISTRATION, FORM_PLACE)
		person.play(person.motion, 0.6))


## The key in the clerk's hand goes to the guest.
func give_key(key: Node3D, room: int) -> bool:
	if stage != Stage.TALKING or night.at_glass != guest or not night.give_key(room):
		return false
	hud.offer([])
	_steps.clear()
	_wait = 0.0
	_slide_away(key)
	_you("Room %d. Checkout's at eleven." % room)
	_speak(guest.on_key)
	_then(0.0, _leave)
	return true


func refuse() -> void:
	_you("Sorry. I don't have a room for you tonight.")
	night.refuse()
	_steps = _steps.slice(-1)
	_wait = 0.0
	_speak(guest.on_refuse)
	_then(0.0, _leave)


## Patience ran out.
func walk_out() -> void:
	if stage == Stage.LEAVING:
		return
	hud.offer([])
	_steps.clear()
	_speak(guest.on_leave)
	_then(0.0, _leave)


func _at_glass() -> void:
	stage = Stage.TALKING
	night.waiting = true
	person.gaze = player.camera
	touch.enabled = true
	for line: String in guest.greeting:
		_speak(line)


func _leave() -> void:
	if stage == Stage.LEAVING:
		return
	stage = Stage.LEAVING
	touch.enabled = false
	if not reach.reading.is_empty():
		reach.put_down()
	for paper: Paper in papers:
		_slide_away(paper)
	papers.clear()
	person.gaze = null
	person.arrived.connect(func() -> void: gone.emit(), CONNECT_ONE_SHOT)
	person.walk(PackedVector3Array(WAY_OUT), PI / 2.0)


func _hand_over(kind: Paper.Kind, place: Vector3) -> void:
	var paper := Paper.of(kind, guest)
	add_child(paper)
	papers.append(paper)
	var turn := Basis(Vector3.UP, _rng.randf_range(-0.12, 0.12))
	paper.transform = Transform3D(turn * FLAT, place + LOBBY_SIDE)
	paper.create_tween().tween_property(paper, "position", place, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


## Through the tray, into their hand.
func _slide_away(thing: Node3D) -> void:
	if thing.get_parent() != self:
		thing.reparent(self, true)
	var way: Tween = thing.create_tween()
	way.tween_property(thing, "global_transform", Transform3D(FLAT, ID_PLACE + Vector3(0.06, 0.004, 0.0)), 0.35).set_trans(Tween.TRANS_CUBIC)
	way.tween_property(thing, "global_position", ID_PLACE + LOBBY_SIDE + Vector3(0.06, 0.004, 0.0), 0.45).set_trans(Tween.TRANS_QUAD)
	way.tween_callback(thing.queue_free)


func _toggle_list() -> void:
	if hud.is_offering():
		hud.offer([])
		return
	var words := PackedStringArray()
	for what: StringName in options():
		match what:
			&"id": words.append("ID, please. And fill this in for me.")
			&"refuse": words.append("Sorry. No room tonight.")
			_: words.append(GuestProfile.TOPICS[what])
	hud.offer(words)
	listed.emit()


func _then(seconds: float, what: Callable) -> void:
	_steps.append([seconds, what])


func _you(line: String) -> void:
	_then(Hud.reading_time(line) * 0.7, func() -> void:
		hud.hush()
		hud.say("You", line))


func _speak(line: String) -> void:
	var seconds: float = Hud.reading_time(line)
	_then(seconds, func() -> void:
		hud.hush()
		hud.say(who(), line)
		_eye_contact = true
		_gaze_left = seconds
		person.gaze = player.camera
		person.talk(minf(line.length() * 0.058, seconds - 0.3))
		if line.length() > 28:
			person.play(guest.talk, 0.5))
	_then(0.0, func() -> void:
		if not person.walking:
			person.play(person.motion, 0.7))


## People hold eye contact for two to four seconds, then look elsewhere.
func _look_around(delta: float) -> void:
	_gaze_left -= delta
	if _gaze_left > 0.0:
		return
	if _eye_contact:
		_look_away()
	else:
		_eye_contact = true
		_gaze_left = _rng.randf_range(2.0, 4.0)
		person.gaze = player.camera


func _look_away() -> void:
	_eye_contact = false
	_gaze_left = _rng.randf_range(0.8, 2.2) * (2.2 if guest.soft_tells.has(&"watches_lot") else 1.0)
	_glance.position = _somewhere_else()
	person.gaze = _glance


func _somewhere_else() -> Vector3:
	if guest.soft_tells.has(&"watches_lot"):
		return Vector3(-3.0, 1.45, -0.5)
	if guest.soft_tells.has(&"asks_empty_rooms") and _rng.randf() < 0.6:
		return Vector3(2.0, 1.5, 0.9)
	return [Vector3(-0.1, 1.05, 0.2), Vector3(-1.4, 1.2, 0.3), Vector3(0.9, 1.1, 0.5), Vector3(0.3, 1.1, 0.3)][_rng.randi_range(0, 3)]
