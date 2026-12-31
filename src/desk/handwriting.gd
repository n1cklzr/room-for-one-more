class_name Handwriting
extends RefCounted
## Draws capitals and signatures as pen strokes. Every writer has their own
## slant, size and shake, taken from a seed, so two cards never match exactly.

## Points are column and row on a grid 4 wide and 6 high, baseline at row 6.
## A stroke that starts with ~ is drawn as a curve.
const STROKES: Dictionary[String, String] = {
	"A": "06 20 46;14 34", "B": "00 06;~00 20 31 32 23 03;~03 23 34 35 26 06", "C": "~41 30 10 01 05 16 36 45",
	"D": "00 06;~00 20 42 44 26 06", "E": "40 00 06 46;03 33", "F": "40 00 06;03 33", "G": "~41 30 10 01 05 16 36 44;44 24",
	"H": "00 06;40 46;03 43", "I": "20 26", "J": "~40 43 45 26 15 04", "K": "00 06;40 03 46", "L": "00 06 46",
	"M": "06 00 23 40 46", "N": "06 00 46 40", "O": "~20 02 04 26 44 42 20", "P": "06 00;~00 30 41 42 33 03",
	"Q": "~20 02 04 26 44 42 20;34 47", "R": "06 00;~00 30 41 42 33 03;23 46", "S": "~41 30 10 01 12 33 44 35 16 05",
	"T": "00 40;20 26", "U": "~00 04 16 36 44 40", "V": "00 26 40", "W": "00 16 22 36 40", "X": "00 46;40 06",
	"Y": "00 23 40;23 26", "Z": "00 40 06 46",
	"0": "~20 02 04 26 44 42 20", "1": "11 20 26", "2": "~01 10 30 41 32 06;06 46", "3": "~01 10 30 41 32 13;~13 33 44 35 16 05",
	"4": "30 04 44;30 36", "5": "40 10 03;~03 23 44 45 26 05", "6": "~30 02 04 16 36 44 33 13 04", "7": "00 40 16",
	"8": "~20 01 12 33 44 26 05 14 32 41 20", "9": "~43 23 02 01 20 41 43 36",
	".": "25 26", ",": "25 17", "'": "20 21", "#": "10 06;30 26;02 42;04 44", "-": "13 33", "/": "40 06",
}

var ink: Color = Color(0.09, 0.12, 0.33, 0.92)
var _rng := RandomNumberGenerator.new()
var _slant: float
var _narrow: float
var _shake: float
var _seed: int


func _init(writer: String) -> void:
	_seed = hash(writer)
	_rng.seed = _seed
	_slant = _rng.randf_range(-0.05, 0.28)
	_narrow = _rng.randf_range(0.78, 1.0)
	_shake = _rng.randf_range(0.10, 0.26)
	if _rng.randf() < 0.4:
		ink = Color(0.07, 0.07, 0.09, 0.92)


## Capitals along a line. Shrinks the letters when the space is too short.
func print_line(page: CanvasItem, text: String, at: Vector2, height: float, room: float) -> void:
	# the same words always look the same, even when the page is drawn twice
	_rng.seed = _seed + hash(text)
	var step: float = height / 6.0
	var advance: float = step * 5.6 * _narrow
	if text.length() * advance > room:
		step *= room / (text.length() * advance)
		advance = step * 5.6 * _narrow
	var pen: Vector2 = at
	for letter: String in text.to_upper():
		if STROKES.has(letter):
			var wobble := Vector2(0.0, _rng.randf_range(-1.0, 1.0) * _shake * step)
			var scale: float = step * _rng.randf_range(0.93, 1.07)
			for stroke: String in STROKES[letter].split(";"):
				_stroke(page, _points(stroke, pen + wobble, scale), maxf(height * 0.075, 1.6))
		pen.x += advance * (0.62 if letter in " .,'I1" else 1.0)


## First letters readable, the rest a line that rises and falls like the name.
func sign_name(page: CanvasItem, text: String, at: Vector2, height: float) -> void:
	_rng.seed = _seed + 7
	var pen: Vector2 = at
	for word: String in text.split(" "):
		var capital: String = word.left(1).to_upper()
		if STROKES.has(capital):
			for stroke: String in STROKES[capital].split(";"):
				_stroke(page, _points("~" + stroke.trim_prefix("~"), pen, height / 6.0 * 1.25), height * 0.06)
		pen.x += height * 0.85
		if word.length() < 3:
			pen.x += height * 0.1
			continue
		var line := PackedVector2Array([pen + Vector2(-height * 0.25, 0.0)])
		for letter: String in word.substr(1).to_lower():
			var rise: float = 0.30
			if letter in "bdfhklt":
				rise = 0.85
			elif letter in "gjpqyz":
				rise = -0.55
			var wide: float = height * _rng.randf_range(0.16, 0.26)
			line.append(pen + Vector2(wide * 0.5 + rise * height * _slant, -rise * height * _rng.randf_range(0.85, 1.1)))
			line.append(pen + Vector2(wide, -height * _rng.randf_range(0.0, 0.08)))
			pen.x += wide
		line.append(pen + Vector2(height * _rng.randf_range(0.4, 0.9), -height * _rng.randf_range(0.0, 0.25)))
		_stroke(page, _smooth(line), height * 0.055)
		pen.x += height * 0.5


func _points(stroke: String, at: Vector2, step: float) -> PackedVector2Array:
	var raw := PackedVector2Array()
	for pair: String in stroke.trim_prefix("~").split(" "):
		var grid := Vector2(float(pair[0].to_int()), float(pair[1].to_int()) - 6.0)
		grid += Vector2(_rng.randf_range(-1.0, 1.0), _rng.randf_range(-1.0, 1.0)) * _shake
		raw.append(at + Vector2(grid.x * _narrow - grid.y * _slant, grid.y) * step)
	return _smooth(raw) if stroke.begins_with("~") else raw


## Catmull-Rom through all points.
static func _smooth(points: PackedVector2Array) -> PackedVector2Array:
	if points.size() < 3:
		return points
	var out := PackedVector2Array()
	for i: int in points.size() - 1:
		var before: Vector2 = points[maxi(i - 1, 0)]
		var after: Vector2 = points[mini(i + 2, points.size() - 1)]
		for k: int in 6:
			out.append(points[i].cubic_interpolate(points[i + 1], before, after, k / 6.0))
	out.append(points[points.size() - 1])
	return out


func _stroke(page: CanvasItem, points: PackedVector2Array, width: float) -> void:
	page.draw_polyline(points, ink, width, true)
	page.draw_circle(points[0], width * 0.5, ink, true, -1.0, true)
	page.draw_circle(points[points.size() - 1], width * 0.5, ink, true, -1.0, true)
