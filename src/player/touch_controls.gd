class_name TouchControls
extends Node
## Phone controls: drag on the left half to walk, on the right half to look.

@export var player: Player
## Finger travel for full walking speed, as a share of the screen height.
const REACH: float = 0.12

var _walk_finger: int = -1
var _look_finger: int = -1
var _walk_from: Vector2 = Vector2.ZERO


func _input(event: InputEvent) -> void:
	var size: Vector2 = get_viewport().get_visible_rect().size
	var touch := event as InputEventScreenTouch
	if touch != null:
		if not touch.pressed:
			if touch.index == _walk_finger:
				_walk_finger = -1
				player.stick = Vector2.ZERO
			elif touch.index == _look_finger:
				_look_finger = -1
		elif touch.position.x < size.x * 0.5 and _walk_finger < 0:
			_walk_finger = touch.index
			_walk_from = touch.position
		elif _look_finger < 0:
			_look_finger = touch.index
		return
	var drag := event as InputEventScreenDrag
	if drag == null:
		return
	if drag.index == _walk_finger:
		player.stick = ((drag.position - _walk_from) / (size.y * REACH)).limit_length(1.0)
	elif drag.index == _look_finger:
		player.turn(drag.relative / size.y * Tuning.num("browser/touch_turn"))
