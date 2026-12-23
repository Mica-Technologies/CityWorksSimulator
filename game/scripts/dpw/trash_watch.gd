class_name TrashWatch
extends Node
## Ways to watch a garbage truck crush what is in it, all from where it is safe: the camera over the hopper on the
## small screen in the cab, the same picture in a corner of the view while the packer runs, and a look from beside the
## truck, from behind it, through the window in the hopper wall or down from the camera. One of these for each truck;
## it does nothing until somebody looks.

const NEAR := 14.0                   # metres from the truck within which it can be watched on foot
const SMALL := Vector2i(320, 210)
const LARGE := Vector2i(512, 336)

var t: TrashTruck
var on := false
var spot := 0
var cam: Camera3D
var turn := Vector2.ZERO             # how far the player looks aside
var _light: OmniLight3D
var _layer: CanvasLayer              # the picture in the corner
var _pip: PanelContainer
var _hint: CanvasLayer
var _place: Label
var _linger := 0.0


static func of(truck: TrashTruck) -> TrashWatch:
	var w := TrashWatch.new()
	w.t = truck
	return w


func _ready() -> void:
	set_process_input(false)
	var o := TrashModels.window_at(t.p)
	var u := Usable.make(t, Vector3(float(t.p.w) + 0.03, o.get_center().y, o.get_center().x), Vector3(0.10, o.size.y, o.size.x), "Hopper window", func() -> void: _say(begin(0)), "Look in")
	u.name = "HopperWindow"
	u.reach = 2.6


# ---------------------------------------------------------------- where from

## [what it is called, the eye, what it looks at, how wide], in the truck's own space.
func spots() -> Array:
	var y: float = t.p.floor
	if t.p.type == "rear":
		var q: Dictionary = t.rig.q
		var d: Vector2 = q.down
		var s: Vector2 = q.sill
		var at := Vector3(0, d.y - 0.42, d.x + 0.02)
		var o := TrashModels.window_at(t.p)
		return [["Through the window", Vector3(float(t.p.w) + 0.24, o.get_center().y + 0.24, o.get_center().x + 0.20), Vector3(0.1, o.get_center().y - 0.02, o.get_center().x - 0.04), 82.0],
			["Beside the tailgate", Vector3(1.05, y + 0.92, s.x + 1.30), at, 50.0],
			["Straight behind", Vector3(0, y + 0.78, s.x + 1.75), at, 48.0],
			camera()]
	var o := TrashModels.window_at(t.p)
	var z: float = t.p.body[0]
	return [["Through the window", Vector3(float(t.p.w) + 0.42, o.get_center().y + 0.22, o.get_center().x - 0.10), Vector3(0, y + 0.50, o.get_center().x + 0.12), 66.0],
		camera(),
		["From the plate", Vector3(0, y + 1.85, t.packer.ram_from() + 0.35), Vector3(0, y + 0.35, z + 0.35), 74.0]]


## The camera bolted over the hopper.
func camera() -> Array:
	if t.p.type == "rear":
		var q: Dictionary = t.rig.q
		# Square on from the curb side, with the cheek of the tailgate cut away: floor, plates, sill and the wall of
		# waste stand clear of each other, and nothing the plates press is hidden behind them.
		var k: float = q.k
		var at := Vector3(0, float(t.p.floor) + 0.42 * k, float(t.p.body[1]) + 0.92 * k)
		return ["Hopper camera", at + Vector3(float(q.x) + 1.15, 0.12, 0), at + Vector3(0, 0.12, 0), 62.0, 1.17]
	var y: float = t.p.floor
	var z: float = t.p.body[0]
	return ["Hopper camera", Vector3(0, 3.55 if t.p.type == "side" else 3.8, t.packer.ram_from() + 0.25), Vector3(0, y + 0.35, z - 0.30), 66.0]


static func _view(s: Array) -> Transform3D:
	return Transform3D(Basis.IDENTITY, s[1]).looking_at(s[2])


