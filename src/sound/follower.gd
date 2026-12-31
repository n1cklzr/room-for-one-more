class_name Follower
extends Node
## Footsteps for the clerk, and a second set in the dark hall: about 0.4 s
## behind, stopping when the clerk stops. Nobody is ever there.

const LATE: float = 0.4
const BEHIND: float = 2.4

var player: Player
var sounds: Sounds
var active: bool = false
var _walked: float = 0.0
var _next: float = 0.0
var _echo: Array[float] = []
## How many steps the other one has taken. Tests read it.
var heard: int = 0


func _process(delta: float) -> void:
	var pace := Vector3(player.velocity.x, 0.0, player.velocity.z)
	var in_hall: bool = player.global_position.x > Zones.BORDER
	_walked += pace.length() * delta
	if _walked >= _next:
		_next = _walked + Tuning.num("player/step_length")
		var soft: bool = player.global_position.z > 3.9 or (not in_hall and player.global_position.z > 0.0)
		sounds.play_at(&"step_carpet" if soft else &"step_lino", player.global_position)
		if active and in_hall:
			_echo.append(LATE)
	for i: int in range(_echo.size() - 1, -1, -1):
		_echo[i] -= delta
		if _echo[i] <= 0.0:
			_echo.remove_at(i)
			heard += 1
			var back: Vector3 = -pace.normalized() if pace.length() > 0.1 else player.global_basis.z
			sounds.play_at(&"step_other", player.global_position + back * BEHIND)
