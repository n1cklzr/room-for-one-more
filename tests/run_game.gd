extends Node
## godot --headless --fixed-fps 20 --path . res://tests/run_game.tscn
## The whole game from the first black card: signs the timecard, works night 1
## so well that the rent is paid, then does nothing at all and gets fired.

const SAVE: String = "user://test_save.json"

var _passed: int = 0
var _failed: int = 0
var game: Game


func _ready() -> void:
	DirAccess.remove_absolute(SAVE)
	game = Game.new()
	game.save_path = SAVE
	add_child(game)
	await _sign()
	await _work_all_night()
	await _sleep_all_night()
	game.queue_free()
	DirAccess.remove_absolute(SAVE)
	for i: int in 5:
		OS.delay_msec(30)
		await get_tree().process_frame
	print("%d passed, %d failed" % [_passed, _failed])
	get_tree().quit(1 if _failed > 0 else 0)


func _sign() -> void:
	check(await _until(func() -> bool: return game.shift != null and game.office.player().timecard != null, 15.0), "a timecard comes first")
	var card: Timecard = game.office.player().timecard
	check(not game.shift.running, "the night waits for the name")
	game.shift.reach.use()
	check(game.shift.reach.reading.size() == 1, "the card can't be put away unsigned")
	for letter: String in "Sam7 {x":
		var key := InputEventKey.new()
		key.pressed = true
		key.unicode = letter.unicode_at(0)
		Input.parse_input_event(key)
	Input.flush_buffered_events()
	await _seconds(0.2)
	check(card.text.begins_with("SAM") and card.card.written == card.text, "typing writes on the card (%s)" % card.text)
	while card.text.length() > 3:
		card.erase()
	var enter := InputEventKey.new()
	enter.pressed = true
	enter.keycode = KEY_ENTER
	Input.parse_input_event(enter)
	Input.flush_buffered_events()
	check(await _until(func() -> bool: return game.shift.running, 3.0), "Enter starts the night")
	check(game.save.clerk_name == "SAM", "and the name is remembered")
	check(game.office.player().controllable, "the clerk can move")


## Everyone gets a room as long as there are keys.
func _work_all_night() -> void:
	var shift: Shift = game.shift
	var served: Array[String] = []
	var frames: int = 0
	while shift.running and frames < 20 * 60 * 9:
		frames += 1
		await get_tree().process_frame
		# the boring hours go by faster
		shift.speed = 1.0 if shift.visit != null else 12.0
		if shift.visit == null or shift.visit.stage != Visit.Stage.TALKING or served.has(shift.visit.guest.full_name):
			continue
		var free: Array[int] = shift.night.board.free_rooms()
		served.append(shift.visit.guest.full_name)
		if free.is_empty():
			shift.visit.pick(&"refuse")
			continue
		(shift._keys[free[0]].find_children("*", "Touchable", true, false)[0] as Touchable).used.emit()
		shift._use_tray()
	check(served.size() == 5, "five guests are served: %s" % ", ".join(served))
	check(shift.night.outcome == Night.Outcome.SURVIVED, "a full motel pays the rent")
	check(shift.night.ledger.cash > 0, "with $%d left over" % shift.night.ledger.cash)
	var text: String = Game.morning_text(shift.night, shift.night.outcome)
	check(text.contains("Rent   -$144") and text.contains("See you tonight."), "the drawer is counted line by line")
	var saved: SaveGame = SaveGame.load_from(SAVE)
	check(saved != null and saved.clerk_name == "SAM" and saved.cash == shift.night.ledger.cash, "and saved")


func _sleep_all_night() -> void:
	var before: int = game.shift.get_instance_id()
	await _until(func() -> bool: return game._wait_for_tap, 6.0)
	var tap := InputEventScreenTouch.new()
	tap.pressed = true
	Input.parse_input_event(tap)
	Input.flush_buffered_events()
	check(await _until(func() -> bool: return is_instance_valid(game.shift) and game.shift.get_instance_id() != before and game.shift.running, 15.0), "a tap starts over, without a new timecard")
	game.shift.night.ledger.cash = 0
	game.shift.speed = 30.0
	check(await _until(func() -> bool: return not game.shift.running, 40.0), "the night passes")
	check(game.shift.night.outcome == Night.Outcome.FIRED, "an empty drawer costs the job")
	check(Game.morning_text(game.shift.night, Night.Outcome.FIRED).contains("$144 short"), "and says how much was missing")


func check(ok: bool, what: String) -> void:
	if ok:
		_passed += 1
	else:
		_failed += 1
		printerr("FAILED: ", what)


func _until(what: Callable, seconds: float) -> bool:
	for i: int in int(seconds * 20.0):
		if what.call():
			return true
		await get_tree().process_frame
	return what.call()


func _seconds(seconds: float) -> void:
	for i: int in int(seconds * 20.0):
		await get_tree().process_frame