# ---------------------------------------------------------------- the camera in the cab

func packing() -> bool:
	var k := t.packer
	return k.pto and not k.stop and (k.cycle != "" or k.held.has("slide") or k.held.has("sweep") or k.held.has("ram"))


## Turns the cab's small screen to the hopper while the packer works. False when it should show the street.
func screen(c: Camera3D, delta: float) -> bool:
	_linger = 1.6 if packing() else maxf(0.0, _linger - delta)
	var k := t.packer
	var yes := _linger > 0.0 and not t.backing and k.out < 0.05 and not k.faults.has("camera")
	_corner(yes)
	t.rig.crush.watched = yes or on
	_glow(yes or on)
	if yes:
		var s := camera()
		c.global_transform = t.global_transform * _view(s)
		c.fov = s[3]
		c.near = s[4] if s.size() > 4 else 0.05
		c.far = 12.0
	else:
		c.fov = 95.0
		c.near = 0.05
		c.far = 60.0
	return yes


## The driver has got out: the corner is put away.
func leave() -> void:
	_linger = 0.0
	if _pip:
		_pip.visible = false
		t._screen.size = SMALL
	t.rig.crush.watched = on
	_glow(on)


func rate() -> float:
	return TrashTruck.SCREEN_HZ if not (_pip and _pip.visible) else (24.0 if TrashCrush.level() > 1 else TrashTruck.SCREEN_HZ)


## Shows or puts away the picture in the corner.
func _corner(yes: bool) -> void:
	yes = yes and GameState.hopper_cam and TrashCrush.level() > 0 and not on and not t.driver.frozen
	if _pip == null:
		if not yes:
			return
		_layer = CanvasLayer.new()
		_layer.layer = 4
		add_child(_layer)
		_pip = PanelContainer.new()
		_pip.theme = UI.theme(true)
		_pip.add_theme_stylebox_override("panel", UI.box(Color(UI.DARK.SURFACE, 0.88), 8, 8, UI.DARK.LINE, 1))
		_pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 4)
		_pip.add_child(col)
		col.add_child(UI.label("Hopper camera", 15, UI.DARK.TEXT))
		var r := TextureRect.new()
		r.texture = t._screen.get_texture()
		r.custom_minimum_size = Vector2(384, 252)
		r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_child(r)
		_layer.add_child(_pip)
		_pip.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
		_pip.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		_pip.grow_vertical = Control.GROW_DIRECTION_BOTH
		_pip.offset_right = -24
		_pip.visible = false
	if _pip.visible != yes:
		_pip.visible = yes
		t._screen.size = LARGE if yes else SMALL


## A lamp in the hopper, without a shadow, for as long as somebody watches.
func _glow(yes: bool) -> void:
	if _light == null:
		if not yes:
			return
		_light = OmniLight3D.new()
		_light.omni_range = 3.0
		_light.light_energy = 1.1
		_light.light_color = Color(1.0, 0.96, 0.88)
		_light.light_specular = 0.3
		if t.p.type == "rear":
			_light.position = Vector3(0, float(t.p.floor) + 1.05, float(t.rig.q.sill.x) - 0.25)
		else:
			_light.position = Vector3(0.2, float(t.p.floor) + 1.75, float(t.p.body[0]) - 0.7)
		t.add_child(_light)
	_light.visible = yes


# ---------------------------------------------------------------- standing by

func why_not() -> String:
	var pl := GameState.player
	if pl == null:
		return "Nobody is there to watch."
	if absf(t.speed) > 0.3:
		return "Stop the truck first."
	if pl.truck != t and pl.global_position.distance_to(t.global_position) > NEAR:
		return "Go to the truck first."
	if t.p.type != "rear" and t.packer.out > 0.05:
		return "Bring the arm in first."
	if t.packer.gate > 0.05:
		return "Let the tailgate down first."
	return ""


