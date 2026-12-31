extends Node
## Headless tests:  godot --headless --path . res://tests/run.tscn
## Exit code is the number of failed checks.

var _failed: int = 0
var _passed: int = 0


func check(ok: bool, what: String) -> void:
	if ok:
		_passed += 1
	else:
		_failed += 1
		printerr("FAILED: ", what)


class TappedCard extends Timecard:
	var taps: int = 0

	func tap() -> bool:
		taps += 1
		return true


func _ready() -> void:
	_test_tuning()
	_test_quality()
	_test_meshes()
	_test_camera()
	TestNight.new(check).run()
	await _test_people()
	await _test_office()
	print("%d passed, %d failed" % [_passed, _failed])
	get_tree().quit(_failed)


func _test_tuning() -> void:
	check(Tuning.load_from(Tuning.PATH).is_empty(), "tuning.cfg has no unknown, missing or out-of-range values")
	var bad: String = "user://bad_tuning.cfg"
	var file := FileAccess.open(bad, FileAccess.WRITE)
	file.store_string("[camera]\nfov = 500.0\nnonsense = 1.0\n")
	file.close()
	var problems: String = "\n".join(Tuning.load_from(bad))
	check(problems.contains("camera/fov = 500"), "out-of-range value is reported")
	check(problems.contains("unknown key camera/nonsense"), "unknown key is reported")
	check(problems.contains("missing key rain/amount"), "missing key is reported")
	Tuning.reload()
	check(is_equal_approx(Tuning.num("camera/fov"), 58.0), "reload restores the real file")


func _test_quality() -> void:
	var keys: Array = (Quality.TABLE[Quality.Preset.HIGH] as Dictionary).keys()
	for p: String in Quality.Preset:
		var row: Dictionary = Quality.TABLE[Quality.Preset[p]]
		check(row.keys() == keys, "preset %s defines every setting" % p)


func _test_meshes() -> void:
	var box := BevelBoxMesh.new()
	box.size = Vector3(0.4, 0.2, 1.0)
	box.bevel = 0.01
	_solid(box, "bevel box", AABB(Vector3(-0.2, -0.1, -0.5), Vector3(0.4, 0.2, 1.0)))
	box.bevel = 0.0
	_solid(box, "sharp box", AABB(Vector3(-0.2, -0.1, -0.5), Vector3(0.4, 0.2, 1.0)))
	var tube := TubePathMesh.new()
	tube.paths = [PackedVector3Array([Vector3.ZERO, Vector3(0, 0.3, 0), Vector3(0.3, 0.3, 0)])]
	_solid(tube, "tube", AABB())
	var bell := LatheMesh.new()
	bell.profile = PackedVector2Array([Vector2(0.04, 0), Vector2(0.03, 0.03), Vector2(0, 0.04)])
	_solid(bell, "lathe", AABB())


## Triangles must face the same way as their normals, and nothing may be NaN.
func _solid(mesh: PrimitiveMesh, what: String, bounds: AABB) -> void:
	var a: Array = mesh.get_mesh_arrays()
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var flipped: int = 0
	var broken: int = 0
	for i: int in range(0, idx.size(), 3):
		# Godot's front faces wind clockwise
		var face: Vector3 = (v[idx[i + 2]] - v[idx[i]]).cross(v[idx[i + 1]] - v[idx[i]])
		if face.length() > 1e-9 and face.dot(n[idx[i]] + n[idx[i + 1]] + n[idx[i + 2]]) < 0.0:
			flipped += 1
	for i: int in v.size():
		if not v[i].is_finite() or not n[i].is_finite() or absf(n[i].length() - 1.0) > 0.01:
			broken += 1
	check(flipped == 0, "%s: %d triangles face inward" % [what, flipped])
	check(broken == 0, "%s: %d broken vertices" % [what, broken])
	if bounds.has_volume():
		check(mesh.get_aabb().is_equal_approx(bounds), "%s has its exact size" % what)


func _test_camera() -> void:
	var player := Player.new()
	var moving: float = 0.0
	for i: int in 200:
		var pose: Transform3D = player.hand_held(float(i) * 0.1, 0.0, 0.0)
		moving = maxf(moving, absf(pose.origin.y - Tuning.num("camera/eye_height")))
	check(moving > 0.0005 and moving < 0.02, "standing sway is present and small (%.4f m)" % moving)
	player.free()


