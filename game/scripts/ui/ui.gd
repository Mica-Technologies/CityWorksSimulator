class_name UI
extends RefCounted
## The look of every menu and window: colours, type, icons and the shared theme. Controls under a
## root given `UI.theme()` pick it up; the helpers here build the pieces the default controls lack.
##
## The menus are dark or light, as the player or their computer likes. What is drawn over the city
## is always dark: it has a night street behind it as often as not. Safety orange on asphalt gray, like a work
## zone. No menu borrows red, yellow or green as decoration, because on this equipment they mean something.

## Every colour of a scheme: text and its marks are readable on all three surfaces.
const DARK := {
	"BG": Color("16191d"), "SURFACE": Color("1e2227"), "RAISED": Color("2a2f36"), "TEXT": Color("f2f4f6"), "MUTED": Color("b6bcc3"),
	"ACCENT": Color("ff8a2a"), "ON_ACCENT": Color("16191d"), "RED": Color("ff7580"), "AMBER": Color("ffdc4a"), "GREEN": Color("8debb5"),
	"BORDER": Color("8b949e"), "LINE": Color(0.545, 0.580, 0.620, 0.38),
}
const LIGHT := {
	"BG": Color("e8e6e2"), "SURFACE": Color("f7f6f3"), "RAISED": Color("ffffff"), "TEXT": Color("1c1f23"), "MUTED": Color("4c5156"),
	"ACCENT": Color("a04400"), "ON_ACCENT": Color("ffffff"), "RED": Color("b01030"), "AMBER": Color("695700"), "GREEN": Color("17633d"),
	"BORDER": Color("6c7278"), "LINE": Color(0.424, 0.447, 0.471, 0.45),
}

static var light := false
static var BG: Color = DARK.BG
static var SURFACE: Color = DARK.SURFACE
static var RAISED: Color = DARK.RAISED
static var TEXT: Color = DARK.TEXT
static var MUTED: Color = DARK.MUTED
static var ACCENT: Color = DARK.ACCENT
static var ON_ACCENT: Color = DARK.ON_ACCENT
static var RED: Color = DARK.RED
static var AMBER: Color = DARK.AMBER
static var GREEN: Color = DARK.GREEN
static var BORDER: Color = DARK.BORDER
static var LINE: Color = DARK.LINE


## Puts on the light or the dark colours. Windows already open have to be drawn again.
static func dress(in_light: bool) -> void:
	light = in_light
	var p: Dictionary = LIGHT if light else DARK
	BG = p.BG
	SURFACE = p.SURFACE
	RAISED = p.RAISED
	TEXT = p.TEXT
	MUTED = p.MUTED
	ACCENT = p.ACCENT
	ON_ACCENT = p.ON_ACCENT
	RED = p.RED
	AMBER = p.AMBER
	GREEN = p.GREEN
	BORDER = p.BORDER
	LINE = p.LINE


