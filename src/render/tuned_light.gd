class_name TunedLight
extends Node
## Drives its parent light from tuning.cfg, together with the visible tubes or
## bulbs that make it, so a lamp and its glow can never disagree.

@export var key: String = "light/fluorescent"
## Extra multiplier for this one lamp.
@export var share: float = 1.0
@export var dying: bool = false
## Anything with an instance shader parameter "level".
@export var glowing: Array[NodePath] = []

var _level: float = 1.0
var _dip_left: float = 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = hash(get_path())
	Tuning.reloaded.connect(_apply)
	_apply()
	# library models fill in their pieces in their own _ready, maybe after this
	_apply.call_deferred()
	set_process(dying)


func set_level(value: float) -> void:
	_level = value
	_apply()


func _apply() -> void:
	(get_parent() as Light3D).light_energy = Tuning.num(key) * share * _level
	for path: NodePath in glowing:
		var node: Node = get_node(path)
		if node is GeometryInstance3D:
			(node as GeometryInstance3D).set_instance_shader_parameter("level", _level)
		for piece: Node in node.find_children("*", "MeshInstance3D", true, false):
			(piece as MeshInstance3D).set_instance_shader_parameter("level", _level)


func _process(delta: float) -> void:
	var low: float = Tuning.num("flicker/dip_level")
	if Tuning.flag("flicker/safe_mode"):
		set_level(lerpf(low, 1.0, 0.75 + 0.25 * sin(Time.get_ticks_msec() * 0.0004)))
		return
	if _dip_left > 0.0:
		_dip_left -= delta
		# a failing tube stutters while it tries to restart
		set_level(low if _rng.randf() < 0.55 else _rng.randf_range(low, 1.1))
		if _dip_left <= 0.0:
			set_level(1.0)
	elif _rng.randf() < Tuning.num("flicker/dips_per_minute") / 60.0 * delta:
		_dip_left = Tuning.num("flicker/dip_seconds") * _rng.randf_range(0.4, 1.8)
	else:
		set_level(1.0 - 0.03 * _rng.randf())