func _test_office() -> void:
	var office := (load("res://scenes/office/office.tscn") as PackedScene).instantiate() as Office
	(office.get_node("Player") as Player).controllable = false
	add_child(office)
	for i: int in 30:
		await get_tree().physics_frame
	var player := office.get_node("Player") as Player
	check(absf(player.global_position.y) < 0.03, "player stands on the floor (y = %.3f)" % player.global_position.y)
	check(absf(player.camera.global_position.y - 1.64) < 0.05, "eyes are 1.64 m above the floor")
	await _test_walking(player)
	_test_browser_parts()
	_test_material_zeros()
	_test_touch(player)
	var empty: int = 0
	for node: Node in office.find_children("*", "", true, false):
		var pick := node as ModelPick
		if pick != null and pick.pieces.is_empty():
			empty += 1
			printerr("  nothing kept in ", office.get_path_to(pick))
	check(empty == 0, "every library model shows something")
	var room := AABB(Vector3(-2.1, 0, -3.0), Vector3(4.2, 2.6, 5.6)).grow(0.03)
	for path: String in ["Interior/OnCounter", "Interior/DeskSide", "Interior/Lobby"]:
		for node: Node in office.get_node(path).find_children("*", "MeshInstance3D", true, false):
			var mesh := node as MeshInstance3D
			var box: AABB = mesh.global_transform * mesh.get_aabb()
			check(room.encloses(box), "%s is inside the room (%s)" % [office.get_path_to(mesh), box])
	for piece: MeshInstance3D in (office.get_node("Interior/DeskSide/Clock") as ModelPick).pieces:
		if piece.name.contains("hours"):
			var points: float = WallClock._tip_angle(piece.mesh) - piece.rotation.z
			check(absf(angle_difference(points, (3.0 + 7.0 / 60.0) / 12.0 * TAU)) < 0.01, "wall clock shows 3:07 (%.2f h)" % (fposmod(points, TAU) / TAU * 12.0))
	office.queue_free()


## Holds real keys down and checks where the body ends up.
func _test_walking(player: Player) -> void:
	player.controllable = true
	var start: Vector3 = player.global_position
	await _hold(KEY_W, 120)
	check(start.z - player.global_position.z > 0.2, "W walks forward (%.2f m)" % (start.z - player.global_position.z))
	check(player.global_position.z > 0.70, "the counter stops the player (z = %.2f)" % player.global_position.z)
	await _hold(KEY_D, 150)
	check(player.global_position.x > 1.5 and player.global_position.x < 1.9, "D walks right, up to the wall (x = %.2f)" % player.global_position.x)
	await _hold(KEY_S, 180)
	check(player.global_position.z > 2.0 and player.global_position.z < 2.4, "S walks back, up to the wall (z = %.2f)" % player.global_position.z)
	await _hold(KEY_A, 240)
	check(player.global_position.x > -1.15 and player.global_position.x < -0.8, "the metal desk stops the player (x = %.2f)" % player.global_position.x)
	player.controllable = false


func _hold(key: Key, frames: int) -> void:
	for down: bool in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = key
		event.pressed = down
		Input.parse_input_event(event)
		for i: int in frames if down else 20:
			await get_tree().physics_frame


func _test_browser_parts() -> void:
	var low: float = Tuning.num("browser/scale_low")
	var high: float = Tuning.num("browser/scale_high")
	check(low < high, "browser resolution limits are the right way round")
	check(FramePacer.next_scale(0.7, 25.0, true) < 0.7, "a slow phone gets a lower resolution")
	check(is_equal_approx(FramePacer.next_scale(low, 10.0, true), low), "but never below the limit")
	check(FramePacer.next_scale(0.6, 60.0, true) > 0.6, "a fast phone gets a higher one")
	check(is_equal_approx(FramePacer.next_scale(0.6, 60.0, false), 0.6), "unless it already struggled")
	check(is_equal_approx(FramePacer.next_scale(0.6, 50.0, true), 0.6), "in between nothing changes")