## Line icons on a 24 x 24 grid (stroke only unless a shape says otherwise).
const ICONS := {
	"play": '<path d="M7 4.5v15l12-7.5z" fill="#fff"/>',
	"sliders": '<path d="M4 7h9M17 7h3M4 17h3M11 17h9"/><circle cx="15" cy="7" r="2"/><circle cx="9" cy="17" r="2"/>',
	"keyboard": '<rect x="2.5" y="6" width="19" height="12" rx="2"/><path d="M6 10h.01M10 10h.01M14 10h.01M18 10h.01M7 14h10"/>',
	"sound": '<path d="M4 9.5v5h3.5L12 18.5v-13L7.500 9.500z"/><path d="M15.500 9a4.200 4.200 0 0 1 0 6M18 6.500a7.800 7.800 0 0 1 0 11"/>',
	"building": '<path d="M5 20.500v-17h9v17M14 9h5v11.500M3 20.500h18M8 7.500h3M8 11.500h3M8 15.500h3"/>',
	"quit": '<path d="M14 4H5.500v16H14M10 12h10.500M17 8.500l3.500 3.500-3.500 3.500"/>',
	"person": '<circle cx="12" cy="7.500" r="3.500"/><path d="M5 20c.5-4.500 3.500-6.500 7-6.500s6.500 2 7 6.500"/>',
	"fuel": '<path d="M4.500 20.500v-15a2 2 0 0 1 2-2h5a2 2 0 0 1 2 2v15M3 20.500h12M7 7h4v3.500H7zM13.500 12.500h1.500a1.500 1.500 0 0 1 1.500 1.500v2.500a1.500 1.500 0 0 0 3 0V9L16.500 6"/>',
	"bolt": '<path d="M13 3L5.500 13.500H11L10 21l8-11h-5.500z"/>',
	"road": '<path d="M8 4 4 20M16 4l4 16M12 4.500v3M12 10.500v3M12 16.500v3"/>',
	"drop": '<path d="M12 3.500c3.500 4.200 6 7.200 6 10.500a6 6 0 0 1-12 0c0-3.300 2.500-6.300 6-10.500z"/><path d="M9 14.500a3 3 0 0 0 3 3"/>',
	"apple": '<path d="M12 8c-1.500-1.500-6.500-1.500-6.500 4 0 4 2.500 8 4.500 8 .8 0 1.200-.4 2-.4s1.200.4 2 .4c2 0 4.500-4 4.500-8 0-5.500-5-5.500-6.500-4zM12 8c0-2 .8-3.500 2.500-4.500"/>',
	"cup": '<path d="M5 9h11v6.500a4 4 0 0 1-4 4H9a4 4 0 0 1-4-4zM16 10.500h1.500a2.500 2.500 0 0 1 0 5H16M8.500 3.500v2.500M12.500 3.500v2.500"/>',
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
	"antenna": '<path d="M12 10.500V21M8.500 21h7M8 14a5 5 0 1 1 8 0M5.300 16.500a9 9 0 1 1 13.400 0"/><circle cx="12" cy="10.500" r="1.500"/>',
	"map": '<path d="M3.5 6l5.500-2 6 2 5.500-2v14l-5.500 2-6-2-5.500 2zM9 4v14M15 6v14"/>',
	"box": '<path d="M4 8l8-4 8 4v8.500l-8 4-8-4zM4 8l8 4 8-4M12 12v8.500"/>',
	"book": '<path d="M5 4.500h5.500A1.500 1.500 0 0 1 12 6v14a1.500 1.500 0 0 0-1.500-1.500H5zM19 4.500h-5.500A1.500 1.500 0 0 0 12 6v14a1.500 1.500 0 0 1 1.500-1.500H19z"/>',
	"star": '<path d="M12 3.500l2.600 5.500 6 .8-4.400 4.200 1.100 6L12 17l-5.300 3 1.100-6L3.400 9.800l6-.8z" fill="#fff"/>',
	"star_off": '<path d="M12 3.500l2.600 5.500 6 .8-4.400 4.200 1.100 6L12 17l-5.300 3 1.100-6L3.400 9.800l6-.8z"/>',
	"ring": '<circle cx="12" cy="12" r="7"/>',
	"signal": '<rect x="8" y="2.500" width="8" height="19" rx="2.500"/><circle cx="12" cy="7" r="1.500"/><circle cx="12" cy="12" r="1.500" fill="#fff"/><circle cx="12" cy="17" r="1.500"/><path d="M5 12H2.500M21.500 12H19"/>',
	"alarm": '<rect x="6.500" y="4.500" width="11" height="15" rx="2"/><path d="M9.500 8.500h5M12 11.500v4M10 13.500h4M3.500 8v8M20.500 8v8"/>',
	"monitor": '<rect x="3" y="4.500" width="18" height="12" rx="1.500"/><path d="M9 20h6M12 16.500V20"/>',
	"eye": '<path d="M2.500 12c2.500-4.500 5.700-6.500 9.500-6.500s7 2 9.500 6.500c-2.500 4.500-5.700 6.500-9.500 6.500S5 16.500 2.500 12z"/><circle cx="12" cy="12" r="2.800"/>',
	"warn": '<path d="M12 4l9 15.500H3zM12 10v4.500M12 17v.01"/>',
	"bus": '<path d="M4.500 5.500h15v11.500h-15zM4.500 12h15M12 5.500V12M7.500 17v2M16.500 17v2M7.500 14.500h1.500M15 14.500h1.500"/>',
	"cart": '<path d="M6 8l1.500 12h9L18 8M4.500 8h15M9 8V5.500h6V8M10.500 11.500v5M13.500 11.500v5"/>',
	"hook": '<path d="M12 3v5M9.500 3h5M12 8a1.800 1.800 0 1 1 0 3.600V13a4 4 0 1 1-4 4M8 17l-2 1.500M8 17l1.800 1.600"/>',
	"train": '<rect x="5.500" y="3" width="13" height="14" rx="3"/><path d="M5.500 10.500h13M12 3v7.500M9 13.800h.01M15 13.800h.01M8 17l-2.500 4M16 17l2.500 4M7 19.500h10"/>',
	"snow": '<path d="M12 3v18M4.200 7.500l15.600 9M19.800 7.500l-15.600 9M9.500 4.500 12 7l2.500-2.500M9.500 19.500 12 17l2.500 2.500"/>',
	"broom": '<path d="M19.500 3 11 11.500M8.500 9.500l6 6M7.300 10.700C6.500 14 5 16 3 17.500l5 3.500c3-1 5.200-2.700 6.300-5M7 19l2-3.500"/>',
	"cone": '<path d="M3.500 20h17M6.500 20l4-15.500h3L17.500 20M9.300 9.500h5.400M7.900 15h8.200"/>',
	"parking": '<path d="M5 3h14a2 2 0 0 1 2 2v14a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2zM9.500 17V7h3.500a3 3 0 0 1 0 6H9.500"/>',
	"paddle": '<path d="M9.300 3h5.400L18.500 6.800v5.400L14.700 16H9.300l-3.800-3.800V6.800zM12 16v5.500M9 9.500h6"/>',
	"wrench": '<path d="M14.500 9.500a4.500 4.500 0 0 1 5.800-5.500l-2.900 2.900.4 2 2 .4 0.700-2.900a4.500 4.500 0 0 1-6.500 4.800L7 18.500a1.900 1.900 0 0 1-2.700-2.700z"/>',
	"message": '<path d="M4 5h16v11H11l-4.500 4v-4H4zM8 9h8M8 12.500h5"/>',
	"phone": '<path d="M7 3.500l3 4.500-2 2.200c1.200 2.600 3.200 4.600 5.800 5.800l2.200-2 4.500 3-.8 3.200c-.2.6-.7.900-1.300.8C10.500 19.800 4.200 13.500 3 5.600c-.1-.6.200-1.100.8-1.300z"/>',
	"cloud": '<path d="M7 18.500a4.500 4.500 0 0 1-.4-9 5.800 5.800 0 0 1 11.200 1.300A3.900 3.900 0 0 1 17.500 18.500z"/>',
	"wallet": '<path d="M4 7.500h14.500a1.500 1.500 0 0 1 1.500 1.500v9a1.500 1.500 0 0 1-1.500 1.500H5.500A1.500 1.500 0 0 1 4 18zM4 7.500l11-3v3M15.500 13.500h4.500"/>',
	"camera": '<path d="M4 8h3.500l1.500-2.500h6L16.500 8H20v11H4z"/><circle cx="12" cy="13" r="3.300"/>',
	"lightbulb": '<path d="M8.500 15.500a6 6 0 1 1 7 0v2h-7zM9.500 20.500h5"/>',
	"cell": '<path d="M12 9v12M8.500 21h7M9.500 9h5M9.500 4.500v6M14.500 4.500v6M12 4v5M6 5a5.500 5.500 0 0 0 0 5.500M18 5a5.500 5.500 0 0 1 0 5.500M3.300 3.500a9 9 0 0 0 0 8.500M20.700 3.500a9 9 0 0 1 0 8.500"/>',
	"signal_bars": '<path d="M4 19v-3M9.300 19v-6.500M14.600 19V9M20 19V5"/>',
	"medic": '<path d="M2.500 12.500h4.500l2-5 3.500 10 2.500-7.500 1.200 2.500h5.300"/>',
	"undo": '<path d="M8 5L4 9l4 4M4 9h10a5.500 5.500 0 0 1 0 11H9"/>',
}

