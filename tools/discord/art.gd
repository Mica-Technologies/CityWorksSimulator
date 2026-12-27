extends SceneTree
## Draws the pictures that Discord shows beside the game, for docs/discord/art. They go into the developer portal by hand.
##   godot --headless --path game -s ../tools/discord/art.gd
## `-- --sheet=<file.png>` puts them all on one page instead, the roles as small and as round as Discord shows them.

const SIZE := 1024
const INK := "#ffffff"
## What each role stands on: dark enough for white lines, and apart from its neighbours. The lines are the game's own icons.
const LOOKS := {
	"signal": ["signal", "#1f7a45"], "fire": ["alarm", "#b3361f"], "power": ["bolt", "#a86a00"], "water": ["drop", "#1c6fb5"], "paving": ["road", "#4b535d"],
	"sanitation": ["cart", "#4d7a1f"], "bus": ["bus", "#0f7f86"], "road": ["cone", "#c4560d"], "snow": ["snow", "#3a7ca5"], "tow": ["hook", "#8a6414"],
	"radio": ["antenna", "#6a48a8"], "cell": ["cell", "#a83b78"], "dispatch": ["sound", "#3d4fa3"], "engine": ["flame", "#c4262e"], "medic": ["medic", "#0d7a63"],
	"police": ["shield", "#27457f"], "zone": ["paddle", "#b8500a"], "metro": ["train", "#5b3f8f"],
	"parking": ["parking", "#2a5fc0"], "sweep": ["broom", "#2f7f5f"],
}
const BROOM := '<path d="M19.500 3 11 11.500M8.500 9.500l6 6M7.300 10.700C6.500 14 5 16 3 17.500l5 3.500c3-1 5.200-2.700 6.300-5M7 19l2-3.500"/>'


func _init() -> void:
	_draw.call_deferred()


func _draw() -> void:
	var icons: Dictionary = load("res://scripts/ui/ui.gd").ICONS
	var roles: Dictionary = load("res://scripts/core/discord.gd").ROLES
	var to := ProjectSettings.globalize_path("res://").path_join("../docs/discord/art").simplify_path()
	var sheet := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--sheet="):
			sheet = a.trim_prefix("--sheet=")
	var all := {}
	# The game's own icon to the very edge: Discord rounds the corners itself.
	var mark := FileAccess.get_file_as_string("res://icon.svg")
	mark = mark.replace('rx="112" ', "")
	mark = RegEx.create_from_string('<rect x="7"[^>]*/>').sub(mark, "")
	all.logo = _picture(mark, 512)
	for t: String in roles:
		var look: Array = LOOKS[t]
		# Inside the circle that Discord cuts out of the square.
		all[roles[t][0]] = _picture('<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><rect width="24" height="24" fill="%s"/><g transform="translate(3.36 3.36) scale(0.72)" fill="none" stroke="%s" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round">%s</g></svg>' % [look[1], INK, icons.get(look[0], BROOM).replace("#fff\"", INK + "\"")], 24)
	if sheet != "":
		_sheet(all).save_png(sheet)
	else:
		DirAccess.make_dir_recursive_absolute(to)
		for k: String in all:
			all[k].save_png(to.path_join(k + ".png"))
		print("%d pictures in docs/discord/art" % all.size())
	quit()


func _picture(svg: String, across: int) -> Image:
	var img := Image.new()
	img.load_svg_from_string(svg, float(SIZE) / across)
	img.convert(Image.FORMAT_RGB8)
	return img


func _sheet(all: Dictionary) -> Image:
	var out := Image.create_empty(1000, 620, false, Image.FORMAT_RGBA8)
	out.fill(Color("313338"))
	var i := 0
	for k: String in all:
		for d: Array in [[96, 0], [32, 104]]:
			var p := (all[k] as Image).duplicate() as Image
			p.convert(Image.FORMAT_RGBA8)
			p.resize(d[0], d[0], Image.INTERPOLATE_LANCZOS)
			if k != "logo":
				for x: int in d[0]:
					for y: int in d[0]:
						if Vector2(x + 0.5, y + 0.5).distance_to(Vector2.ONE * d[0] / 2.0) > d[0] / 2.0:
							p.set_pixel(x, y, Color.TRANSPARENT)
			out.blend_rect(p, Rect2i(0, 0, d[0], d[0]), Vector2i(20 + i % 7 * 138 + d[1], 20 + i / 7 * 200))
		i += 1
	return out
