class_name TestShift
extends Node
## Plays check-ins in the real office, faster than life: the scene has to keep
## up with the rules, whatever the clerk does.

const STEP: float = 0.05

var _check: Callable
var office: Office
var shift: Shift


func _init(check: Callable) -> void:
	_check = check


func run() -> void:
	office = (load("res://scenes/office/office.tscn") as PackedScene).instantiate() as Office
	(office.get_node("Player") as Player).controllable = false
	add_child(office)
	shift = Shift.new()
	shift.office = office
	shift.plan = load("res://data/nights/night_1.tres") as NightPlan
	add_child(shift)
	shift.begin()
	await _admit_dale()
	await _refuse_tessa()
	await _ignore_ray()
	await _phone_and_towels()
	await _power_cut()
	await _knocking_and_key_7()
	await _morning()
	shift.queue_free()
	office.queue_free()
	await get_tree().process_frame


func _admit_dale() -> void:
	shift.night.clock.jump_to(NightClock.minute_of("11:12 PM"))
	var visit: Visit = shift.visit
	_check.call(visit != null and visit.guest.full_name == "Dale Heflin", "Dale comes at 11:12")
	_check.call(await _until(func() -> bool: return visit.stage == Visit.Stage.TALKING, 25.0), "and reaches the glass")
	_check.call(visit.person.global_position.distance_to(Person.AT_GLASS) < 0.03, "at the right spot")
	_check.call(await _until(func() -> bool: return shift.hud.speech().begins_with("Trucker: Evening"), 3.0), "his greeting is on screen, still without his name")
	shift._toggle_talk()
	_check.call(shift.hud.is_offering(), "looking at him offers questions")
	shift.hud.choose(0)
	_check.call(not shift.hud.is_offering(), "picking one closes the list")
	_check.call(await _until(func() -> bool: return visit.papers.size() == 2, 25.0), "ID and card come through the tray")
	await _until(func() -> bool: return visit.papers[1].position.is_equal_approx(Visit.FORM_PLACE), 3.0)
	_check.call(visit.papers[0].position.distance_to(Visit.ID_PLACE) < 0.01, "and lie on the desk side")
	shift._use_tray()
	_check.call(shift.reach.reading.size() == 2, "both papers can be read side by side")
	await _seconds(1.5)
	_check.call(shift.reach.reading[0].position.distance_to(Reach.READ_LEFT.origin) < 0.01, "close to the eyes")
	shift.reach.use()
	_check.call(shift.reach.reading.is_empty(), "and be put down again")
	await _seconds(1.0)
	_check.call(visit.papers[0].get_parent() == visit and visit.papers[0].position.distance_to(Visit.ID_PLACE) < 0.01, "back on the tray")
	_take_key(3)
	_check.call(shift.carried_room() == 3, "key 3 is in the hand")
	_take_key(1)
	_check.call(shift.carried_room() == 1, "taking key 1 puts key 3 back")
	await _seconds(0.6)
	_check.call((shift._keys[3] as Node3D).get_parent().name == &"KeyBoard", "on its hook")
	shift._use_tray()
	_check.call(shift.night.board.room_of(&"dale") == 1 and shift.night.ledger.cash == 50, "Dale gets room 1, pays 48 and leaves a tip")
	_check.call(shift.carried_room() == 0 and not shift._keys.has(1), "the key is gone from the office")
	_check.call(await _until(func() -> bool: return shift.visit == null, 40.0), "Dale walks out")
	_check.call(not shift.night.door_busy, "and the door is free again")