static var _icons := {}
static var _themes := {}
static var _fonts := {}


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


## The game brings its own lettering, so every computer shows the same. Headings and tabs.
static func display_font() -> Font:
	return _own("BarlowSemiCondensed-SemiBold")


## Everything to be read.
static func body_font(bold := false) -> Font:
	var key := "body %s" % bold
	if not _fonts.has(key):
		var f := FontVariation.new()
		f.base_font = _own("AtkinsonHyperlegibleNext")
		f.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 700 if bold else 430}
		_fonts[key] = f
	return _fonts[key]


## Readings on instruments.
static func meter_font() -> Font:
	return _own("B612Mono-Bold")


static func _own(name: String) -> Font:
	if not _fonts.has(name):
		_fonts[name] = load("res://fonts/%s.ttf" % name)
	return _fonts[name]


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
			Boot.breathe()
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


static func label(text: String, size := 18, color := TEXT, heading := false) -> Label:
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
	var up := color.lightened(0.1) if color.get_luminance() < 0.6 else color.darkened(0.06)
	b.add_theme_stylebox_override("normal", box(color, radius, margin, LINE, 1))
	b.add_theme_stylebox_override("hover", box(up, radius, margin, BORDER, 1))
	b.add_theme_stylebox_override("pressed", box(color.darkened(0.15), radius, margin, LINE, 1))


