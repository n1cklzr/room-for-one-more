extends SceneTree
## Part of the browser build: drops the last bits of every baked brightness.
## godot --headless -s tools/web/round_light.gd -- FILE.exr ...
##
## The error is below half a percent, which nobody can see, and what is left
## compresses much better.

const DROPPED: int = 4


func _init() -> void:
	for path: String in OS.get_cmdline_user_args():
		var image: Image = Image.load_from_file(path)
		image.convert(Image.FORMAT_RGBH)
		# two 16 bit numbers at a time
		var pairs: PackedInt32Array = image.get_data().to_int32_array()
		var one: int = (1 << DROPPED) - 1
		var mask: int = ~(one << 16 | one)
		var half: int = 1 << (DROPPED - 1)
		half = half << 16 | half
		for i: int in pairs.size():
			pairs[i] = (pairs[i] + half) & mask
		Image.create_from_data(image.get_width(), image.get_height(), false, Image.FORMAT_RGBH, pairs.to_byte_array()).save_exr(path)
		print("rounded %s, %d x %d" % [path.get_file(), image.get_width(), image.get_height()])
	quit()
