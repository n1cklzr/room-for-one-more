extends Node
## One camera path through the office, used two ways.
##
## Benchmark (on a real graphics card):
##   godot --path . res://tools/flythrough.tscn -- --benchmark
##   Prints average, 1% low and worst frame for each preset, and saves them to
##   benchmark.txt next to the project.
##
## Video:
##   godot --path . --write-movie out.avi --fixed-fps 24 res://tools/flythrough.tscn -- [--from=0] [--to=30]

## seconds, eye position, point looked at. A key with "cut" jumps instead of gliding.
const PATH: Array[Dictionary] = [
	{"t": 0.0, "eye": Vector3(0.10, 1.64, 1.42), "at": Vector3(-0.22, 1.42, -3.0)},
	{"t": 3.5, "eye": Vector3(0.06, 1.64, 1.18), "at": Vector3(-0.60, 1.45, -3.0)},
	{"t": 6.5, "eye": Vector3(-0.60, 1.58, 1.08), "at": Vector3(-1.42, 1.27, 0.27)},
	{"t": 9.0, "eye": Vector3(-0.62, 1.55, 1.05), "at": Vector3(-1.40, 1.26, 0.27)},
	{"t": 12.0, "eye": Vector3(0.30, 1.60, 1.02), "at": Vector3(0.45, 1.05, 0.22)},
	{"t": 15.0, "eye": Vector3(0.40, 1.62, 1.25), "at": Vector3(2.1, 1.48, 0.95)},
	{"t": 18.0, "eye": Vector3(0.20, 1.63, 1.45), "at": Vector3(2.1, 1.30, 1.90)},
	{"t": 18.01, "eye": Vector3(0.95, 1.62, -2.30), "at": Vector3(-0.10, 1.25, 1.0), "cut": true},
	{"t": 22.0, "eye": Vector3(0.30, 1.62, -1.75), "at": Vector3(-0.15, 1.28, 1.0)},
	{"t": 25.0, "eye": Vector3(-0.20, 1.62, -1.70), "at": Vector3(-1.6, 1.45, -3.2)},
	{"t": 30.0, "eye": Vector3(-0.45, 1.60, -2.25), "at": Vector3(-0.90, 1.55, -4.2)},
	# only the benchmark goes on into the hall
	{"t": 30.01, "eye": Vector3(3.0, 1.62, 1.9), "at": Vector3(3.0, 1.4, 4.6), "cut": true},
	{"t": 34.0, "eye": Vector3(3.0, 1.62, 4.66), "at": Vector3(6.0, 1.5, 4.66)},
	{"t": 40.0, "eye": Vector3(12.0, 1.62, 4.66), "at": Vector3(15.4, 1.5, 4.66)},
]

var _from: float = 0.0
var _to: float = 30.0


func _ready() -> void:
	var bench: bool = false
	for arg: String in OS.get_cmdline_user_args():
		if arg == "--benchmark":
			bench = true
			_to = 40.0
		elif arg.begins_with("--from="):
			_from = float(arg.get_slice("=", 1))
		elif arg.begins_with("--to="):
			_to = float(arg.get_slice("=", 1))
	var office := (load("res://scenes/office/office.tscn") as PackedScene).instantiate() as Office
	(office.get_node("Player") as Player).controllable = false
	add_child(office)
	await office.light_ready
	var player := office.get_node("Player") as Player
	player.process_mode = Node.PROCESS_MODE_DISABLED
	if bench:
		# the whole motel, with a guest at the glass, as in a real night
		var shift := Shift.new()
		shift.office = office
		shift.plan = load("res://data/nights/night_1.tres") as NightPlan
		add_child(shift)
		shift.bake_light()
		var guest := Person.new()
		guest.who = &"dale"
		office.add_child(guest)
		guest.position = Person.AT_GLASS
		await _benchmark(player)
	else:
		# hold the first pose until exposure and noise settle; cut these frames off
		var eye := player.camera.attributes as CameraAttributesPractical
		eye.auto_exposure_speed = 12.0
		for i: int in 16:
			pose(player.camera, player.hand_held(_from, 0.0, 0.0), _from)
			await get_tree().process_frame
		eye.auto_exposure_speed = Tuning.num("exposure/speed")
		print("video starts at frame %d" % Engine.get_process_frames())
		await _play(player, 1.0 / 24.0)
	# sounds need a moment to stop
	for child: Node in get_children():
		child.queue_free()
	for i: int in 5:
		OS.delay_msec(30)
		await get_tree().process_frame
	get_tree().quit()


## Moves the camera through the path. Returns every frame time in milliseconds.
func _play(player: Player, step: float) -> PackedFloat32Array:
	var times := PackedFloat32Array()
	var t: float = _from
	var last: int = Time.get_ticks_usec()
	while t <= _to:
		pose(player.camera, player.hand_held(t, 0.0, 0.0), t)
		await get_tree().process_frame
		var now: int = Time.get_ticks_usec()
		times.append(float(now - last) / 1000.0)
		t += step if step > 0.0 else float(now - last) / 1_000_000.0
		last = now
	return times


static func pose(camera: Camera3D, sway: Transform3D, t: float) -> void:
	var i: int = 0
	while i < PATH.size() - 2 and t >= float(str(PATH[i + 1]["t"])):
		i += 1
	var a: Dictionary = PATH[i]
	var b: Dictionary = PATH[i + 1]
	var k: float = 0.0
	if not b.has("cut"):
		k = smoothstep(0.0, 1.0, inverse_lerp(float(str(a["t"])), float(str(b["t"])), t))
	var eye: Vector3 = (a["eye"] as Vector3).lerp(b["eye"] as Vector3, k)
	var at: Vector3 = (a["at"] as Vector3).lerp(b["at"] as Vector3, k)
	camera.global_position = eye
	camera.look_at(at)
	camera.global_transform = camera.global_transform * Transform3D(sway.basis, Vector3(sway.origin.x, sway.origin.y - Tuning.num("camera/eye_height"), sway.origin.z))


func _benchmark(player: Player) -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var lines := PackedStringArray(["%s, %s" % [RenderingServer.get_video_adapter_name(), get_window().size]])
	for p: String in Quality.Preset:
		if p == "BROWSER":
			continue
		Quality.set_preset(Quality.Preset[p] as Quality.Preset)
		# one unmeasured pass, so shader compiling doesn't count
		await _play(player, 0.25)
		var times: PackedFloat32Array = await _play(player, 0.0)
		times.sort()
		var total: float = 0.0
		for ms: float in times:
			total += ms
		var low: float = times[int(float(times.size()) * 0.99)]
		lines.append("%-7s average %5.1f fps   1%% low %5.1f fps   worst frame %5.1f ms" % [p, 1000.0 * times.size() / total, 1000.0 / low, times[times.size() - 1]])
		print(lines[lines.size() - 1])
	lines.append("graphics memory %d MB" % (RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576))
	var file := FileAccess.open("res://benchmark.txt", FileAccess.WRITE)
	file.store_string("\n".join(lines) + "\n")
