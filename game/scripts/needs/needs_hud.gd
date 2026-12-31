class_name NeedsHud
extends CanvasLayer
## What the player sees and hears of Needs: small marks when something runs low, the edges of the view at the very
## worst, the clock of a break, and what is held while eating and drinking.

const ICON := {"water": "drop", "food": "apple", "energy": "cup"}
const WORDS := {"water": ["Thirsty", "Very thirsty", "Parched"], "food": ["Hungry", "Very hungry", "Starving"], "energy": ["Tired", "Worn out", "Exhausted"]}

var up: Upkeep
var _root := Control.new()
var _row := BoxContainer.new()
var _edge := TextureRect.new()
var _rest := PanelContainer.new()
var _rest_text: Label
var _key: HBoxContainer
var _shown := ""


func _ready() -> void:
	layer = 6
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.theme = UI.theme(true)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.52, 1.0])
	g.colors = PackedColorArray([Color(0, 0, 0, 0), Color(0, 0, 0, 0), Color(0, 0, 0, 1)])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.1, 0.5)
	_edge.texture = t
	_edge.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_edge.set_anchors_preset(Control.PRESET_FULL_RECT)
	_edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_edge.visible = false
	_root.add_child(_edge)
	# Over the row of keys, at the right.
	_row.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_row.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_row.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_row.offset_right = -24
	_row.offset_bottom = -66
	_row.add_theme_constant_override("separation", 8)
	_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_row.add_to_group("hud_marks")
	_root.add_child(_row)
	_rest.add_theme_stylebox_override("panel", UI.box(Color(UI.DARK.SURFACE, 0.92), 8, 18, UI.DARK.LINE, 1))
	_rest.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_rest.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_rest.offset_top = 90
	_rest.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rest.visible = false
	_rest_text = UI.label("", 26, UI.DARK.TEXT, true)
	_rest.add_child(_rest_text)
	_root.add_child(_rest)


func resting(what: String, left: int) -> void:
	_rest.visible = what != ""
	_rest_text.text = "%s   %s   %d min left" % ["Lunch break" if what == "lunch" else "On your break", Hud.clock(up.game.signals.clock), left]


func _process(_delta: float) -> void:
	var live := up._live
	_edge.modulate.a = up.needs.narrow() if live else 0.0
	_edge.visible = _edge.modulate.a > 0.01 and up.game.hud.visible
	_row.visible = live and up.game.hud.visible
	if not live:
		_shown = ""
		return
	var now := Keys.title("snack")
	for k: String in Needs.KEYS:
		now += str(up.needs.level(k))
	if now != _shown:
		_shown = now
		_draw_row()
	if _key:
		_key.visible = up.eating.is_empty() and not up.needs.best(up.needs.at_hand(up.by_truck())).is_empty()


func _draw_row() -> void:
	for c in _row.get_children():
		_row.remove_child(c)
		c.queue_free()
	_key = null
	for k: String in Needs.KEYS:
		var n := up.needs.level(k)
		if n == 0:
			continue
		if _key == null:
			_key = Hud.cap(Keys.title("snack"), "eat or drink")
			_key.size_flags_horizontal = Control.SIZE_SHRINK_END
			_row.add_child(_key)
		var p := PanelContainer.new()
		p.add_theme_stylebox_override("panel", UI.box(Color(UI.DARK.SURFACE, 0.85), 6, 8))
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.size_flags_horizontal = Control.SIZE_SHRINK_END
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 6)
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.add_child(h)
		var c: Color = [UI.DARK.TEXT, UI.DARK.AMBER, UI.DARK.RED][n - 1]
		h.add_child(UI.icon_rect(ICON[k], 20, c))
		h.add_child(UI.label(WORDS[k][n - 1], 17, c))
		_row.add_child(p)


# ---------------------------------------------------------------- in the hand

static func held(look: String) -> Node3D:
	var root := Node3D.new()
	var kit := {}
	match look:
		"bottle":
			Hardware.tube(kit, "blue", [Vector3(0, -0.10, 0), Vector3(0, 0.05, 0), Vector3(0, 0.085, 0)], [0.033, 0.033, 0.014], 18)
			Hardware.tube(kit, "white", [Vector3(0, 0.085, 0), Vector3(0, 0.105, 0)], [0.015, 0.015], 14)
		"cup":
			Hardware.tube(kit, "white", [Vector3(0, -0.07, 0), Vector3(0, 0.055, 0)], [0.029, 0.041], 20)
			Hardware.tube(kit, "dull", [Vector3(0, 0.055, 0), Vector3(0, 0.066, 0)], [0.043, 0.041], 20)
		"wrap":
			Hardware.box(kit, "white", Transform3D(Basis.IDENTITY, Vector3(0, -0.03, 0)), Vector3(0.050, 0.045, 0.026))
			Hardware.box(kit, "w_orange", Transform3D(Basis.IDENTITY, Vector3(0, 0.026, 0)), Vector3(0.046, 0.014, 0.022))
		_:
			Hardware.box(kit, "w_green", Transform3D(Basis.IDENTITY, Vector3(0, -0.01, 0)), Vector3(0.022, 0.060, 0.010))
	var mi := MeshInstance3D.new()
	mi.mesh = Hardware.commit(kit)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	# The right hand round it: a palm behind and four fingers in front.
	var skin := Handheld.skin()
	var parts := [[Vector3(0.030, -0.03, 0.022), 0.030], [Vector3(0.045, -0.085, 0.045), 0.027]]
	for i in 4:
		parts.append([Vector3(0.026, -0.058 + i * 0.019, -0.026), 0.0095])
		parts.append([Vector3(0.008, -0.058 + i * 0.019, -0.036), 0.0090])
	for q: Array in parts:
		var s := MeshInstance3D.new()
		var b := SphereMesh.new()
		b.radius = q[1]
		b.height = q[1] * 2.0
		b.radial_segments = 16
		b.rings = 8
		s.mesh = b
		s.position = q[0]
		s.material_override = skin
		s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(s)
	root.position = Vector3(0.20, -0.36, -0.34)
	return root


## A swallow, or a bite.
static func sound(drink: bool) -> AudioStreamWAV:
	if drink:
		return Sounds._shot("s_gulp", 0.34, func(t: float) -> float: return sin(TAU * (190.0 + 260.0 * t) * t) * exp(-pow((t - 0.09) / 0.045, 2.0)) * 0.6 + sin(TAU * (150.0 + 200.0 * t) * t) * exp(-pow((t - 0.24) / 0.04, 2.0)) * 0.4)
	return Sounds._shot("s_bite", 0.36, func(t: float) -> float: return (Dice.looks.randf() * 2.0 - 1.0) * (exp(-t * 45.0) + 0.6 * exp(-absf(t - 0.14) * 60.0) + 0.4 * exp(-absf(t - 0.26) * 60.0)) * 0.35)


## A bottle filling: the note rises as it does.
static func pour() -> AudioStreamWAV:
	return Sounds._shot("s_pour", 1.4, func(t: float) -> float: return ((Dice.looks.randf() * 2.0 - 1.0) * 0.16 + sin(TAU * (240.0 + 210.0 * t) * t + 3.0 * sin(TAU * 17.0 * t)) * 0.12) * minf(1.0, minf(t / 0.08, (1.4 - t) / 0.15)))