func _refuse_tessa() -> void:
	shift.night.clock.jump_to(NightClock.minute_of("11:50 PM"))
	var visit: Visit = shift.visit
	_check.call(visit != null and visit.guest.full_name == "Tessa Quill", "Tessa comes at 11:50")
	await _until(func() -> bool: return visit.stage == Visit.Stage.TALKING, 25.0)
	visit.pick(&"from")
	_check.call(await _until(func() -> bool: return shift.hud.speech() == "Woman: Does that matter?", 20.0), "she answers, without a name")
	shift._toggle_talk()
	shift._use_tray()
	_check.call(visit._asked_for_id and not shift.hud.is_offering(), "asking for ID at the tray closes the list")
	shift._toggle_talk()
	var row := shift.hud._list.get_child(0) as Label
	_check.call(row.text == "1   " + GuestProfile.TOPICS[visit.options()[0]] and not visit.options().has(&"id"), "and the next list has no ID in it (%s)" % row.text)
	shift.player.look(0.0, 1.2)
	await _seconds(0.2)
	shift.player.tap(Vector2(4.0, 4.0))
	_check.call(not shift.hud.is_offering(), "a tap beside the list closes it")
	shift.player.look(0.0, 0.0)
	visit.pick(&"refuse")
	_check.call(shift.night.refused.size() == 1, "she is refused")
	_check.call(await _until(func() -> bool: return shift.visit == null, 40.0), "and leaves")


func _ignore_ray() -> void:
	shift.night.clock.jump_to(NightClock.minute_of("1:05 AM"))
	var visit: Visit = shift.visit
	_check.call(visit != null and visit.guest.full_name == "Ray Castellano", "Ray comes at 1:05")
	await _until(func() -> bool: return visit.stage == Visit.Stage.TALKING, 25.0)
	_check.call(shift.night.patience_left() > 0.97, "his patience starts at the glass, not in the rain")
	var nervous: bool = false
	for i: int in 3000:
		await _seconds(STEP)
		nervous = nervous or visit._nervous
		if visit.stage == Visit.Stage.LEAVING:
			break
	_check.call(nervous, "waiting makes him nervous")
	_check.call(shift.night.walked_out.size() == 1, "then he gives up")
	_check.call(await _until(func() -> bool: return shift.visit == null, 40.0), "and is gone")


func _phone_and_towels() -> void:
	var errands: Errands = shift.errands
	# time stands still, so the rest of the night doesn't get in the way
	shift.speed = 0.0
	errands._waiting.clear()
	errands._call = null
	errands._again = 0.0
	shift.phone.ringing = 0
	errands.begin(shift.plan.events[5])
	_check.call(await _until(func() -> bool: return shift.phone.ringing == 2, 2.0), "room 2 rings")
	_check.call(await _until(func() -> bool: return shift.phone.ringing == 0, 40.0), "for half a minute")
	_check.call(await _until(func() -> bool: return shift.phone.ringing == 2, 30.0), "and tries again later")
	_check.call(shift.sounds.played.has(&"phone"), "you can hear it")
	shift.phone.touch.used.emit()
	_check.call(shift.phone.ringing == 0, "picking up stops the ringing")
	_check.call(await _until(func() -> bool: return errands.open.has(&"towels"), 20.0), "Doreen wants towels")
	shift.phone.touch.used.emit()
	_check.call(shift.hud.is_offering(), "the phone offers all rooms")
	shift.hud.choose(3)
	_check.call(await _until(func() -> bool: return shift.hud.speech().contains("Nobody picks up"), 10.0), "nobody answers in an empty room")
	await _until(func() -> bool: return not shift.phone.busy, 10.0)
	errands.open[&"tv_too_loud"] = 2
	errands.call_room(5)
	_check.call(await _until(func() -> bool: return errands.done.has(&"tv_too_loud"), 25.0), "Walt turns his television down")
	_check.call(shift.hall.doors[5].loudness < 0.5, "and it is quieter")
	_stand(Vector3(3.0, 0.0, 1.9))
	shift.hall.closet.held_open = true
	errands._towels[0].used.emit()
	_check.call(shift.reach.carrying != null, "towels are in the arms")
	_stand(Vector3(6.87, 0.0, 4.6))
	await _seconds(0.2)
	_check.call(shift.hall.doors[2].touch.prompt.contains("towels"), "the door knows about the towels")
	var cash: int = shift.night.ledger.cash
	shift.hall.doors[2].touch.used.emit()
	_check.call(await _until(func() -> bool: return errands.done.has(&"towels"), 25.0), "Doreen takes them")
	_check.call(shift.night.ledger.cash == cash + 2, "and pays two dollars")
	_check.call(shift.reach.carrying == null, "the arms are empty")
	_check.call(await _until(func() -> bool: return shift.hall.doors[2].swing.amount == 0.0, 6.0), "her door closes")
	shift.hall.doors[3].touch.used.emit()
	await _seconds(2.0)
	_check.call(shift.hall.doors[3].swing.amount > 0.9 and shift.hall.rooms[3].visible, "an empty room can be looked into")
	shift.hall.doors[3].touch.used.emit()
	_check.call(await _until(func() -> bool: return not shift.hall.rooms[3].visible, 4.0), "and shut again")


