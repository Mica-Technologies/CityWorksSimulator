class_name FuelHud
extends CanvasLayer
## What the player sees and hears of Fuel: the gauge beside the speed, the counter of the pump, the nozzle in the hand
## and its hose.

const HELD := Transform3D(Basis(Vector3(0.968, 0, 0.251), Vector3(0, 1, 0), Vector3(-0.251, 0, 0.968)), Vector3(0.22, -0.24, -0.44))
const TAIL := Vector3(0, -0.077, 0.137)

var of: Fueling
var _root := Control.new()
var _gauge := PanelContainer.new()
var _icon: TextureRect
var _bar := ProgressBar.new()
var _words: Label
var _count := PanelContainer.new()
var _count_text: Label
var _wait := false
var _shown := []


func _ready() -> void:
	layer = 6
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.theme = UI.theme(true)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	# Left of the speed.
	_gauge.add_theme_stylebox_override("panel", UI.box(Color(UI.DARK.SURFACE, 0.85), 6, 8))
	_gauge.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_gauge.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_gauge.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_gauge.offset_left = -96
	_gauge.offset_right = -96
	_gauge.offset_bottom = -70
	_gauge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gauge.add_child(h)
	_icon = UI.icon_rect("fuel", 20, UI.DARK.TEXT)
	h.add_child(_icon)
	_bar.show_percentage = false
	_bar.custom_minimum_size = Vector2(84, 8)
	_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_bar.add_theme_stylebox_override("background", UI.box(Color(0, 0, 0, 0.5), 3))
	h.add_child(_bar)
	_words = UI.label("", 17, UI.DARK.TEXT)
	h.add_child(_words)
	_gauge.add_to_group("hud_low")
	_root.add_child(_gauge)
	_count.add_theme_stylebox_override("panel", UI.box(Color(UI.DARK.SURFACE, 0.92), 8, 14, UI.DARK.LINE, 1))
	_count.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_count.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_count.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_count.offset_bottom = -70
	_count.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_count_text = UI.label("", 24, UI.DARK.TEXT, true)
	_count.add_child(_count_text)
	_root.add_child(_count)
	_gauge.visible = false
	_count.visible = false


func wait(what: String, left: int) -> void:
	_wait = what != ""
	_count.visible = _wait
	_count_text.text = "%s   %s   %d min left" % [what, Hud.clock(of.game.signals.clock), left]


func _process(_delta: float) -> void:
	var seen := of._live and of.game.hud.visible
	var gauge := seen and of.game.player.truck != null and of.truck != null
	if gauge != _gauge.visible:
		_gauge.visible = gauge
		of.game.hud._t = minf(of.game.hud._t, 0.03)      # what stands beside it makes room at once
	if _gauge.visible:
		var hud := of.game.hud
		if _gauge.offset_bottom != -70.0 - hud.lift or _gauge.offset_right != hud.aside - 96.0:
			_gauge.offset_bottom = -70.0 - hud.lift
			_gauge.offset_top = _gauge.offset_bottom
			_gauge.offset_right = hud.aside - 96.0
			_gauge.offset_left = _gauge.offset_right
		var f := of.fuel
		var now := [roundi(f.level * 100.0), f.state(), f.sort]
		if now != _shown:
			_shown = now
			var c: Color = [UI.DARK.TEXT, UI.DARK.AMBER, UI.DARK.RED, UI.DARK.RED][now[1]]
			_icon.texture = UI.icon("bolt" if f.takes() == "electric" else "fuel", 20)
			_icon.modulate = c
			_bar.value = f.level * 100.0
			_bar.add_theme_stylebox_override("fill", UI.box(c, 3))
			# The arrow says which side the filler is on, as on a real gauge.
			_words.text = ("< %d%%" if f.side() < 0 else "%d%% >") % now[0]
			_words.add_theme_color_override("font_color", c)
	if _wait:
		return
	_count.visible = seen and not of.nozzle.is_empty() and of.nozzle.inn
	if _count.visible:
		var n := of.nozzle
		_count_text.text = "%.1f %s    %s    %d%%" % [n.gal, Fuel.unit(n.kind), "company fuel" if n.pump.home else "$%.2f" % (float(n.gal) * float(n.each)), roundi(of.fuel.level * 100.0)]


# ---------------------------------------------------------------- in the hand

