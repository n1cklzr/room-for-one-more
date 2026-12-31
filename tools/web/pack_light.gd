extends SceneTree
## Part of the browser build: packs the baked light small enough for a phone.
## godot --path COPY -s tools/web/pack_light.gd
## (needs a screen: without one Godot forgets what is in a texture)
##
## Godot would ship these pictures uncompressed. This drops the last bits of
## every brightness (less than half a percent, nobody can see that) and stores
## the rest as one compressed resource next to the scene.

const FOLDER: String = "res://scenes/web/"
const DROPPED: int = 4
## People stand in light points instead of painted light. In this renderer those
## come out about three times brighter than the walls behind them.
const PEOPLE: float = 0.33


func _init() -> void:
	for id: String in ["office_web", "hall_web"]:
		var layout := ConfigFile.new()
		layout.load(FOLDER + id + ".exr.import")
		var across: int = layout.get_value("params", "slices/horizontal", 1)
		var down: int = layout.get_value("params", "slices/vertical", 1)
		var image: Image = rounded(Image.load_from_file(ProjectSettings.globalize_path(FOLDER + id + ".exr")))
		var tile := Vector2i(image.get_width() / across, image.get_height() / down)
		var slices: Array[Image] = []
		for y: int in down:
			for x: int in across:
				slices.append(image.get_region(Rect2i(Vector2i(x, y) * tile, tile)))
		var light := Texture2DArray.new()
		light.create_from_images(slices)
		var path: String = FOLDER + id + "_light.res"
		ResourceSaver.save(light, path, ResourceSaver.FLAG_COMPRESS)
		light.take_over_path(path)
		var data := load(FOLDER + id + ".lmbake") as LightmapGIData
		var pictures: Array[TextureLayered] = [light]
		data.lightmap_textures = pictures
		var points: Dictionary = data.get("probe_data")
		var brightness: PackedColorArray = points["sh"]
		for i: int in brightness.size():
			brightness[i] *= PEOPLE
		points["sh"] = brightness
		data.set("probe_data", points)
		# this drops the id the scene knows the file by, so stage.py lists it for the export
		var failed: int = ResourceSaver.save(data, FOLDER + id + ".lmbake")
		var megabytes: float = FileAccess.get_file_as_bytes(path).size() / 1e6
		if failed != OK or megabytes < 0.5:
			push_error("%s: the packed light is empty" % id)
		print("%s: %d slices of %s, %.1f MB" % [id, slices.size(), tile, megabytes])
	quit()


## Works on two 16 bit numbers at a time.
static func rounded(image: Image) -> Image:
	image.convert(Image.FORMAT_RGBH)
	var pairs: PackedInt32Array = image.get_data().to_int32_array()
	var one: int = (1 << DROPPED) - 1
	var mask: int = ~(one << 16 | one)
	var half: int = 1 << (DROPPED - 1)
	half = half << 16 | half
	for i: int in pairs.size():
		pairs[i] = (pairs[i] + half) & mask
	return Image.create_from_data(image.get_width(), image.get_height(), false, Image.FORMAT_RGBH, pairs.to_byte_array())