## The one button on a screen that goes on.
static func lead(b: Button, margin := 12) -> void:
	plate(b, ACCENT, margin)
	for k: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color", "icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color"]:
		b.add_theme_color_override(k, ON_ACCENT)


## The mark round whatever the keyboard is on: outside the control, so that it shows on any colour.
static func ring(color: Color, radius := 9) -> StyleBoxFlat:
	var sb := box(Color.TRANSPARENT, radius, 10, color, 3)
	sb.draw_center = false
	sb.set_expand_margin_all(4)
	return sb


## The shared theme, in the colours the menus wear. `over_city` is for what lies over the view.
static func theme(over_city := false) -> Theme:
	var key := "dark" if over_city or not light else "light"
	if not _themes.has(key):
		_themes[key] = _make(LIGHT if key == "light" else DARK)
	return _themes[key]


static func _make(p: Dictionary) -> Theme:
	var t := Theme.new()
	var lift: Color = p.RAISED.lightened(0.1) if p == DARK else p.RAISED.darkened(0.06)
	t.default_font = body_font()
	t.default_font_size = 18
	t.set_color("font_color", "Label", p.TEXT)
	t.set_color("default_color", "RichTextLabel", p.TEXT)
	t.set_stylebox("panel", "PanelContainer", box(Color(p.SURFACE, 0.98), 10, 24, p.LINE, 1))
	for kind in ["Button", "OptionButton"]:
		t.set_stylebox("normal", kind, box(p.RAISED, 6, 10, p.BORDER if p == LIGHT else p.LINE, 1))
		t.set_stylebox("hover", kind, box(lift, 6, 10, p.BORDER, 1))
		t.set_stylebox("pressed", kind, box(p.RAISED.darkened(0.15), 6, 10, p.BORDER, 1))
		t.set_stylebox("disabled", kind, box(Color(p.RAISED, 0.35), 6, 10, Color(p.LINE, 0.2), 1))
		t.set_stylebox("focus", kind, ring(p.TEXT))
		for k: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color", "icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color"]:
			t.set_color(k, kind, p.TEXT)
		t.set_color("font_disabled_color", kind, Color(p.MUTED, 0.65))
		t.set_color("icon_disabled_color", kind, Color(p.MUTED, 0.65))
		t.set_constant("h_separation", kind, 9)
		t.set_constant("icon_max_width", kind, 22)
	t.set_icon("arrow", "OptionButton", _tinted("down", p.MUTED))
	t.set_constant("arrow_margin", "OptionButton", 10)
	t.set_stylebox("normal", "LineEdit", box(p.BG, 6, 10, p.BORDER, 1))
	t.set_stylebox("focus", "LineEdit", ring(p.TEXT))
	t.set_color("font_color", "LineEdit", p.TEXT)
	t.set_color("caret_color", "LineEdit", p.TEXT)
	t.set_color("font_placeholder_color", "LineEdit", p.MUTED)
	t.set_stylebox("panel", "ItemList", box(p.BG, 6, 8, p.LINE, 1))
	t.set_stylebox("panel", "PopupMenu", box(p.RAISED, 6, 8, p.BORDER, 1))
	t.set_stylebox("hover", "PopupMenu", box(Color(p.ACCENT, 0.25), 4))
	for k: String in ["font_color", "font_hover_color"]:
		t.set_color(k, "PopupMenu", p.TEXT)
	t.set_constant("v_separation", "PopupMenu", 10)
	t.set_icon("radio_checked", "PopupMenu", _tinted("check", p.ACCENT))
	t.set_icon("radio_unchecked", "PopupMenu", _tinted("", p.ACCENT))
	t.set_stylebox("panel", "TooltipPanel", box(p.BG, 4, 10, p.BORDER, 1))
	t.set_color("font_color", "TooltipLabel", p.TEXT)
	for bar in ["VScrollBar", "HScrollBar"]:
		t.set_stylebox("scroll", bar, box(Color(p.TEXT, 0.05), 4, 4))
		t.set_stylebox("grabber", bar, box(Color(p.BORDER, 0.6), 4, 4))
		t.set_stylebox("grabber_highlight", bar, box(p.BORDER, 4, 4))
		t.set_stylebox("grabber_pressed", bar, box(p.ACCENT, 4, 4))
	var track := box(Color(p.BORDER, 0.45), 3)
	track.content_margin_top = 3
	track.content_margin_bottom = 3
	t.set_stylebox("slider", "HSlider", track)
	t.set_stylebox("grabber_area", "HSlider", box(p.ACCENT, 3))
	t.set_stylebox("grabber_area_highlight", "HSlider", box(p.ACCENT, 3))
	t.set_stylebox("focus", "HSlider", ring(p.TEXT))
	for k: String in ["grabber", "grabber_highlight"]:
		t.set_icon(k, "HSlider", _knob(p.TEXT, p.SURFACE, 22))
	for on: bool in [false, true]:
		t.set_icon("checked" if on else "unchecked", "CheckButton", _switch(on, p))
	t.set_constant("icon_max_width", "CheckButton", 0)
	t.set_stylebox("focus", "CheckButton", ring(p.TEXT))
	for k: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		t.set_stylebox(k, "CheckButton", box(Color.TRANSPARENT, 6, 4))
	t.set_stylebox("background", "ProgressBar", box(Color(p.BORDER, 0.3), 3))
	t.set_stylebox("fill", "ProgressBar", box(p.ACCENT, 3))
	return t


