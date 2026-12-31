extends Node
## Takes the photo for everybody's driver license: straight on, hard flash,
## plain blue wall, small and slightly washed out.
## xvfb-run godot --path . res://tools/people/id_photo.tscn -- [--only=dale]

const OUT: String = "res://assets/generated/id/"
const SIZE := Vector2i(296, 380)


func _ready() -> void:
	var view := SubViewport.new()
	view.size = SIZE * 2
	view.own_world_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	view.msaa_3d = Viewport.MSAA_4X
	add_child(view)
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_COLOR
	world.environment.background_color = Color(0.42, 0.52, 0.60)
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color(0.80, 0.86, 1.0)
	world.environment.ambient_light_energy = 0.45
	world.environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	view.add_child(world)
	var flash := SpotLight3D.new()
	flash.light_energy = 4.6
	flash.spot_range = 5.0
	flash.spot_angle = 40.0
	flash.shadow_enabled = true
	view.add_child(flash)
	var camera := Camera3D.new()
	camera.fov = 17.0
	view.add_child(camera)
	camera.current = true
	for look: String in DirAccess.get_directories_at("res://assets/rocketbox"):
		if look == "motion":
			continue
		var person := Person.new()
		person.who = look
		person.motion = &"m_idle_neutral_01"
		person.blink_length = 0.01
		view.add_child(person)
		person.gaze = camera
		await get_tree().process_frame
		var eyes: float = person.eye_height()
		camera.position = Vector3(0.0, eyes - 0.045, 1.5)
		flash.position = Vector3(0.05, eyes + 0.16, 1.5)
		flash.look_at(Vector3(0.0, eyes, 0.0))
		for i: int in 14:
			await RenderingServer.frame_post_draw
		var image: Image = view.get_texture().get_image()
		image.resize(SIZE.x, SIZE.y, Image.INTERPOLATE_LANCZOS)
		image.adjust_bcs(1.0, 1.0, 0.92)
		image.save_jpg(ProjectSettings.globalize_path(OUT + look + ".jpg"), 0.88)
		person.free()
		print(look)
	get_tree().quit()
