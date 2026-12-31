class_name Game
extends Node
## Starts the game: loads the office, runs a night, and shows the black cards
## before and after it.

const OFFICE: String = "res://scenes/office/office.tscn"
## The tests point this somewhere else.
var save_path: String = SaveGame.PATH
var office: Office
var shift: Shift
var save: SaveGame
var _wait_for_tap: bool = false


func _ready() -> void:
	save = SaveGame.load_from(save_path)
	if save == null:
		save = SaveGame.new()
	await _start_night()


func _start_night() -> void:
	office = (load(OFFICE) as PackedScene).instantiate() as Office
	add_child(office)
	shift = Shift.new()
	shift.office = office
	shift.plan = load("res://data/nights/night_%d.tres" % save.night) as NightPlan
	add_child(shift)
	if DebugMenu.allowed():
		var menu := DebugMenu.new()
		menu.shift = shift
		shift.add_child(menu)
	shift.over.connect(_on_over)
	shift.hud.dark(1.0, "Sunday, November 23, 1997\n11:00 PM", 0.0)
	office.player().controllable = false
	await office.light_ready
	shift.bake_light()
	var shown: float = Time.get_ticks_msec()
	await shift.warm_up()
	await get_tree().create_timer(maxf(2.6 - (Time.get_ticks_msec() - shown) / 1000.0, 0.1)).timeout
	shift.hud.dark(0.0, "", 2.0)
	var first_time: bool = save.clerk_name == ""
	if first_time:
		await _sign_timecard()
	office.player().controllable = true
	shift.begin(save.cash)
	if first_time:
		shift.read_note()


func _sign_timecard() -> void:
	var timecard := Timecard.new()
	timecard.reach = shift.reach
	timecard.hud = shift.hud
	office.add_child(timecard)
	office.player().timecard = timecard
	save.clerk_name = await timecard.signed
	office.player().timecard = null


func _on_over(outcome: Night.Outcome) -> void:
	office.player().controllable = false
	shift.hud.dark(1.0, morning_text(shift.night, outcome), 2.5)
	if outcome == Night.Outcome.SURVIVED:
		save.cash = shift.night.ledger.cash
		# night 2 doesn't exist yet, so the save stays on night 1
	save.save(save_path)
	await get_tree().create_timer(4.0).timeout
	_wait_for_tap = true


## The drawer, counted.
static func morning_text(night: Night, outcome: Night.Outcome) -> String:
	var text: String = "6:00 AM\n\n"
	for line: Array in night.ledger.lines:
		text += "%s   %s$%d\n" % [line[0], "-" if int(line[1]) < 0 else "", absi(int(line[1]))]
	if outcome == Night.Outcome.FIRED:
		return text + "\nThe drawer is $%d short of the rent.\nYou're fired." % night.ledger.short_by()
	return text + "\n$%d left in the drawer.\nSee you tonight." % night.ledger.cash


func _input(event: InputEvent) -> void:
	var pressed: bool = (event is InputEventKey or event is InputEventMouseButton or event is InputEventScreenTouch) and event.is_pressed()
	if not _wait_for_tap or not pressed:
		return
	_wait_for_tap = false
	shift.queue_free()
	office.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	_start_night()