static func _svg(w: float, h: float, inside: String, size_ := 1.0) -> Texture2D:
	var img := Image.new()
	img.load_svg_from_string('<svg xmlns="http://www.w3.org/2000/svg" width="%s" height="%s" viewBox="0 0 %s %s">%s</svg>' % [w * size_, h * size_, w, h, inside], 2.0)
	var t := ImageTexture.create_from_image(img)
	t.set_size_override(Vector2i(roundi(w * size_), roundi(h * size_)))
	return t


static func _tinted(name: String, c: Color) -> Texture2D:
	var line: String = {"down": '<path d="M7 10l5 5 5-5"/>', "check": ICONS.check}.get(name, "")
	return _svg(24, 24, '<g fill="none" stroke="#%s" stroke-width="2.200" stroke-linecap="round" stroke-linejoin="round">%s</g>' % [c.to_html(false), line], 0.8)


static func _knob(c: Color, edge: Color, d: int) -> Texture2D:
	return _svg(24, 24, '<circle cx="12" cy="12" r="10" fill="#%s" stroke="#%s" stroke-width="3"/>' % [c.to_html(false), edge.to_html(false)], d / 24.0)


## On is filled, with its knob at the right and a tick on it: not told by colour alone.
static func _switch(on: bool, p: Dictionary) -> Texture2D:
	if on:
		return _svg(52, 28, '<rect x="1.500" y="1.500" width="49" height="25" rx="12.500" fill="#%s"/><circle cx="38" cy="14" r="9" fill="#%s"/><path d="M34 14.500l3 3 5.500-6" fill="none" stroke="#%s" stroke-width="2.200"/>' % [p.ACCENT.to_html(false), p.ON_ACCENT.to_html(false), p.ACCENT.to_html(false)])
	return _svg(52, 28, '<rect x="1.500" y="1.500" width="49" height="25" rx="12.500" fill="none" stroke="#%s" stroke-width="2"/><circle cx="14" cy="14" r="8" fill="#%s"/>' % [p.BORDER.to_html(false), p.MUTED.to_html(false)])


