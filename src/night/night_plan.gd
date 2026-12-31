class_name NightPlan
extends Resource
## One night as data: rooms, rent, residents and script.

@export_range(1, 7) var number: int = 1
@export_range(1, 12) var rooms: int = 6
@export var rent: int = 144
## Rooms already taken: number to resident.
@export var taken: Dictionary[int, GuestProfile] = {}
@export var events: Array[NightEvent] = []


func arrivals() -> Array[GuestProfile]:
	var found: Array[GuestProfile] = []
	for event: NightEvent in events:
		if event.kind == NightEvent.Kind.ARRIVAL:
			found.append(event.guest)
	return found


func check_ins_needed(room_price: int) -> int:
	return ceili(float(rent) / room_price)


func problems(room_price: int) -> PackedStringArray:
	var found := PackedStringArray()
	var last: int = 0
	for event: NightEvent in events:
		var minute: int = event.minute()
		if minute < 0:
			found.append("night %d: '%s' is not a time between 11 PM and 6 AM" % [number, event.time])
		elif minute < last:
			found.append("night %d: %s is out of order" % [number, event.time])
		last = maxi(minute, last)
		if event.kind == NightEvent.Kind.ARRIVAL and event.guest == null:
			found.append("night %d: nobody arrives at %s" % [number, event.time])
		if event.room > rooms:
			found.append("night %d: room %d at %s doesn't exist" % [number, event.room, event.time])
	var people: Array[GuestProfile] = arrivals()
	people.append_array(taken.values())
	var looks: Dictionary[StringName, bool] = {}
	for guest: GuestProfile in people:
		if guest == null:
			continue
		found.append_array(guest.problems())
		if looks.has(guest.look):
			found.append("night %d: two people look like %s" % [number, guest.look])
		looks[guest.look] = true
	var humans: int = arrivals().filter(func(g: GuestProfile) -> bool: return g != null and g.human).size()
	var free: int = rooms - taken.size()
	if mini(humans - 1, free) < check_ins_needed(room_price):
		found.append("night %d: rent can't be met with humans only and one refusal to spare" % number)
	return found
