class_name Night
extends RefCounted
## Runs one night by the rules, without any picture or sound. The scene listens
## to the signals; tests run thousands of these.

enum Outcome { RUNNING, SURVIVED, FIRED, TAKEN }

signal guest_arrived(guest: GuestProfile)
signal guest_left(guest: GuestProfile, room: int)
signal event_started(event: NightEvent)
signal ended(outcome: Outcome)

var plan: NightPlan
var clock := NightClock.new()
var board: RoomBoard
var ledger: Ledger
var outcome: Outcome = Outcome.RUNNING
## Who stands at the glass. The others wait outside.
var at_glass: GuestProfile
## Patience only runs while they stand at the glass, not on their way in.
var waiting: bool = true
## Someone is still on the way out, so the next one stays in the rain.
var door_busy: bool = false
var asked: Array[StringName] = []
var refused: Array[GuestProfile] = []
var walked_out: Array[GuestProfile] = []
var _queue: Array[GuestProfile] = []
var _waited: float = 0.0
var _next_event: int = 0


func _init(tonight: NightPlan, cash: int = 0, price: int = 48) -> void:
	plan = tonight
	board = RoomBoard.new(plan.rooms)
	ledger = Ledger.new(cash, plan.rent, price)
	for room: int in plan.taken:
		board.take(room, plan.taken[room].look)
	clock.minute_passed.connect(_on_minute)


func advance(seconds: float) -> void:
	if outcome == Outcome.RUNNING:
		clock.advance(seconds)


## Asks one question. Each one beyond their limit costs ten minutes of patience.
func ask(topic: StringName) -> String:
	if at_glass == null or asked.has(topic):
		return ""
	asked.append(topic)
	if asked.size() > at_glass.questions:
		_waited += 10.0
	return at_glass.answers.get(topic, "")


## Hands over a key. False if there is nobody or the room isn't free.
func give_key(room: int) -> bool:
	if at_glass == null or not board.take(room, at_glass.look):
		return false
	ledger.earn(ledger.room_price, "Room %d" % room)
	if at_glass.tip > 0:
		ledger.earn(at_glass.tip, "Tip")
	_leave_glass(room)
	return true


## Puts someone at the front of the queue, script or not. For the debug menu.
func send(guest: GuestProfile) -> void:
	_queue.push_front(guest)


func refuse() -> void:
	if at_glass != null:
		refused.append(at_glass)
		_leave_glass(0)


func patience_left() -> float:
	return 0.0 if at_glass == null else clampf(1.0 - _waited / at_glass.patience, 0.0, 1.0)


## A monster got the clerk.
func take_player() -> void:
	_end(Outcome.TAKEN)


func _on_minute(minute: int) -> void:
	if outcome != Outcome.RUNNING:
		return
	if at_glass != null and waiting:
		_waited += 1.0
		if _waited >= at_glass.patience:
			walked_out.append(at_glass)
			_leave_glass(0)
	while _next_event < plan.events.size() and plan.events[_next_event].minute() <= minute:
		var event: NightEvent = plan.events[_next_event]
		_next_event += 1
		if event.kind == NightEvent.Kind.ARRIVAL:
			_queue.append(event.guest)
		else:
			event_started.emit(event)
	if at_glass == null and not door_busy and not _queue.is_empty():
		at_glass = _queue.pop_front()
		asked.clear()
		_waited = 0.0
		guest_arrived.emit(at_glass)
	if minute >= NightClock.LENGTH:
		_end(Outcome.SURVIVED if ledger.pay_rent() else Outcome.FIRED)


func _leave_glass(room: int) -> void:
	var guest: GuestProfile = at_glass
	at_glass = null
	guest_left.emit(guest, room)


func _end(how: Outcome) -> void:
	if outcome == Outcome.RUNNING:
		outcome = how
		ended.emit(how)
