class_name NightEvent
extends Resource
## One line of a night's script.

enum Kind { ARRIVAL, PHONE, TOWELS, BREAKER, NOISE, SWAP, NOTE }

## Clock time, such as "11:12 PM".
@export var time: String
@export var kind: Kind = Kind.ARRIVAL
@export var guest: GuestProfile
@export_range(0, 12) var room: int = 0
## Who or what, for scripted moments.
@export var id: StringName
@export var lines: PackedStringArray = []


func minute() -> int:
	return NightClock.minute_of(time)