func _power_cut() -> void:
	shift.speed = 1.0
	_stand(Vector3(0.1, 0.0, 1.3))
	shift.night.clock.jump_to(NightClock.minute_of("2:50 AM"))
	_check.call(not shift.hall.powered, "the breaker trips at 2:50")
	_check.call(shift.errands._panel.enabled, "and can be reset")
	_stand(Vector3(4.0, 0.0, 4.6))
	var before: int = shift.errands.steps.heard
	for i: int in 40:
		shift.player.global_position.x += 0.09
		shift.player.velocity = Vector3(1.35, 0.0, 0.0)
		await get_tree().process_frame
	_check.call(shift.errands.steps.heard > before, "someone walks behind you in the dark")
	shift.player.velocity = Vector3.ZERO
	await _seconds(1.0)
	before = shift.errands.steps.heard
	await _seconds(2.0)
	_check.call(shift.errands.steps.heard == before, "and stops when you stop")
	shift.errands._panel.used.emit()
	_check.call(shift.hall.powered and shift.errands.done.has(&"breaker"), "the breaker brings the light back")
	_check.call(not shift.errands.steps.active, "and the steps are gone")


func _knocking_and_key_7() -> void:
	_stand(Vector3(0.1, 0.0, 1.3))
	await _until(func() -> bool: return shift.night.at_glass != null, 90.0)
	shift.visit.walk_out()
	shift.night.refuse()
	shift.night.clock.jump_to(NightClock.minute_of("4:30 AM"))
	_check.call(shift.errands.open.has(&"knocking"), "knocking starts at 4:30")
	_check.call(shift.night.board.guest_in(shift.errands.knocking_room) == &"", "from a room nobody is in")
	await _seconds(0.3)
	_check.call(shift.sounds.played.has(&"knock_inside"), "it can be heard")
	_stand(shift.hall.doors[shift.errands.knocking_room].global_position + Vector3(0.0, 0.0, -1.0))
	await _seconds(0.3)
	_check.call(shift.errands.done.has(&"knocking"), "and stops when you stand at the door")
	_check.call(not shift.office.has_node("Interior/KeyBoard/Key7"), "hook 7 is empty")
	shift.night.clock.jump_to(NightClock.minute_of("5:20 AM"))
	var key := shift.office.get_node_or_null("Interior/KeyBoard/Key7") as Node3D
	_check.call(key != null and key.visible, "a key hangs on hook 7 at 5:20")
	(key.find_children("*", "Touchable", true, false)[0] as Touchable).used.emit()
	_check.call(shift.hud.speech() == "You: There is no room 7.", "for a room that doesn't exist")


func _morning() -> void:
	var how: Array[Night.Outcome] = []
	shift.over.connect(func(outcome: Night.Outcome) -> void: how.append(outcome))
	shift.night.clock.jump_to(NightClock.LENGTH)
	_check.call(how == [Night.Outcome.FIRED] and not shift.running, "one room sold isn't enough: fired at 6 AM")
	_check.call(shift._clock.hours > 5.9 and shift._clock.hours <= 6.0, "the wall clock shows six")


func _stand(at: Vector3) -> void:
	shift.player.global_position = at
	shift.player.velocity = Vector3.ZERO


func _take_key(room: int) -> void:
	(shift._keys[room].find_children("*", "Touchable", true, false)[0] as Touchable).used.emit()


func _until(what: Callable, seconds: float) -> bool:
	var left: float = seconds
	while left > 0.0:
		if what.call():
			return true
		await get_tree().process_frame
		left -= get_process_delta_time()
	return false


func _seconds(count: float) -> void:
	var left: float = count
	while left > 0.0:
		await get_tree().process_frame
		left -= get_process_delta_time()
