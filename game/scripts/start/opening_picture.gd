class_name OpeningPicture
extends RefCounted
## The picture while something loads: the game's name, one line about what is happening, and a bar that is never still.
## It is on screen before the rest of the game has even been read, so nothing here may name another of the game's
## classes: that would have to be read first. It draws for itself, with no node, and so it can be drawn again in the middle of long work.

const DARK := {"back": Color("16191d"), "rail": Color("2a2f36"), "text": Color("f2f4f6"), "muted": Color("b6bcc3"), "accent": Color("ff8a2a")}
const LIGHT := {"back": Color("e8e6e2"), "rail": Color("ffffff"), "text": Color("1c1f23"), "muted": Color("4c5156"), "accent": Color("a04400")}
const LEFT := 64.0
const WIDE := 690.0
const LOW := 64.0                    # from the bottom of the window to the bar

var what := ""
var done := 0.0                      # how far along it is, 0 to 1
var plain := false                   # no bar: only the words
var _shown := 0.0
var _t := 0.0
var _last := 0
var _item := RenderingServer.canvas_item_create()
var _light := RenderingServer.canvas_item_create()      # the glint in the bar, cut off at its ends
var _name: Font = load("res://fonts/BarlowSemiCondensed-Bold.ttf")
var _under := FontVariation.new()
var _body := FontVariation.new()
var _mark: Texture2D = load("res://icon.svg")


func _init(canvas: RID) -> void:
	RenderingServer.canvas_item_set_parent(_item, canvas)
	RenderingServer.canvas_item_set_parent(_light, _item)
	RenderingServer.canvas_item_set_default_texture_filter(_item, RenderingServer.CANVAS_ITEM_TEXTURE_FILTER_LINEAR_WITH_MIPMAPS)
	_under.base_font = load("res://fonts/BarlowSemiCondensed-SemiBold.ttf")
	_under.spacing_glyph = 6
	_body.base_font = load("res://fonts/AtkinsonHyperlegibleNext.ttf")
	_body.variation_opentype = {"wght": 400}


func _notification(n: int) -> void:
	if n == NOTIFICATION_PREDELETE:
		RenderingServer.free_rid(_light)
		RenderingServer.free_rid(_item)


## `size` is that of the canvas, and `sharp` how many of the screen's points one of the canvas is.
func draw(size: Vector2, sharp: float, light: bool) -> void:
	var now := Time.get_ticks_msec()
	var delta := minf((now - _last) / 1000.0, 0.1) if _last > 0 else 0.0
	_last = now
	_t += delta
	_shown = maxf(_shown, lerpf(_shown, done, 1.0 - exp(-delta * 5.0)))
	var c: Dictionary = LIGHT if light else DARK
	RenderingServer.canvas_item_clear(_item)
	RenderingServer.canvas_item_clear(_light)
	RenderingServer.canvas_item_add_rect(_item, Rect2(Vector2.ZERO, size), c.back)
	var y := size.y - LOW
	_mark.draw_rect(_item, Rect2(LEFT, y - 226, 112, 112), false)
	_name.draw_string(_item, Vector2(LEFT + 132, y - 156), "CITY WORKS", HORIZONTAL_ALIGNMENT_LEFT, -1, 66, c.text, 3, 0, 0, sharp)
	# The run of conduit with its one bend, as on the front page.
	var x := LEFT + 132
	RenderingServer.canvas_item_add_polyline(_item, PackedVector2Array([Vector2(x, y - 124), Vector2(x + 70, y - 124), Vector2(x + 80, y - 134), Vector2(x + 96, y - 134)]), PackedColorArray([c.accent]), 3.0, true)
	_under.draw_string(_item, Vector2(x + 108, y - 122), "SIMULATOR", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, c.muted, 3, 0, 0, sharp)
	_body.draw_string(_item, Vector2(LEFT, y - 62), "Version " + str(ProjectSettings.get_setting("application/config/version")), HORIZONTAL_ALIGNMENT_LEFT, -1, 17, c.muted, 3, 0, 0, sharp)
	_body.draw_multiline_string(_item, Vector2(LEFT, y - 24), what, HORIZONTAL_ALIGNMENT_LEFT, WIDE, 19, -1, c.text, 3, 3, 0, 0, sharp)
	if plain:
		return
	var bar := Rect2(LEFT, y - 6, WIDE, 6)
	RenderingServer.canvas_item_add_rect(_item, bar, c.rail)
	RenderingServer.canvas_item_add_rect(_item, Rect2(bar.position, Vector2(WIDE * _shown, 6)), c.accent)
	# A slow glint along the whole of it, so that it can be seen to be alive while the bar itself stands.
	RenderingServer.canvas_item_set_custom_rect(_light, true, bar)
	RenderingServer.canvas_item_set_clip(_light, true)
	var at := LEFT - 120.0 + fmod(_t * 0.45, 1.0) * (WIDE + 120.0)
	var none := Color(c.text, 0.0)
	var some := Color(c.text, 0.45)
	for half: Array in [[at, none, some], [at + 60.0, some, none]]:
		var p := Vector2(half[0], bar.position.y)
		RenderingServer.canvas_item_add_polygon(_light, PackedVector2Array([p, p + Vector2(60, 0), p + Vector2(60, 6), p + Vector2(0, 6)]), PackedColorArray([half[1], half[2], half[2], half[1]]))
