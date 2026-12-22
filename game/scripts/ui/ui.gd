class_name UI
extends RefCounted
## The look of every menu and window: colours, type, icons and the shared theme. Controls under a
## root given `UI.theme()` pick it up; the helpers here build the pieces the default controls lack.

const BG := Color(0.055, 0.063, 0.078)
const SURFACE := Color(0.098, 0.11, 0.133)
const RAISED := Color(0.145, 0.16, 0.19)
const LINE := Color(1, 1, 1, 0.09)
const TEXT := Color(0.93, 0.94, 0.95)
const MUTED := Color(0.64, 0.67, 0.72)
const RED := Color(0.86, 0.17, 0.13)
const ACCENT := Color(0.93, 0.50, 0.08)
const AMBER := Color(1.0, 0.72, 0.2)
const GREEN := Color(0.36, 0.82, 0.5)
const BLUE := Color(0.38, 0.66, 0.98)

## Line icons on a 24 x 24 grid (stroke only unless a shape says otherwise).
const ICONS := {
	"play": '<path d="M7 4.5v15l12-7.5z" fill="#fff"/>',
	"sliders": '<path d="M4 7h9M17 7h3M4 17h3M11 17h9"/><circle cx="15" cy="7" r="2"/><circle cx="9" cy="17" r="2"/>',
	"keyboard": '<rect x="2.5" y="6" width="19" height="12" rx="2"/><path d="M6 10h.01M10 10h.01M14 10h.01M18 10h.01M7 14h10"/>',
	"sound": '<path d="M4 9.5v5h3.5L12 18.5v-13L7.500 9.500z"/><path d="M15.500 9a4.200 4.200 0 0 1 0 6M18 6.500a7.800 7.800 0 0 1 0 11"/>',
	"building": '<path d="M5 20.500v-17h9v17M14 9h5v11.500M3 20.500h18M8 7.500h3M8 11.500h3M8 15.500h3"/>',
	"quit": '<path d="M14 4H5.500v16H14M10 12h10.500M17 8.500l3.500 3.500-3.500 3.500"/>',
	"person": '<circle cx="12" cy="7.500" r="3.500"/><path d="M5 20c.5-4.500 3.500-6.500 7-6.500s6.500 2 7 6.500"/>',
	"bolt": '<path d="M13 3L5.500 13.500H11L10 21l8-11h-5.500z"/>',
	"drop": '<path d="M12 3.500c3.500 4.200 6 7.200 6 10.500a6 6 0 0 1-12 0c0-3.300 2.500-6.300 6-10.500z"/><path d="M9 14.500a3 3 0 0 0 3 3"/>',
	"flame": '<path d="M12 3c1 3.500 5.500 5.500 5.500 11a5.500 5.500 0 0 1-11 0c0-2.500 1.200-4 2.500-5.500.3 1.500 1 2.300 2 2.500C10.500 8 10.500 5.500 12 3z"/>',
	"report": '<rect x="5" y="4.500" width="14" height="16" rx="1.500"/><path d="M9 3h6v3H9zM8.500 11h7M8.500 15h5"/>',
	"shield": '<path d="M12 3l7.500 2.800V12c0 4.500-3 7.500-7.500 9-4.500-1.500-7.500-4.500-7.500-9V5.800z"/><path d="M8.500 12l2.500 2.500 4.500-5"/>',
	"save": '<path d="M4.500 4.500h12l3 3v12h-15zM8 4.500v5h7v-5M8 19.500v-6h8v6"/>',
	"folder": '<path d="M3.500 6h6l2 2.500h9v10.500h-17z"/>',
	"check": '<path d="M4.500 12.500l5 5 10-11"/>',
	"cross": '<path d="M6 6l12 12M18 6L6 18"/>',
	"search": '<circle cx="10.500" cy="10.500" r="6"/><path d="M15 15l5.500 5.500"/>',
	"grid": '<rect x="4" y="4" width="6.500" height="6.500" rx="1"/><rect x="13.500" y="4" width="6.500" height="6.500" rx="1"/><rect x="4" y="13.500" width="6.500" height="6.500" rx="1"/><rect x="13.500" y="13.500" width="6.500" height="6.500" rx="1"/>',
	"pin": '<path d="M12 21s-6.500-6-6.500-11a6.500 6.500 0 0 1 13 0c0 5-6.500 11-6.500 11z"/><circle cx="12" cy="10" r="2.300"/>',
	"sun": '<circle cx="12" cy="12" r="4"/><path d="M12 2.500v2.500M12 19v2.500M2.500 12H5M19 12h2.500M5.300 5.300L7 7M17 17l1.700 1.700M18.700 5.300L17 7M7 17l-1.700 1.700"/>',
	"clock": '<circle cx="12" cy="12" r="8.500"/><path d="M12 7v5.500l3.500 2"/>',
	"briefcase": '<rect x="3.500" y="7.500" width="17" height="12" rx="1.500"/><path d="M9 7.500V4.500h6v3M3.500 13h17"/>',
	"undo": '<path d="M8 5L4 9l4 4M4 9h10a5.500 5.500 0 0 1 0 11H9"/>',
}