## Looks at the hopper from one of the spots. Returns why not, or nothing.
func begin(from := 0) -> String:
	var no := why_not()
	if no != "" or on:
		return no
	on = true
	turn = Vector2.ZERO
	cam = Camera3D.new()
	cam.near = 0.04
	cam.far = 1200.0
	cam.attributes = GameState.player.cam.attributes
	t.add_child(cam)
	cam.current = true
	GameState.player.frozen = true
	t._let_go()
	_hints()
	go(from)
	t.rig.crush.watched = true
	_glow(true)
	set_process_input(true)
	return ""


func go(n: int) -> void:
	var list := spots()
	spot = posmod(n, list.size())
	turn = Vector2.ZERO
	cam.fov = list[spot][3]
	cam.near = list[spot][4] if list[spot].size() > 4 else 0.04
	# From behind the truck the street is in the picture. The others look into a steel box: what little shows past it
	# is close by, and the city behind it would be drawn for nothing.
	cam.far = 1200.0 if list[spot][0] in ["Beside the tailgate", "Straight behind"] else 90.0
	_place.text = list[spot][0]
	_aim()


func _aim() -> void:
	cam.transform = _view(spots()[spot]) * Transform3D(Basis(Vector3.UP, turn.x) * Basis(Vector3.RIGHT, turn.y), Vector3.ZERO)


func end() -> void:
	if not on:
		return
	on = false
	set_process_input(false)
	t.rig.crush.watched = false
	_glow(false)
	if is_instance_valid(cam):
		cam.queue_free()
	_hint.queue_free()
	var pl := GameState.player
	if is_instance_valid(pl):
		pl.cam.current = true
		pl.frozen = false


func _exit_tree() -> void:
	end()


func _process(_delta: float) -> void:
	# The truck rolls away, a page opens or a menu comes up: back to the player's own eyes.
	if on and (absf(t.speed) > 0.5 or not GameState.player.frozen):
		end()


func _hints() -> void:
	_hint = CanvasLayer.new()
	_hint.layer = 5
	add_child(_hint)
	var p := PanelContainer.new()
	p.theme = UI.theme(true)
	p.add_theme_stylebox_override("panel", UI.box(Color(UI.DARK.SURFACE, 0.80), 8, 12, UI.DARK.LINE, 1))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint.add_child(p)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 22)
	p.add_child(row)
	_place = UI.label("", 18, UI.DARK.TEXT, true)
	row.add_child(_place)
	for q: Array in [[Keys.title("left") + " " + Keys.title("right"), "Another view"], [Keys.title("trash_pack"), "Pack"], [Keys.title("trash_stop"), "STOP"], [Keys.title("use"), "Back"]]:
		row.add_child(Hud.cap(q[0], q[1], 16))
	p.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	p.grow_horizontal = Control.GROW_DIRECTION_BOTH
	p.grow_vertical = Control.GROW_DIRECTION_BEGIN
	p.offset_bottom = -26


func _say(no: String) -> void:
	if no != "":
		GameState.toast.emit(no, "warn")


func _input(e: InputEvent) -> void:
	if not on:
		return
	if e is InputEventMouseMotion:
		var k := 0.0016 * GameState.mouse_sensitivity
		turn.x = clampf(turn.x - e.relative.x * k, -0.45, 0.45)
		turn.y = clampf(turn.y - e.relative.y * k * (-1.0 if GameState.invert_y else 1.0), -0.35, 0.35)
		_aim()
	elif e is InputEventKey:
		if not e.pressed or e.echo:
			return
		if e.is_action("use") or e.is_action("trash_watch") or e.physical_keycode == KEY_ESCAPE:
			end()
		elif e.is_action("left"):
			go(spot - 1)
		elif e.is_action("right"):
			go(spot + 1)
		else:
			for q: Array in [["trash_pto", "pto"], ["trash_pack", "pack"], ["trash_reverse", "reverse"], ["trash_stop", "stop"]]:
				if e.is_action(q[0]):
					t._push(q[1])
	else:
		return
	get_viewport().set_input_as_handled()
