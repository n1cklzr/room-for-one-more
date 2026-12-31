extends Node
## godot --headless --fixed-fps 20 --path . res://tests/run_shift.tscn
## The fixed frame rate lets a night pass as fast as the computer can.

var _passed: int = 0
var _failed: int = 0


func _ready() -> void:
	var test := TestShift.new(check)
	add_child(test)
	await test.run()
	# the sound card needs a moment of real time to let go of what was playing
	for i: int in 5:
		OS.delay_msec(30)
		await get_tree().process_frame
	print("%d passed, %d failed" % [_passed, _failed])
	get_tree().quit(1 if _failed > 0 else 0)


func check(ok: bool, what: String) -> void:
	if ok:
		_passed += 1
	else:
		_failed += 1
		printerr("FAILED: ", what)