static var _icons := {}
static var _theme: Theme
static var _display: Font


## An icon at `size` px, white (tint it with modulate or an icon colour).
static func icon(name: String, size := 24) -> Texture2D:
	var key := "%s %d" % [name, size]
	if not _icons.has(key):
		var img := Image.new()
		var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24" fill="none" stroke="#fff" stroke-width="1.700" stroke-linecap="round" stroke-linejoin="round">%s</svg>' % ICONS[name]
		# Twice the size shown, so it stays sharp when the window is scaled up.
		img.load_svg_from_string(svg, size * 2 / 24.0)
		img.generate_mipmaps()
		_icons[key] = ImageTexture.create_from_image(img)
	return _icons[key]


static func icon_rect(name: String, size: int, color: Color) -> TextureRect:
	var t := TextureRect.new()
	t.texture = icon(name, size)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	t.custom_minimum_size = Vector2(size, size)
	t.modulate = color
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


## The heading face: the condensed lettering of road and exit signs where the system has it.
static func display_font() -> Font:
	if _display == null:
		var f := SystemFont.new()
		f.font_names = PackedStringArray(["Bahnschrift", "DIN Alternate", "Segoe UI", "Helvetica Neue", "Noto Sans"])
		f.font_weight = 600
		f.allow_system_fallback = true
		_display = f
	return _display


static var _faces := {}


## Lettering for the world's signs: the road's, and a few a shopkeeper might choose.
static func road_font() -> Font:
	return _face("road", ["Bahnschrift", "DIN Alternate", "Roboto Condensed", "Arial Narrow", "Noto Sans"], 600)


static func mono_font() -> Font:
	return _face("mono", ["Consolas", "Cascadia Mono", "DejaVu Sans Mono", "Menlo", "Liberation Mono"], 600)


## Draws every letter the world's lettering uses into the font's textures before any sign is made. A
## texture that grows later leaves blanks on the signs made before it.
static func warm() -> void:
	var ts := TextServerManager.get_primary_interface()
	for q: Array in [[road_font(), 72], [mono_font(), 40], [sign_font(0), 72], [sign_font(1), 72], [sign_font(2), 72]]:
		for rid: RID in q[0].get_rids():
			ts.font_render_range(rid, Vector2i(q[1], 0), 32, 255)
			for c: int in [0x25b2, 0x25bc, 0x25c4, 0x25ba, 0x2588, 0x2190, 0x2191, 0x2192, 0x2193, 0x2022]:
				if ts.font_has_char(rid, c):
					ts.font_render_range(rid, Vector2i(q[1], 0), c, c)


static func sign_font(i: int) -> Font:
	return _face("shop%d" % i, [["Georgia", "Noto Serif"], ["Trebuchet MS", "Noto Sans"], ["Arial Black", "Impact", "Noto Sans"]][i], 700)


static func _face(key: String, names: Array, weight: int) -> Font:
	if not _faces.has(key):
		var f := SystemFont.new()
		f.font_names = PackedStringArray(names)
		f.font_weight = weight
		f.generate_mipmaps = true
		_faces[key] = f
	return _faces[key]


