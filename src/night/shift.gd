class_name Shift
extends Node
## One night in the office: lets the rules (Night) run and turns what they say
## into people, papers, keys and clocks.

signal over(outcome: Night.Outcome)

const HALL: String = "res://scenes/motel/hall.tscn"
## The typed page on the clipboard, for everyone who can't read it from there.
const NOTE: PackedStringArray = [
	"Rooms 2 and 5 are taken. 2 pays weekly, 5 sleeps with the TV on.",
	"ID first. Cash before key. Rent is $144, envelope by 6. No excuses this week.",
	"Towels are in the closet out back, the breaker is on the wall next to it.",
	"If the phone rings and nobody talks, hang up.",
]

@export var office: Office
@export var plan: NightPlan

var night: Night
var visit: Visit
var hud: Hud
var reach: Reach
var player: Player
var running: bool = false
## The night's own speed. The debug menu and the tests change it.
var speed: float = 1.0
var _keys: Dictionary[int, Node3D] = {}
var _board: Touchable
var _tray: Touchable
var _clock: WallClock
var hall: Hall
var sounds: Sounds
var phone: DeskPhone
var errands: Errands
var zones: Zones
## Guests who have reached their room, and the minute their light goes out.
var _in_room: Dictionary[int, float] = {}
var _guests: Dictionary[int, GuestProfile] = {}
var _hall_door: SwingDoor
var _hall_touch: Touchable
var _closet_touch: Touchable
var _monitor: Touchable
var _rooms_offered: bool = false
var _spare_key: Node3D
var _cctv: Cctv
var _kept: Array[Resource] = []


func _ready() -> void:
	player = office.get_node("Player") as Player
	_clock = office.find_children("*", "WallClock", true, false)[0]
	_cctv = office.get_node("Cctv") as Cctv
	sounds = Sounds.new()
	add_child(sounds)
	hall = (load(HALL) as PackedScene).instantiate() as Hall
	add_child(hall)
	zones = Zones.new()
	zones.office = office
	zones.hall = hall
	add_child(zones)
	_cctv.add_camera(hall.get_node("CameraHall") as Marker3D, "CAM 2  HALL", true)
	hud = Hud.new()
	add_child(hud)
	reach = Reach.new()
	player.camera.add_child(reach)
	player.reach = reach
	player.hud = hud
	reach.aimed.connect(func(_thing: Touchable) -> void: _refresh_prompt())
	hud.chosen.connect(_on_chosen)
	_tray = Touchable.box(office.get_node("Interior/Counter/Tray") as Node3D, "", Vector3(0.44, 0.06, 0.36), Vector3(0.0, 0.03, 0.03))
	_tray.used.connect(_use_tray)
	_board = Touchable.box(office.get_node("Interior/KeyBoard") as Node3D, "", Vector3(0.66, 0.66, 0.03), Vector3(0.0, 0.02, 0.0))
	_board.used.connect(hang_back)
	_set_up_desk()
	_set_up_doors()


## Bakes the light behind the office. Needs one frame after the scene is there.
func bake_light() -> void:
	zones.show_zones(true, true)
	hall.bake_light()


## Behind the black card: loads tonight's guests and shows one of them for a
## moment, so nothing has to be loaded or prepared while the night runs.
func warm_up() -> void:
	var guests: Array[GuestProfile] = []
	for event: NightEvent in plan.events:
		if event.guest != null:
			guests.append(event.guest)
	guests.append_array(plan.taken.values())
	for guest: GuestProfile in guests:
		_kept.append_array(Person.load_all(guest.look, String(guest.idle).left(2)))
		await get_tree().process_frame
	var stand_in := Person.new()
	stand_in.who = guests[0].look
	office.add_child(stand_in)
	stand_in.global_transform = Transform3D(Basis.IDENTITY, Person.AT_GLASS)
	for i: int in 4:
		await get_tree().process_frame
	stand_in.queue_free()


func _set_up_desk() -> void:
	phone = DeskPhone.new()
	(office.get_node("Interior/OnCounter/PhonePlaceholder") as Node3D).add_child(phone)
	_monitor = Touchable.box(office.get_node("Interior/OnCounter/Monitor") as Node3D, "Switch camera", Vector3(0.50, 0.46, 0.46), Vector3(0.0, 0.23, 0.0))
	_monitor.used.connect(func() -> void:
		_cctv.select((_cctv.active + 1) % _cctv.cameras.size())
		sounds.play_at(&"handset", _monitor.global_position, -10.0))
	var clipboard: Touchable = Touchable.box(office.get_node("Interior/OnCounter/Clipboard") as Node3D, "Read the day clerk's note", Vector3(0.24, 0.05, 0.34), Vector3(0.0, 0.02, 0.0))
	clipboard.used.connect(read_note)
	_spare_key = (office.get_node("Interior/KeyBoard/Key3") as Node3D).duplicate(0) as Node3D
	_spare_key.visible = false
	add_child(_spare_key)


