class_name Paper
extends Node3D
## A card or sheet you can pick up. Its page is drawn once with ordinary 2D
## drawing and then kept as a texture, so it stays sharp when held close.

enum Kind { ID_CARD, REGISTRATION, TIMECARD }

## Render layer for the little light that helps with reading.
const LAYER: int = 1 << 4
const FORM: Texture2D = preload("res://assets/generated/registration_card.png")
const PHOTOS: String = "res://assets/generated/id/%s.jpg"
const SIZES: Dictionary[Kind, Vector2] = { Kind.ID_CARD: Vector2(0.0856, 0.054), Kind.REGISTRATION: Vector2(0.152, 0.095), Kind.TIMECARD: Vector2(0.086, 0.178) }
const PIXELS: Dictionary[Kind, Vector2i] = { Kind.ID_CARD: Vector2i(1024, 646), Kind.REGISTRATION: Vector2i(1024, 640), Kind.TIMECARD: Vector2i(660, 1366) }

var kind: Kind
var guest: GuestProfile
## What is written by hand on a timecard.
var written: String = "":
	set(value):
		written = value
		if is_inside_tree() and DisplayServer.get_name() != "headless":
			_draw_page()
var _drawing: int = 0
var _material := StandardMaterial3D.new()


static func of(what: Kind, whose: GuestProfile) -> Paper:
	var paper := Paper.new()
	paper.kind = what
	paper.guest = whose
	return paper


func _ready() -> void:
	var sheet := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = SIZES[kind]
	sheet.mesh = quad
	sheet.gi_mode = GeometryInstance3D.GI_MODE_DYNAMIC
	sheet.layers |= LAYER
	_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_material.roughness = 0.38 if kind == Kind.ID_CARD else 0.85
	_material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_material.albedo_color = Color(0.90, 0.89, 0.86)
	sheet.material_override = _material
	add_child(sheet)
	if DisplayServer.get_name() != "headless":
		_draw_page()


func _draw_page() -> void:
	_drawing += 1
	var turn: int = _drawing
	var view := SubViewport.new()
	view.size = PIXELS[kind]
	view.disable_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	if not Quality.in_browser():
		view.msaa_2d = Viewport.MSAA_4X
	var page := Page.new()
	page.paper = self
	view.add_child(page)
	add_child(view)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var image: Image = view.get_texture().get_image()
	view.queue_free()
	# typed faster than drawn: only the newest page counts
	if turn != _drawing:
		return
	image.generate_mipmaps()
	_material.albedo_color = Color.WHITE
	_material.albedo_texture = ImageTexture.create_from_image(image)


