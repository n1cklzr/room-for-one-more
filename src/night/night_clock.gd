class_name NightClock
extends RefCounted
## 11 PM to 6 AM. Counts minutes of the night and knows nothing else.

const LENGTH: int = 420
const START_HOUR: int = 23

## Fires once for every minute, in order, even when time jumps.
signal minute_passed(minute: int)

var minutes: float = 0.0
var seconds_per_minute: float = 8.0 * 60.0 / LENGTH
var _last: int = 0


func advance(seconds: float) -> void:
	minutes = minf(minutes + seconds / seconds_per_minute, LENGTH)
	while _last < int(minutes):
		_last += 1
		minute_passed.emit(_last)


func jump_to(minute: int) -> void:
	advance(maxf(minute - minutes, 0.0) * seconds_per_minute)


func is_over() -> bool:
	return minutes >= LENGTH


func text() -> String:
	return text_at(int(minutes))


static func text_at(minute: int) -> String:
	var hour: int = (START_HOUR + minute / 60) % 24
	return "%d:%02d %s" % [12 if hour % 12 == 0 else hour % 12, minute % 60, "PM" if hour >= 12 else "AM"]


## Reads "11:12 PM" as the 12th minute of the night. -1 if it isn't a time between 11 PM and 6 AM.
static func minute_of(clock_text: String) -> int:
	var parts: PackedStringArray = clock_text.replace(":", " ").split(" ", false)
	if parts.size() != 3 or not parts[0].is_valid_int() or not parts[1].is_valid_int():
		return -1
	var hour: int = int(parts[0]) % 12 + (12 if parts[2] == "PM" else 0)
	var minute: int = posmod(hour - START_HOUR, 24) * 60 + int(parts[1])
	return minute if minute <= LENGTH else -1
