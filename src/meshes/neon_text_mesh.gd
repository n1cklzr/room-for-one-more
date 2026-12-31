@tool
class_name NeonTextMesh
extends TubePathMesh
## Single-stroke lettering bent from tube, like a real neon sign.

@export var text: String = "MOTEL":
	set(v):
		text = v
		_rebuild()
@export_range(0.02, 3.0, 0.01, "suffix:m") var height: float = 0.5:
	set(v):
		height = v
		_rebuild()
@export_range(0.2, 1.5, 0.01) var width_ratio: float = 0.62:
	set(v):
		width_ratio = v
		_rebuild()
@export_range(0.0, 1.0, 0.01) var gap_ratio: float = 0.26:
	set(v):
		gap_ratio = v
		_rebuild()

# Strokes in a 1 x 1 box, y up. A tube never crosses itself.
const STROKES: Dictionary[String, Array] = {
	"M": [[0, 0, 0, 1, 0.5, 0.35, 1, 1, 1, 0]],
	"O": [[0.5, 1, 0.12, 0.93, 0, 0.7, 0, 0.3, 0.12, 0.07, 0.5, 0, 0.88, 0.07, 1, 0.3, 1, 0.7, 0.88, 0.93, 0.56, 1]],
	"T": [[0, 1, 1, 1], [0.5, 0.93, 0.5, 0]],
	"E": [[1, 1, 0, 1, 0, 0, 1, 0], [0.07, 0.52, 0.8, 0.52]],
	"L": [[0, 1, 0, 0, 0.95, 0]],
	"V": [[0, 1, 0.5, 0, 1, 1]],
	"A": [[0, 0, 0.5, 1, 1, 0], [0.24, 0.34, 0.76, 0.34]],
	"C": [[1, 0.78, 0.86, 0.95, 0.5, 1, 0.12, 0.93, 0, 0.7, 0, 0.3, 0.12, 0.07, 0.5, 0, 0.86, 0.05, 1, 0.22]],
	"N": [[0, 0, 0, 1, 1, 0, 1, 1]],
	"Y": [[0, 1, 0.5, 0.48, 1, 1], [0.5, 0.42, 0.5, 0]],
}


func _init() -> void:
	_rebuild()


func _rebuild() -> void:
	var out: Array[PackedVector3Array] = []
	var w: float = height * width_ratio
	var step: float = w + height * gap_ratio
	var x: float = -(float(text.length()) * step - height * gap_ratio) * 0.5
	for ch: String in text:
		if STROKES.has(ch):
			for stroke: Array in STROKES[ch]:
				var path := PackedVector3Array()
				for i: int in range(0, stroke.size(), 2):
					path.append(Vector3(x + float(stroke[i]) * w, (float(stroke[i + 1]) - 0.5) * height, 0.0))
				# the ends turn back into the sign, where the electrodes sit
				var back := Vector3(0, 0, -radius * 5.0)
				path.insert(0, path[0] + back)
				path.append(path[path.size() - 1] + back)
				out.append(path)
		x += step
	paths = out
