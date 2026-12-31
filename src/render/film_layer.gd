class_name FilmLayer
extends CanvasLayer
## Sensor grain and lens softness over the finished picture.

@export var target: ColorRect
var _frame: int = 0


func _ready() -> void:
	Tuning.reloaded.connect(_apply)
	_apply()


func _apply() -> void:
	var mat := target.material as ShaderMaterial
	mat.set_shader_parameter("grain", Tuning.num("film/grain"))
	mat.set_shader_parameter("dark_boost", Tuning.num("film/grain_dark_boost"))
	mat.set_shader_parameter("vignette", Tuning.num("film/vignette"))
	mat.set_shader_parameter("softness", Tuning.num("film/softness"))


func _process(_delta: float) -> void:
	_frame += 1
	(target.material as ShaderMaterial).set_shader_parameter("seed", fposmod(float(_frame) * 0.7548, 1.0))
