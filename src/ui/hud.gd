class_name Hud
extends CanvasLayer
## Everything written on the screen: what the hand would do, what people say,
## what you could ask, and black cards between nights.

signal chosen(index: int)
signal line_done

const FONT_SIZE: float = 0.026
const PAPER := Color(0.93, 0.92, 0.88)

var _root := Control.new()
var _dot := ColorRect.new()
var _prompt := Label.new()
var _speech := Label.new()
var _list := VBoxContainer.new()
var _dark := ColorRect.new()
var _card := Label.new()
var _lines: Array[Array] = []
var _line_left: float = 0.0


func _init() -> void:
	layer = 20


func _ready() -> void:
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_dark.color = Color.BLACK
	_dark.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dark.modulate.a = 0.0
	_root.add_child(_dark)
	_dot.color = Color(PAPER, 0.55)
	_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_dot)
	for label: Label in [_prompt, _speech, _card]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_dress(label)
		_root.add_child(label)
	_card.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_root.add_child(_list)
	get_viewport().size_changed.connect(_fit)
	_fit()
	set_prompt("")


func _process(delta: float) -> void:
	if _line_left <= 0.0:
		return
	_line_left -= delta
	if _line_left > 0.0:
		return
	_lines.pop_front()
	if _lines.is_empty():
		_speech.text = ""
		line_done.emit()
	else:
		_show_line()


## Queues a subtitle and returns how long it stays.
func say(who: String, line: String) -> float:
	var seconds: float = reading_time(line)
	_lines.append([who, line, seconds])
	if _lines.size() == 1:
		_show_line()
	return seconds


static func reading_time(line: String) -> float:
	return maxf(1.6, 0.9 + line.length() * 0.048)


func is_talking() -> bool:
	return not _lines.is_empty()


func hush() -> void:
	_lines.clear()
	_line_left = 0.0
	_speech.text = ""


func speech() -> String:
	return _speech.text


func set_prompt(text: String, below: bool = false) -> void:
	_prompt.text = text
	_prompt.position.y = _root.get_viewport_rect().size.y * (0.84 if below else 0.53)
	_dot.visible = text != "" and not below and not is_offering()
	_prompt.visible = not is_offering()


## Offers things to say. Empty hides the list.
func offer(options: PackedStringArray) -> void:
	for row: Node in _list.get_children():
		_list.remove_child(row)
		row.queue_free()
	for i: int in options.size():
		var row := Label.new()
		row.text = "%d   %s" % [i + 1, options[i]]
		_dress(row)
		_list.add_child(row)
	_fit()


func is_offering() -> bool:
	return _list.get_child_count() > 0


func choose(index: int) -> void:
	if index >= 0 and index < _list.get_child_count():
		chosen.emit(index)


## A finger or click on the list. True if it hit a row.
func tap(at: Vector2) -> bool:
	for i: int in _list.get_child_count():
		if (_list.get_child(i) as Label).get_global_rect().grow(6.0).has_point(at):
			choose(i)
			return true
	return false


## Fades the picture to black (1) or back (0), with words on it.
func dark(amount: float, words: String = "", seconds: float = 1.2) -> Tween:
	if words != "":
		_card.text = words
	var fade: Tween = create_tween().set_parallel()
	fade.tween_property(_dark, "modulate:a", amount, seconds)
	fade.tween_property(_card, "modulate:a", amount, seconds)
	return fade


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and is_offering():
		choose(int(key.physical_keycode) - KEY_1)


func _show_line() -> void:
	_line_left = _lines[0][2]
	_speech.text = "%s: %s" % [_lines[0][0], _lines[0][1]] if _lines[0][0] != "" else String(_lines[0][1])


func _dress(label: Label) -> void:
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_color_override(&"font_color", PAPER)
	label.add_theme_color_override(&"font_shadow_color", Color(0, 0, 0, 0.45))
	label.add_theme_constant_override(&"shadow_offset_x", 0)
	label.add_theme_constant_override(&"shadow_offset_y", 1)
	label.add_theme_constant_override(&"shadow_outline_size", 9)


func _fit() -> void:
	var size: Vector2 = _root.get_viewport_rect().size
	var em: float = size.y * FONT_SIZE * (1.35 if DisplayServer.is_touchscreen_available() else 1.0)
	for label: Label in [_prompt, _speech, _card]:
		label.add_theme_font_size_override(&"font_size", roundi(em * (1.25 if label == _card else 1.0)))
	for row: Node in _list.get_children():
		(row as Label).add_theme_font_size_override(&"font_size", roundi(em))
	_list.add_theme_constant_override(&"separation", roundi(em * 0.45))
	_dot.size = Vector2.ONE * maxf(size.y * 0.005, 3.0)
	_dot.position = size * 0.5 - _dot.size * 0.5
	_prompt.position = Vector2(size.x * 0.25, size.y * 0.53)
	_prompt.size = Vector2(size.x * 0.5, em * 2.0)
	_speech.position = Vector2(size.x * 0.16, size.y * 0.87)
	_speech.size = Vector2(size.x * 0.68, em * 3.0)
	_card.position = Vector2(size.x * 0.15, size.y * 0.2)
	_card.size = Vector2(size.x * 0.7, size.y * 0.6)
	_list.size = Vector2(size.x * 0.34, 0.0)
	# the last row always sits above the subtitles, however long the list is
	_list.position = Vector2(size.x * 0.63, size.y * 0.83 - _list.get_combined_minimum_size().y)