static func nozzle(kind: String) -> Node3D:
	var root := Node3D.new()
	var kit := {}
	var grip := {"gas": "black", "diesel": "w_green", "electric": "blue"}
	Hardware.tube(kit, "bare", [Vector3(0, 0.0, -0.05), Vector3(0, 0.0, -0.14), Vector3(0, -0.035, -0.22)], [0.012, 0.012, 0.011], 12)
	Hardware.box(kit, grip[kind], Transform3D(Basis.IDENTITY, Vector3(0, 0, 0)), Vector3(0.022, 0.028, 0.06))
	Hardware.box(kit, grip[kind], Transform3D(Basis(Vector3.RIGHT, 0.55), Vector3(0, -0.045, 0.085)), Vector3(0.017, 0.022, 0.065))
	Hardware.box(kit, "bare", Transform3D(Basis(Vector3.RIGHT, 0.35), Vector3(0, -0.068, 0.045)), Vector3(0.008, 0.004, 0.06))
	var mi := MeshInstance3D.new()
	mi.mesh = Hardware.commit(kit)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	# The hand round the grip.
	var hand := MeshInstance3D.new()
	hand.name = "Fingers"
	hand.set_meta("unseen", true)    # by the others in the company: they see the player's own hands
	var st := SurfaceTool.new()
	var ball := SphereMesh.new()
	ball.radial_segments = 12
	ball.rings = 6
	for q: Array in [[Vector3(0.012, -0.050, 0.105), 0.036], [Vector3(-0.018, -0.052, 0.055), 0.013], [Vector3(-0.018, -0.062, 0.078), 0.013], [Vector3(-0.018, -0.072, 0.100), 0.013], [Vector3(-0.018, -0.082, 0.122), 0.012], [Vector3(0.0, -0.012, 0.085), 0.013]]:
		ball.radius = q[1]
		ball.height = q[1] * 2.0
		st.append_from(ball, 0, Transform3D(Basis.IDENTITY, q[0]))
	hand.mesh = st.commit()
	hand.material_override = Handheld.skin()
	hand.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(hand)
	root.transform = HELD
	return root


const HOSE := 0.017                 # its radius


## Where it hangs, as a few points of it: for another player's copy, see Show.
static func hangs(a: Vector3, low: Vector3, b: Vector3) -> PackedVector3Array:
	var mid := low * 2.0 - (a + b) * 0.5
	var out := PackedVector3Array()
	for i in 9:
		out.append(a.lerp(mid, i / 8.0).lerp(mid.lerp(b, i / 8.0), i / 8.0).snappedf(0.01))
	return out


## A round hose that hangs through three points.
static func hose(a: Vector3, low: Vector3, b: Vector3) -> ArrayMesh:
	const N := 14
	const SIDES := 6
	const R := HOSE
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var idx := PackedInt32Array()
	var mid := low * 2.0 - (a + b) * 0.5
	for i in N + 1:
		var t := i / float(N)
		var p := a.lerp(mid, t).lerp(mid.lerp(b, t), t)
		var d := (mid - a).lerp(b - mid, t).normalized()
		var x := d.cross(Vector3.UP if absf(d.y) < 0.95 else Vector3.RIGHT).normalized()
		var y := x.cross(d)
		for j in SIDES:
			var o := x * cos(TAU * j / SIDES) + y * sin(TAU * j / SIDES)
			v.append(p + o * R)
			n.append(o)
			if i < N:
				var k := i * SIDES + j
				var l := i * SIDES + (j + 1) % SIDES
				idx.append_array([k, l, k + SIDES, l, l + SIDES, k + SIDES])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


# ---------------------------------------------------------------- what is heard

## Fuel running through a hose, and the pump's motor: goes round and round.
static func flowing() -> AudioStreamWAV:
	var w := Sounds._shot("s_fuel", 1.0, func(t: float) -> float: return (Dice.looks.randf() * 2.0 - 1.0) * 0.10 + sin(TAU * 60.0 * t) * 0.14 + sin(TAU * 118.0 * t) * 0.10 + sin(TAU * 311.0 * t + 2.0 * sin(TAU * 7.0 * t)) * 0.03)
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	w.loop_end = w.data.size() / 2
	return w


## An engine that coughs twice and stops.
static func dying() -> AudioStreamWAV:
	return Sounds._shot("s_die", 1.5, func(t: float) -> float:
		var on := 1.0 if t < 0.35 or t > 0.5 and t < 0.75 or t > 0.95 and t < 1.1 else 0.25
		return (sin(TAU * (46.0 - 16.0 * t) * t) * 0.7 + sin(TAU * (92.0 - 30.0 * t) * t) * 0.3 + (Dice.looks.randf() * 2.0 - 1.0) * 0.12) * on * exp(-t * 1.6))
