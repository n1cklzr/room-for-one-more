class_name Timecard
extends Node
## The first thing you do: write your name on a new timecard. Letters appear
## in pen as you type. On a phone the browser asks for the name instead.

signal signed(name: String)

const LONGEST: int = 18

var reach: Reach
var hud: Hud
var card: Paper
var text: String = ""
var _phone: bool = false


func _ready() -> void:
	_phone = OS.has_feature("web") and DisplayServer.is_touchscreen_available()
	card = Paper.of(Paper.Kind.TIMECARD, null)
	add_child(card)
	card.global_transform = Transform3D(Basis(Vector3.RIGHT, -PI / 2.0), Vector3(0.62, 1.0735, 0.30))
	reach.locked = true
	var papers: Array[Paper] = [card]
	reach.read(papers)
	hud.set_prompt("")


func _process(_delta: float) -> void:
	if not hud.is_talking():
		hud.say("", "Tap to write your name." if _phone else "Type your name, then press Enter.")


## True if the tap was for the card.
func tap() -> bool:
	if not _phone or text != "":
		return false
	var answer: Variant = JavaScriptBridge.eval("prompt('Your name, as it goes on the timecard:', '') || ''")
	write(str(answer))
	finish()
	return true


func write(letters: String) -> void:
	for letter: String in letters:
		var big: String = letter.to_upper()
		if text.length() < LONGEST and (big == " " or Handwriting.STROKES.has(big)):
			text += big
	card.written = text


func erase() -> void:
	text = text.left(-1)
	card.written = text


## An empty card gets signed too. Nobody will ever use the name anyway.
func finish() -> void:
	if text.strip_edges() == "":
		text = ""
		write("NIGHT CLERK")
	reach.locked = false
	hud.hush()
	reach.put_down()
	set_process_input(false)
	set_process(false)
	signed.emit(text.strip_edges())


func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed:
		return
	get_viewport().set_input_as_handled()
	if key.keycode in [KEY_ENTER, KEY_KP_ENTER]:
		finish()
	elif key.keycode == KEY_BACKSPACE:
		erase()
	elif key.unicode >= 32:
		write(String.chr(key.unicode))