func _test_touch(player: Player) -> void:
	var touch := TouchControls.new()
	touch.player = player
	add_child(touch)
	var size: Vector2 = get_viewport().get_visible_rect().size
	var press := InputEventScreenTouch.new()
	press.pressed = true
	press.position = size * Vector2(0.2, 0.6)
	touch._input(press)
	var drag := InputEventScreenDrag.new()
	drag.position = press.position - Vector2(0.0, size.y * 0.5)
	touch._input(drag)
	check(player.stick.is_equal_approx(Vector2(0.0, -1.0)), "dragging up on the left walks forward (%s)" % player.stick)
	var before: float = player._yaw
	var second := InputEventScreenTouch.new()
	second.index = 1
	second.pressed = true
	second.position = size * Vector2(0.8, 0.5)
	touch._input(second)
	var swipe := InputEventScreenDrag.new()
	swipe.index = 1
	swipe.position = second.position
	swipe.relative = Vector2(size.y * 0.1, 0.0)
	touch._input(swipe)
	check(player._yaw < before, "dragging on the right turns while walking")
	press.pressed = false
	touch._input(press)
	check(player.stick == Vector2.ZERO, "letting go stops")
	var card := TappedCard.new()
	player.timecard = card
	press.pressed = true
	touch._input(press)
	OS.delay_msec(int(TouchControls.TAP_SECONDS * 1000.0) + 60)
	press.pressed = false
	touch._input(press)
	check(card.taps == 1, "a tap counts even when one picture takes long")
	press.pressed = true
	touch._input(press)
	touch._down[0] = [press.position, Time.get_ticks_msec() - 1000, Engine.get_process_frames() - 30]
	press.pressed = false
	touch._input(press)
	check(card.taps == 1, "holding the finger down is no tap")
	player.timecard = null
	card.free()
	player.look(before, 0.0)
	touch.queue_free()


## An exported game forgets shader values that are exactly 0 and uses the
## shader's own default instead. Paint turned into bare metal that way.
func _test_material_zeros() -> void:
	var zero := RegEx.create_from_string("(?m)^shader_parameter/\\w+ = 0(\\.0)?$")
	var bad: PackedStringArray = []
	for file: String in DirAccess.get_files_at("res://materials"):
		if zero.search(FileAccess.get_file_as_string("res://materials/" + file)) != null:
			bad.append(file)
	check(bad.is_empty(), "no material uses an exact 0, write 0.001 instead (%s)" % ", ".join(bad))


## Everyone in the data can stand at the glass, breathe, blink and look.
func _test_people() -> void:
	var looks: Dictionary[StringName, GuestProfile] = {}
	for file: String in DirAccess.get_files_at("res://data/guests"):
		var guest := load("res://data/guests/" + file.trim_suffix(".remap")) as GuestProfile
		looks[guest.look] = guest
	for look: StringName in looks:
		var person := Person.new()
		person.who = look
		add_child(person)
		await get_tree().process_frame
		await get_tree().process_frame
		var eyes: float = person.eye_height()
		check(eyes > 1.45 and eyes < 1.85, "%s stands upright (eyes at %.2f m)" % [look, eyes])
		check(person.feet_height() > -0.03 and person.feet_height() < 0.15, "%s stands on the floor (ankles at %.2f m)" % [look, person.feet_height()])
		person.free()
	var dale := Person.new()
	dale.blink_length = 0.2
	add_child(dale)
	var target := Node3D.new()
	add_child(target)
	dale.gaze = target
	var shut: float = 0.0
	var last: float = 0.0
	for i: int in 700:
		dale._process(0.01)
		if dale.shape_value(&"EyeBlinkLeft") > 0.5:
			shut += 0.01
		last = maxf(last, dale.shape_value(&"EyeBlinkLeft"))
	check(last > 0.95 and shut > 0.05 and shut < 0.5, "eyes blink, briefly (%.2f s shut in 7 s)" % shut)
	target.global_position = Vector3(2.0, 1.6, 2.0)
	dale._process(0.01)
	check(dale.shape_value(&"EyeLookOutLeft") > 0.5 and dale.shape_value(&"EyeLookOutRight") < 0.01, "eyes follow something on their left")
	target.global_position = Vector3(-2.0, 1.6, 2.0)
	dale._process(0.01)
	check(dale.shape_value(&"EyeLookOutRight") > 0.5 and dale.shape_value(&"EyeLookOutLeft") < 0.01, "and on their right")
	dale.free()
	target.free()