## A line of a list that is done or still to do.
static func check(text: String, done: bool, size := 18, color := Color.TRANSPARENT) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var i := icon_rect("check" if done else "ring", size + 2, GREEN if done else MUTED)
	i.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	i.custom_minimum_size.y = size * 1.4
	row.add_child(i)
	var l := label(text, size, color if color.a > 0.0 else (GREEN if done else MUTED))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	return row


static func stars(n: int, total: int) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	for i in 5:
		row.add_child(icon_rect("star" if i < n else "star_off", 34, ACCENT if i < n else MUTED))
	var l := label("   %d out of 100" % total, 28, TEXT, true)
	row.add_child(l)
	return row


## The line under the game's name and page headings: a run of conduit with its one bend.
static func bend(w := 120.0, color := Color.TRANSPARENT) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(w, 14)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var ink := color if color.a > 0.0 else ACCENT
	c.draw.connect(func() -> void: c.draw_polyline([Vector2(0, 12), Vector2(w - 26, 12), Vector2(w - 16, 2), Vector2(w, 2)], ink, 3.0, true))
	return c


## The game's mark and name.
static func wordmark(k := 1.0) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", roundi(20 * k))
	var m := TextureRect.new()
	m.texture = load("res://icon.svg")
	m.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	m.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	m.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	m.custom_minimum_size = Vector2(112, 112) * k
	row.add_child(m)
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", roundi(4 * k))
	row.add_child(v)
	var l := label("CITY WORKS", roundi(66 * k), TEXT, true)
	l.add_theme_font_override("font", _own("BarlowSemiCondensed-Bold"))
	v.add_child(l)
	var under := HBoxContainer.new()
	under.add_theme_constant_override("separation", roundi(12 * k))
	under.add_child(bend(96 * k))
	var f := FontVariation.new()
	f.base_font = display_font()
	f.spacing_glyph = roundi(6 * k)
	var u := label("SIMULATOR", roundi(20 * k), MUTED)
	u.add_theme_font_override("font", f)
	under.add_child(u)
	v.add_child(under)
	return row


## A full-screen backdrop that blurs and dims what is behind it, darker toward the left.
static func backdrop() -> ColorRect:
	var r := ColorRect.new()
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	var sh := Shader.new()
	sh.code = """shader_type canvas_item;
uniform sampler2D screen : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform vec3 tint : source_color;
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
	m.set_shader_parameter("tint", BG)
	r.material = m
	return r