func read_note() -> void:
	if not hud.is_talking():
		for line: String in NOTE:
			hud.say("Note", line)


func _set_up_doors() -> void:
	_hall_door = office.get_node("Interior/HallDoor/Swing") as SwingDoor
	_hall_touch = Touchable.box(office.get_node("Interior/HallDoor") as Node3D, "Open the door", Vector3(0.10, 2.0, 0.90), Vector3(2.135, 1.0, 1.905))
	_hall_touch.used.connect(_toggle_door.bind(_hall_door, _hall_touch, "the door"))
	_closet_touch = Touchable.box(hall.get_node("Closet") as Node3D, "Open the closet", Vector3(0.74, 2.0, 0.08), Vector3(3.01, 1.0, 0.98))
	_closet_touch.used.connect(_toggle_door.bind(hall.closet, _closet_touch, "the closet"))
	var street := office.get_node("Interior/StreetDoor/Swing") as SwingDoor
	street.opened.connect(func() -> void: sounds.play_at(&"street_door", Vector3(1.4, 1.2, -3.0)))
	_hall_door.closed.connect(func() -> void: sounds.play_at(&"door_shut", Vector3(2.1, 1.0, 1.9)))
	hall.closet.closed.connect(func() -> void: sounds.play_at(&"door_shut", Vector3(3.0, 1.0, 1.0), -4.0))


func _toggle_door(door: SwingDoor, touch: Touchable, what: String) -> void:
	door.held_open = not door.held_open
	touch.prompt = ("Close " if door.held_open else "Open ") + what
	if door.held_open:
		sounds.play_at(&"door_open", touch.global_position)


func begin(cash: int = 0) -> void:
	night = Night.new(plan, cash, int(Tuning.num("money/room_price")))
	night.clock.seconds_per_minute = Tuning.num("night/length") * 60.0 / NightClock.LENGTH
	night.guest_arrived.connect(_on_guest)
	night.guest_left.connect(_on_guest_left)
	night.event_started.connect(_on_event)
	night.ended.connect(_on_end)
	_set_up_keys()
	for room: int in plan.taken:
		_guests[room] = plan.taken[room]
		_in_room[room] = INF
	errands = Errands.new()
	errands.shift = self
	errands.hall = hall
	errands.phone = phone
	add_child(errands)
	running = true
	_show_time()


func _process(delta: float) -> void:
	if not running:
		return
	night.advance(delta * speed)
	_show_time()
	_show_rooms()
	_refresh_prompt()


func _show_time() -> void:
	var hours: float = fposmod(23.0 + night.clock.minutes / 60.0, 24.0)
	_clock.hours = hours
	_cctv.clock_seconds = hours * 3600.0


## Light below the doors: residents, new guests until they fall asleep, Walt's television.
func _show_rooms() -> void:
	_hall_body().disabled = _hall_door.amount > 0.15
	for room: int in hall.doors:
		var want: GuestDoor.Glow = GuestDoor.Glow.DARK
		if room == 5 and _in_room.has(5):
			want = GuestDoor.Glow.TELEVISION
		elif _in_room.has(room) and night.clock.minutes < _in_room[room] and room != 2:
			want = GuestDoor.Glow.LAMP
		elif room == 2 and night.clock.minutes < 215.0:
			want = GuestDoor.Glow.LAMP
		if hall.doors[room].glow != want:
			hall.doors[room].glow = want
	var set_loop: AudioStreamPlayer3D = sounds.loop(&"television")
	if set_loop != null:
		set_loop.volume_db = -8.0 + linear_to_db(hall.doors[5].loudness)


func _hall_body() -> CollisionShape3D:
	return office.get_node("Collision/HallDoorBody") as CollisionShape3D


func guest_in(room: int) -> GuestProfile:
	return _guests.get(room)


## Checked in and already behind their door.
func is_in_room(room: int) -> bool:
	return _in_room.has(room)


## For things that look like a key but aren't one of the rooms.
func spare_key() -> Node3D:
	return _spare_key.duplicate(0) as Node3D


## The clerk picked up the phone: which room?
func offer_rooms() -> void:
	var words := PackedStringArray()
	for room: int in range(1, night.board.count + 1):
		words.append("Call room %d" % room)
	hud.offer(words)
	_rooms_offered = true