class Page extends Node2D:
	## Held here because drawing only borrows it until the frame is finished.
	var _photo: Texture2D
	const SANS: Font = preload("res://assets/fonts/DejaVuSans.ttf")
	const BOLD: Font = preload("res://assets/fonts/DejaVuSans-Bold.ttf")
	const MONO: Font = preload("res://assets/fonts/DejaVuSansMono-Bold.ttf")
	var paper: Paper


	func _draw() -> void:
		match paper.kind:
			Kind.ID_CARD: _id_card(paper.guest)
			Kind.REGISTRATION: _registration(paper.guest)
			Kind.TIMECARD: _timecard(paper.written)


	func _timecard(who: String) -> void:
		draw_rect(Rect2(0, 0, 660, 1366), Color(0.95, 0.91, 0.78))
		var ink := Color(0.20, 0.32, 0.27)
		draw_string(BOLD, Vector2(0, 92), "TIME CARD", HORIZONTAL_ALIGNMENT_CENTER, 660, 58, ink)
		draw_string(SANS, Vector2(44, 172), "NAME", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, ink)
		draw_line(Vector2(44, 252), Vector2(616, 252), ink, 3.0)
		draw_string(SANS, Vector2(44, 300), "POSITION", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, ink)
		draw_string(MONO, Vector2(200, 302), "NIGHT DESK", HORIZONTAL_ALIGNMENT_LEFT, -1, 34, Color(0.13, 0.13, 0.17))
		draw_string(SANS, Vector2(44, 350), "WEEK OF", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, ink)
		draw_string(MONO, Vector2(200, 352), "NOV 23", HORIZONTAL_ALIGNMENT_LEFT, -1, 34, Color(0.13, 0.13, 0.17))
		for i: int in 3:
			draw_string(BOLD, Vector2([60, 236, 440][i], 420), ["DAY", "IN", "OUT"][i], HORIZONTAL_ALIGNMENT_LEFT, -1, 28, ink)
		for row: int in 8:
			var y: float = 440.0 + row * 108.0
			draw_line(Vector2(44, y), Vector2(616, y), ink, 2.0)
			if row < 7:
				draw_string(SANS, Vector2(60, y + 68), ["SUN", "MON", "TUE", "WED", "THU", "FRI", "SAT"][row], HORIZONTAL_ALIGNMENT_LEFT, -1, 32, ink)
		for x: int in [44, 212, 416, 616]:
			draw_line(Vector2(x, 440), Vector2(x, 1196), ink, 2.0)
		# the clock already stamped tonight, a little crooked
		draw_set_transform(Vector2(226, 512), -0.03)
		draw_string(MONO, Vector2.ZERO, "10:57 PM", HORIZONTAL_ALIGNMENT_LEFT, -1, 36, Color(0.34, 0.12, 0.34, 0.9))
		draw_set_transform(Vector2.ZERO)
		draw_string(SANS, Vector2(0, 1290), "LOST CARDS ARE NOT REPLACED", HORIZONTAL_ALIGNMENT_CENTER, 660, 25, ink)
		if who != "":
			Handwriting.new("night clerk").print_line(self, who, Vector2(140, 236), 52.0, 460.0)


	func _id_card(g: GuestProfile) -> void:
		draw_rect(Rect2(0, 0, 1024, 646), Color(0.79, 0.84, 0.83))
		# fine wavy lines, like every card that shouldn't be copied
		for i: int in 40:
			var wave := PackedVector2Array()
			for x: int in range(0, 1040, 16):
				wave.append(Vector2(x, i * 17.0 + sin(x * 0.012 + i * 0.35) * 14.0))
			draw_polyline(wave, Color(0.60, 0.72, 0.74, 0.55), 2.0, true)
		draw_rect(Rect2(0, 0, 1024, 104), Color(0.13, 0.25, 0.36))
		draw_string(BOLD, Vector2(36, 72), "ALDEN", HORIZONTAL_ALIGNMENT_LEFT, -1, 62, Color(0.93, 0.92, 0.86))
		draw_string(SANS, Vector2(300, 66), "DRIVER LICENSE", HORIZONTAL_ALIGNMENT_LEFT, -1, 44, Color(0.93, 0.92, 0.86))
		draw_string(SANS, Vector2(846, 66), "CLASS C", HORIZONTAL_ALIGNMENT_LEFT, -1, 32, Color(0.93, 0.92, 0.86))
		var photo: String = PHOTOS % g.look
		if ResourceLoader.exists(photo):
			_photo = load(photo) as Texture2D
			draw_texture_rect(_photo, Rect2(36, 136, 296, 380), false)
		draw_rect(Rect2(36, 136, 296, 380), Color(0.2, 0.25, 0.28), false, 3.0)
		var fields: Array[Array] = [["NAME", g.id_name], ["ADDRESS", g.id_address.get_slice(",", 0).to_upper()], ["", g.id_address.get_slice(",", 1).strip_edges().to_upper()],
			["BORN", g.born], ["EXPIRES", g.expires], ["LICENSE NO.", g.id_number]]
		var y: float = 158.0
		for i: int in fields.size():
			if fields[i][0] != "":
				draw_string(SANS, Vector2(366, y), String(fields[i][0]), HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(0.20, 0.34, 0.42))
				y += 38.0
			draw_string(MONO, Vector2(366, y), String(fields[i][1]), HORIZONTAL_ALIGNMENT_LEFT, 640, 38, Color(0.09, 0.10, 0.12))
			y += 41.0 if i == 1 else 40.0
		var pen := Handwriting.new(g.full_name)
		pen.ink = Color(0.08, 0.08, 0.10, 0.9)
		if g.signature != "":
			pen.sign_name(self, g.signature, Vector2(60, 600), 46.0)
		draw_line(Vector2(36, 616), Vector2(560, 616), Color(0.2, 0.25, 0.28), 2.0)
		_wear(g, 1024, 646, 0.5)


	func _registration(g: GuestProfile) -> void:
		draw_texture_rect(Paper.FORM, Rect2(0, 0, 1024, 640), false)
		var pen := Handwriting.new(g.full_name)
		var street: String = g.card_address.get_slice(",", 0)
		var town: String = g.card_address.get_slice(",", 1).strip_edges() if g.card_address.contains(",") else ""
		for field: Array in [[g.card_name, 210, 164, 760], [street, 210, 246, 760], [town, 130, 328, 410], ["ALDEN" if town != "" else "", 680, 328, 290],
				[g.card_car, 170, 410, 300], [g.plate, 640, 410, 330]]:
			pen.print_line(self, String(field[0]), Vector2(field[1], field[2]), 36.0, field[3])
		if g.signature != "":
			pen.sign_name(self, g.signature, Vector2(200, 574), 42.0)


	## Scratches from years in a wallet.
	func _wear(g: GuestProfile, w: float, h: float, amount: float) -> void:
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(g.id_number)
		for i: int in 70:
			var from := Vector2(rng.randf() * w, rng.randf() * h)
			var way := Vector2.from_angle(rng.randf_range(-0.5, 0.5)) * rng.randf_range(20.0, 160.0)
			draw_line(from, from + way, Color(1, 1, 1, rng.randf_range(0.05, 0.22) * amount), rng.randf_range(1.0, 2.2), true)
