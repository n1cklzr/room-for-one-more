class_name FramePacer
extends Node
## Phones and laptops differ a lot, so the browser version watches its own
## frame rate and trades resolution for smoothness. It changes in rare steps,
## because a picture that keeps changing sharpness is worse than a soft one.

const WINDOW: float = 1.5
const STEP: float = 0.10

var _time: float = 0.0
var _frames: int = 0
var _settle: float = 4.0
## After this many steps down it stops trying to go back up.
var _drops: int = 0


func _process(delta: float) -> void:
	if _settle > 0.0:
		_settle -= delta
		return
	_time += delta
	_frames += 1
	if _time < WINDOW:
		return
	var fps: float = float(_frames) / _time
	_time = 0.0
	_frames = 0
	var view: Viewport = get_viewport()
	var scale: float = next_scale(view.scaling_3d_scale, fps, _drops < 3)
	if is_equal_approx(scale, view.scaling_3d_scale):
		return
	if scale < view.scaling_3d_scale:
		_drops += 1
	view.scaling_3d_scale = scale
	_settle = 1.0


static func next_scale(now: float, fps: float, may_rise: bool) -> float:
	if fps < 42.0:
		return maxf(now - STEP, Tuning.num("browser/scale_low"))
	if fps > 57.0 and may_rise:
		return minf(now + STEP, Tuning.num("browser/scale_high"))
	return now