## Rooms that are taken have no key on their hook.
func _set_up_keys() -> void:
	for hook: int in range(1, 13):
		var key := office.get_node_or_null("Interior/KeyBoard/Key%d" % hook) as Node3D
		if key == null:
			continue
		var free: bool = night.board.free_rooms().has(hook)
		key.visible = free
		if not free:
			continue
		_keys[hook] = key
		var touch: Touchable = Touchable.box(key, "Take key %d" % hook, Vector3(0.11, 0.13, 0.05), Vector3(0.0, -0.045, 0.01))
		touch.used.connect(func() -> void:
			hang_back()
			touch.enabled = false
			sounds.play_at(&"key", key.global_position)
			reach.carry(key))


## What touching the guest does.
func _toggle_talk() -> void:
	if visit != null:
		visit.touch.used.emit()


func carried_room() -> int:
	for room: int in _keys:
		if is_instance_valid(_keys[room]) and reach.carrying == _keys[room]:
			return room
	return 0


## Puts back whatever is in the hand.
func hang_back() -> void:
	var room: int = carried_room()
	if room == 0:
		var other: Node3D = reach.drop()
		if other != null:
			for touch: Node in other.find_children("*", "Touchable", true, false):
				(touch as Touchable).enabled = true
		return
	sounds.play_at(&"key", _board.global_position)
	reach.drop()
	(_keys[room].find_children("*", "Touchable", true, false)[0] as Touchable).enabled = true


func _use_tray() -> void:
	if visit == null or visit.stage != Visit.Stage.TALKING:
		return
	# what is on the list may change now, and it would cover the papers
	hud.offer([])
	var room: int = carried_room()
	if room > 0:
		var key: Node3D = _keys[room]
		if visit.give_key(key, room):
			reach.drop(visit)
			_keys.erase(room)
			_guests[room] = visit.guest
			sounds.play_at(&"cash", Vector3(0.6, 1.0, 0.4))
	elif not visit.papers.is_empty():
		sounds.play_at(&"paper", _tray.global_position)
		reach.read(visit.papers)
	else:
		visit.ask_for_papers()


func _refresh_prompt() -> void:
	var at_desk: bool = visit != null and visit.stage == Visit.Stage.TALKING
	var room: int = carried_room()
	_board.prompt = "Hang up key %d" % room
	_board.enabled = room > 0
	_tray.enabled = at_desk
	if room > 0:
		_tray.prompt = "Give them the key to room %d" % room
	elif at_desk and not visit.papers.is_empty():
		_tray.prompt = "Read their papers"
	else:
		_tray.prompt = "Ask for ID"
	phone.touch.prompt = "Answer the phone" if phone.ringing > 0 else "Call a room"
	phone.touch.enabled = not phone.busy
	if not reach.reading.is_empty():
		hud.set_prompt("Put them back", true)
	elif reach.target != null and is_instance_valid(reach.target) and reach.target.enabled:
		hud.set_prompt(reach.target.prompt)
	else:
		hud.set_prompt("")


func _on_chosen(index: int) -> void:
	if _rooms_offered:
		_rooms_offered = false
		hud.offer([])
		errands.call_room(index + 1)
		return
	if visit != null and hud.is_offering():
		var list: Array[StringName] = visit.options()
		if index < list.size():
			visit.pick(list[index])


func _on_guest(guest: GuestProfile) -> void:
	night.door_busy = true
	visit = Visit.new()
	visit.guest = guest
	visit.night = night
	visit.hud = hud
	visit.reach = reach
	visit.player = player
	visit.gone.connect(_on_gone.bind(visit))
	visit.listed.connect(func() -> void: _rooms_offered = false)
	office.add_child(visit)


func _on_guest_left(guest: GuestProfile, _room: int) -> void:
	if night.walked_out.has(guest) and visit != null and visit.guest == guest:
		visit.walk_out()


func _on_gone(who: Visit) -> void:
	var room: int = night.board.room_of(who.guest.look)
	if room > 0:
		# light goes out after three quarters of an hour to an hour and a half
		_in_room[room] = night.clock.minutes + 45.0 + float(hash(who.guest.full_name) % 45)
		sounds.play_at(&"door_shut", hall.doors[room].global_position, -8.0)
	who.queue_free()
	if visit == who:
		visit = null
	night.door_busy = false


func _on_event(event: NightEvent) -> void:
	errands.begin(event)


func _on_end(outcome: Night.Outcome) -> void:
	running = false
	_show_time()
	hud.offer([])
	hud.hush()
	over.emit(outcome)
