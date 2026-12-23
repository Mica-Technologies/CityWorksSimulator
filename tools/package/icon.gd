extends SceneTree
## Draws the installers' icons from the game's: godot --headless --path game -s ../tools/package/icon.gd


func _init() -> void:
	var svg := FileAccess.get_file_as_string("res://icon.svg")
	# The smallest ones have a plainer drawing, or they turn to mush.
	var small := FileAccess.get_file_as_string(ProjectSettings.globalize_path("res://").path_join("../tools/package/icon-small.svg").simplify_path())
	var to := ProjectSettings.globalize_path("res://").path_join("../tools/package").simplify_path()
	var pngs: Array[PackedByteArray] = []
	var sizes := [16, 24, 32, 48, 64, 128, 256, 512]
	for s: int in sizes:
		var i := Image.new()
		i.load_svg_from_string(small if s <= 24 else svg, s / 512.0)
		pngs.append(i.save_png_to_buffer())
	FileAccess.open(to.path_join("icon.png"), FileAccess.WRITE).store_buffer(pngs[7])
	# An .ico is a list of pictures: here each one is a PNG.
	var f := FileAccess.open(to.path_join("icon.ico"), FileAccess.WRITE)
	f.store_16(0)
	f.store_16(1)
	f.store_16(7)
	var at := 6 + 7 * 16
	for k in 7:
		f.store_8(sizes[k] % 256)
		f.store_8(sizes[k] % 256)
		f.store_16(0)
		f.store_16(1)
		f.store_16(32)
		f.store_32(pngs[k].size())
		f.store_32(at)
		at += pngs[k].size()
	for k in 7:
		f.store_buffer(pngs[k])
	quit()
