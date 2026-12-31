extends Node
## Takes the fixed review pictures of the office.
## --guest=dale[,tessa] puts people at the glass, --wet=0.5 makes them wet.
## --scene=res://scenes/web/office_web.scn takes them of the browser version.
## xvfb-run godot --path . res://tools/capture.tscn --fixed-fps 12 -- --out=DIR [--shots=desk,keys] [--frames=30] [--size=1920x1080]

## The angles used in every review round. The others are for checking details.
const REVIEW: PackedStringArray = ["desk", "guest", "counter", "monitor", "window", "keys", "hero"]
const SHOTS: Dictionary[String, Array] = {
	"desk": [Vector3(0.10, 1.64, 1.35), Vector3(-0.22, 1.40, -3.0)],
	"guest": [Vector3(0.30, 1.62, -1.95), Vector3(-0.12, 1.28, 1.0)],
	"counter": [Vector3(0.42, 1.58, 0.98), Vector3(0.38, 1.02, 0.20)],
	"monitor": [Vector3(-0.72, 1.52, 1.12), Vector3(-1.42, 1.27, 0.27)],
	"window": [Vector3(-0.25, 1.60, -1.85), Vector3(-0.95, 1.42, -4.2)],
	"hero": [Vector3(1.45, 1.66, 2.15), Vector3(-0.75, 1.22, -1.3)],
	"board": [Vector3(1.25, 1.58, 1.0), Vector3(2.1, 1.45, 0.88)],
	"sign": [Vector3(-2.2, 1.7, -7.5), Vector3(-3.2, 2.4, -14.2)],
	"outside": [Vector3(-0.2, 1.64, -3.6), Vector3(-3.0, 2.2, -14.0)],
	"lot": [Vector3(-7.0, 2.2, -7.5), Vector3(2.0, 1.2, -9.0)],
	"facade": [Vector3(-1.5, 1.7, -10.5), Vector3(0.2, 1.5, -3.0)],
	# with a guest at the glass (--guest=dale)
	"glass": [Vector3(0.12, 1.62, 0.86), Vector3(0.12, 1.50, -0.45)],
	"close": [Vector3(0.24, 1.60, 0.42), Vector3(0.15, 1.55, -0.45)],
	"beside": [Vector3(-1.55, 1.60, -1.35), Vector3(-0.02, 1.35, -0.45)],
	"keys": [Vector3(-0.55, 1.60, 1.75), Vector3(2.1, 1.42, 1.22)],
}
## Behind the office. "room" and "roomback" are inside room 1 with its door open.
const HALL_SHOTS: Dictionary[String, Array] = {
	"passage": [Vector3(2.75, 1.64, 1.55), Vector3(3.25, 1.35, 5.2)],
	"breaker": [Vector3(2.60, 1.62, 1.95), Vector3(3.7, 1.42, 2.75)],
	"closet": [Vector3(3.0, 1.62, 2.55), Vector3(3.0, 1.10, 0.0)],
	"corner": [Vector3(3.05, 1.64, 3.55), Vector3(6.5, 1.35, 4.75)],
	"hall": [Vector3(2.75, 1.64, 4.75), Vector3(15.0, 1.35, 4.62)],
	"halfway": [Vector3(8.0, 1.64, 4.55), Vector3(15.4, 1.45, 4.70)],
	"back": [Vector3(14.6, 1.64, 4.70), Vector3(3.0, 1.30, 4.60)],
	"number": [Vector3(5.15, 1.62, 5.0), Vector3(4.69, 1.42, 3.9)],
	"room": [Vector3(4.55, 1.62, 3.35), Vector3(6.4, 0.85, -0.6)],
	"roomback": [Vector3(6.2, 1.62, -1.5), Vector3(4.6, 1.05, 3.4)],
}


func _ready() -> void:
	var out: String = "/tmp"
	var frames: int = 30
	var guests: PackedStringArray = []
	var wet: float = 0.0
	var scene: String = "res://scenes/office/office.tscn"
	var size := Vector2i(1920, 1080)
	var wanted: PackedStringArray = REVIEW
	for arg: String in OS.get_cmdline_user_args():
		var value: String = arg.get_slice("=", 1)
		if arg.begins_with("--out="):
			out = value
		elif arg.begins_with("--scene="):
			scene = value
		elif arg.begins_with("--guest="):
			guests = value.split(",")
		elif arg.begins_with("--wet="):
			wet = float(value)
		elif arg.begins_with("--frames="):
			frames = int(value)
		elif arg.begins_with("--shots="):
			wanted = value.split(",")
		elif arg.begins_with("--size="):
			size = Vector2i(int(value.get_slice("x", 0)), int(value.get_slice("x", 1)))
	# start up at a tiny size: baking and shader compiling don't need the pixels
	get_window().size = Vector2i(320, 180)
	var office := (load(scene) as PackedScene).instantiate() as Office
	(office.get_node("Player") as Player).controllable = false
	add_child(office)
	var hall: Hall = null
	if Array(wanted).any(func(shot: String) -> bool: return HALL_SHOTS.has(shot)):
		hall = (load("res://scenes/motel/hall.tscn") as PackedScene).instantiate() as Hall
		add_child(hall)
	await office.light_ready
	if hall != null:
		hall.bake_light()
		var zones := Zones.new()
		zones.office = office
		zones.hall = hall
		add_child(zones)
	var people: Array[Person] = []
	for guest: String in guests:
		var person := Person.new()
		person.who = guest
		person.gloves = guest == "gordon"
		person.wetness = wet
		person.position = Person.AT_GLASS
		person.rotation.y = -0.06
		person.visible = people.is_empty()
		office.add_child(person)
		people.append(person)
	var player := office.get_node("Player") as Player
	player.process_mode = Node.PROCESS_MODE_DISABLED
	var eye := player.camera.attributes as CameraAttributesPractical
	# let the eye settle within the few frames we render
	eye.auto_exposure_speed = 12.0
	for person: Person in people:
		person.gaze = player.camera
	print("ready after %d s" % (Time.get_ticks_msec() / 1000))
	for i: int in 3:
		await RenderingServer.frame_post_draw
	print("warm after %d s" % (Time.get_ticks_msec() / 1000))
	get_window().size = size
	for shot: String in wanted:
		var pose: Array = HALL_SHOTS[shot] if HALL_SHOTS.has(shot) else SHOTS[shot]
		player.camera.global_position = pose[0]
		player.camera.look_at(pose[1] as Vector3)
		if hall != null:
			hall.closet.held_open = true
			hall.doors[2].glow = GuestDoor.Glow.LAMP
			hall.doors[5].glow = GuestDoor.Glow.TELEVISION
			hall.doors[1].swing.held_open = shot.begins_with("room")
		var started: int = Time.get_ticks_msec()
		for turn: int in maxi(people.size(), 1):
			for i: int in people.size():
				people[i].visible = i == turn
			for i: int in frames:
				await RenderingServer.frame_post_draw
			var suffix: String = "_" + people[turn].who if people.size() > 1 else ""
			get_window().get_texture().get_image().save_png("%s/%s%s.png" % [out, shot, suffix])
		print("%s: %d ms per frame" % [shot, (Time.get_ticks_msec() - started) / frames])
	get_tree().quit()
