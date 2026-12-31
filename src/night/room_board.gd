class_name RoomBoard
extends RefCounted
## Which rooms exist tonight and who is in them.

enum State { FREE, TAKEN, SEALED }

var count: int = 6
var _states: Dictionary[int, State] = {}
var _guests: Dictionary[int, StringName] = {}


func _init(rooms: int = 6) -> void:
	count = rooms
	for room: int in range(1, rooms + 1):
		_states[room] = State.FREE


func state(room: int) -> State:
	return _states.get(room, State.SEALED)


func guest_in(room: int) -> StringName:
	return _guests.get(room, &"")


func room_of(guest: StringName) -> int:
	for room: int in _guests:
		if _guests[room] == guest:
			return room
	return 0


## False if the room doesn't exist, is taken or is sealed.
func take(room: int, guest: StringName) -> bool:
	if state(room) != State.FREE:
		return false
	_states[room] = State.TAKEN
	_guests[room] = guest
	return true


func seal(room: int) -> void:
	if _states.has(room):
		_states[room] = State.SEALED
		_guests.erase(room)


func free_rooms() -> Array[int]:
	var found: Array[int] = []
	for room: int in range(1, count + 1):
		if _states[room] == State.FREE:
			found.append(room)
	return found