static func box(color: Color, radius := 6, margin := 0, border := Color.TRANSPARENT, width := 0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(radius)
	sb.set_content_margin_all(margin)
	if width > 0:
		sb.border_color = border
		sb.set_border_width_all(width)
	return sb


static func label(text: String, size := 15, color := TEXT, heading := false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if heading:
		l.add_theme_font_override("font", display_font())
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## Gives a button the look of a flat plate in `color`, with hover, pressed and keyboard focus.
static func plate(b: Button, color: Color, margin := 10, radius := 6) -> void:
	b.add_theme_stylebox_override("normal", box(color, radius, margin, LINE, 1))
	b.add_theme_stylebox_override("hover", box(color.lightened(0.1), radius, margin, Color(1, 1, 1, 0.22), 1))
	b.add_theme_stylebox_override("pressed", box(color.darkened(0.2), radius, margin, LINE, 1))
	b.add_theme_stylebox_override("focus", box(Color.TRANSPARENT, radius, margin, Color(1, 1, 1, 0.55), 2))


static func theme() -> Theme:
	if _theme:
		return _theme
	var t := Theme.new()
	t.set_color("font_color", "Label", TEXT)
	t.set_color("default_color", "RichTextLabel", TEXT)
	t.set_stylebox("panel", "PanelContainer", box(Color(SURFACE, 0.97), 10, 20, LINE, 1))
	for kind in ["Button", "OptionButton"]:
		t.set_stylebox("normal", kind, box(RAISED, 6, 10, LINE, 1))
		t.set_stylebox("hover", kind, box(RAISED.lightened(0.1), 6, 10, Color(1, 1, 1, 0.22), 1))
		t.set_stylebox("pressed", kind, box(RAISED.darkened(0.2), 6, 10, LINE, 1))
		t.set_stylebox("disabled", kind, box(Color(RAISED, 0.4), 6, 10))
		t.set_stylebox("focus", kind, box(Color.TRANSPARENT, 6, 10, Color(1, 1, 1, 0.55), 2))
		t.set_color("font_color", kind, TEXT)
		t.set_color("font_hover_color", kind, Color.WHITE)
	t.set_stylebox("normal", "LineEdit", box(BG, 6, 10, LINE, 1))
	t.set_stylebox("focus", "LineEdit", box(Color.TRANSPARENT, 6, 10, BLUE, 2))
	t.set_color("font_placeholder_color", "LineEdit", Color(MUTED, 0.8))
	t.set_stylebox("panel", "ItemList", box(BG, 6, 8, LINE, 1))
	t.set_stylebox("panel", "PopupMenu", box(RAISED, 6, 8, LINE, 1))
	t.set_stylebox("hover", "PopupMenu", box(Color(1, 1, 1, 0.1), 4))
	t.set_stylebox("panel", "TooltipPanel", box(BG, 4, 8, LINE, 1))
	for bar in ["VScrollBar", "HScrollBar"]:
		t.set_stylebox("scroll", bar, box(Color(1, 1, 1, 0.04), 4, 4))
		t.set_stylebox("grabber", bar, box(Color(1, 1, 1, 0.22), 4, 4))
		t.set_stylebox("grabber_highlight", bar, box(Color(1, 1, 1, 0.38), 4, 4))
		t.set_stylebox("grabber_pressed", bar, box(Color(1, 1, 1, 0.5), 4, 4))
	var track := box(Color(1, 1, 1, 0.12), 3)
	track.content_margin_top = 3
	track.content_margin_bottom = 3
	t.set_stylebox("slider", "HSlider", track)
	t.set_stylebox("grabber_area", "HSlider", box(ACCENT, 3))
	t.set_stylebox("grabber_area_highlight", "HSlider", box(ACCENT.lightened(0.15), 3))
	_theme = t
	return t


## A full-screen backdrop that blurs and dims what is behind it, darker toward the left.
static func backdrop() -> ColorRect:
	var r := ColorRect.new()
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	var sh := Shader.new()
	sh.code = """shader_type canvas_item;
uniform sampler2D screen : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform vec3 tint : source_color = vec3(0.055, 0.063, 0.078);
void fragment() {
	vec3 c = vec3(0.0);
	for (int i = 0; i < 12; i++) {
		float a = float(i) * 2.39996;
		vec2 o = vec2(cos(a), sin(a)) * sqrt(float(i) + 0.5) * 3.2;
		c += textureLod(screen, SCREEN_UV + o * SCREEN_PIXEL_SIZE * 2.0, 3.0).rgb;
	}
	c /= 12.0;
	COLOR = vec4(mix(c, tint, mix(0.9, 0.62, smoothstep(0.1, 0.75, UV.x))), COLOR.a);
}"""
	var m := ShaderMaterial.new()
	m.shader = sh
	r.material = m
	return r
