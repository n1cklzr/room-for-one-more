extends Node
## Every tuning number in the game. Reads config/tuning.cfg and reloads on demand.

signal reloaded

const PATH: String = "res://config/tuning.cfg"

## Every key the game expects, with its allowed range. Tests compare this with the file.
const SCHEMA: Dictionary[String, Vector2] = {
	"camera/eye_height": Vector2(1.0, 2.0), "camera/fov": Vector2(40, 100), "camera/fov_min": Vector2(40, 100),
	"camera/fov_max": Vector2(40, 100), "camera/mouse_sensitivity": Vector2(0.0001, 0.02),
	"camera/sway_degrees": Vector2(0, 3), "camera/sway_metres": Vector2(0, 0.05), "camera/sway_speed": Vector2(0, 5),
	"camera/breath_metres": Vector2(0, 0.05), "camera/breath_per_minute": Vector2(4, 40), "camera/sway_amount": Vector2(0, 1),
	"night/length": Vector2(1, 60), "money/room_price": Vector2(1, 500), "money/towels": Vector2(0, 50),
	"player/walk_speed": Vector2(0.5, 5), "player/acceleration": Vector2(1, 30), "player/step_bob": Vector2(0, 0.1),
	"player/step_length": Vector2(0.3, 1.5),
	"exposure/sensitivity_min": Vector2(0, 5000), "exposure/sensitivity_max": Vector2(10, 20000),
	"exposure/scale": Vector2(0.05, 2), "exposure/speed": Vector2(0.01, 50),
	"browser/exposure": Vector2(0.05, 20), "browser/cctv_exposure": Vector2(0.01, 50), "browser/scale_low": Vector2(0.2, 1),
	"browser/scale_high": Vector2(0.2, 1), "browser/touch_turn": Vector2(0.2, 10),
	"film/grain": Vector2(0, 0.5), "film/grain_dark_boost": Vector2(0, 5), "film/vignette": Vector2(0, 1), "film/softness": Vector2(0, 1),
	"light/fluorescent": Vector2(0, 100), "light/desk_lamp": Vector2(0, 100), "light/neon_red": Vector2(0, 100), "light/window_glow": Vector2(0, 20),
	"light/neon_white": Vector2(0, 100), "light/sodium": Vector2(0, 200), "light/monitor": Vector2(0, 20), "light/reading": Vector2(0, 5),
	"light/gi_energy": Vector2(0, 4), "light/fog_density": Vector2(0, 0.2),
	"flicker/dips_per_minute": Vector2(0, 120), "flicker/dip_seconds": Vector2(0.02, 5), "flicker/dip_level": Vector2(0, 1),
	"flicker/safe_mode": Vector2(0, 1),
	"cctv/width": Vector2(64, 1920), "cctv/height": Vector2(48, 1080), "cctv/frames_per_second": Vector2(1, 60),
	"cctv/noise": Vector2(0, 1), "cctv/block": Vector2(1, 32), "cctv/smear": Vector2(0, 1),
	"rain/amount": Vector2(0, 1), "rain/fall_speed": Vector2(1, 20), "rain/wind": Vector2(-10, 10),
}

var _values: Dictionary[String, float] = {}


func _enter_tree() -> void:
	reload()


func reload() -> void:
	var problems: PackedStringArray = load_from(PATH)
	for p: String in problems:
		push_error("tuning.cfg: " + p)
	reloaded.emit()


## Loads a file and returns everything wrong with it.
func load_from(path: String) -> PackedStringArray:
	var problems := PackedStringArray()
	var file := ConfigFile.new()
	var err: Error = file.load(path)
	if err != OK:
		problems.append("cannot read %s: %s" % [path, error_string(err)])
		return problems
	for section: String in file.get_sections():
		for key: String in file.get_section_keys(section):
			var id: String = section + "/" + key
			if not SCHEMA.has(id):
				problems.append("unknown key " + id)
				continue
			var v: float = float(file.get_value(section, key))
			var allowed: Vector2 = SCHEMA[id]
			if v < allowed.x or v > allowed.y:
				problems.append("%s = %s is outside %s to %s" % [id, v, allowed.x, allowed.y])
			_values[id] = v
	for id: String in SCHEMA:
		if not file.has_section_key(id.get_slice("/", 0), id.get_slice("/", 1)):
			problems.append("missing key " + id)
	return problems


func num(id: String) -> float:
	assert(_values.has(id), "No tuning value " + id)
	return _values[id]


func flag(id: String) -> bool:
	return num(id) > 0.5
