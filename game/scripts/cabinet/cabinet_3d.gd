class_name Cabinet3D
extends Node3D
## A signal cabinet in the street. The shell is always there; what is inside is built when the door
## is opened. Positions are in millimetres seen from the front: x from the left, y from the floor,
## z from the back wall. One set of parts serves every cabinet; a layout
## says where each goes.

const LAYOUT := {
	"nema_p": {"w": 1118.0, "h": 1397.0, "d": 660.0, "key": 0, "shelves": [[734, 356], [1034, 356]], "ctl": [366, 767, 86], "mmu": [859, 767, 90], "supply": [851, 1067, 80],
		"det": [53, 1067, 80], "ls": [[103, 353, 51, 16]], "fl": [914, 353, 53], "ftr": [252, 259, 62], "k1": [643, 259], "terms": [102, 147, 914], "walks": [96, 208, 128], "jumpers": [229, 205, 686], "power": [1012, 356, 328], "panel": [94, 124, 925, 483], "pouch": [53, 950], "drawer": [254, 691]},
	"nema_m": {"w": 762.0, "h": 1240.0, "d": 480.0, "key": 2, "shelves": [[700, 340], [945, 340]], "ctl": [40, 733, 60], "mmu": [470, 733, 90], "supply": [560, 978, 60],
		"det": [40, 978, 60], "ls": [[60, 505, 51, 8], [60, 345, 51, 8]], "fl": [490, 505, 53], "ftr": [490, 412, 62], "k1": [614, 345], "terms": [55, 150, 560], "walks": [480, 196, 140], "jumpers": [70, 200, 400], "power": [655, 300, 150], "panel": [50, 124, 590, 540], "pouch": [53, 850], "drawer": [0, 0]},
	"rack_332": {"w": 610.0, "h": 1676.0, "d": 762.0, "key": 0, "shelves": [[1262, 560], [1068, 560], [838, 560]], "ctl": [90, 1296, 300], "mmu": [445, 871, 330], "supply": [280, 871, 330],
		"det": [96, 1100, 330], "ls": [[96, 660, 53, 8], [96, 500, 53, 8]], "fl": [90, 875, 53], "ftr": [100, 400, 66], "k1": [500, 400], "terms": [70, 180, 470], "walks": [76, 250, 130], "jumpers": [90, 330, 420], "power": [200, 871, 440], "panel": [64, 150, 483, 690], "pouch": [40, 1000], "drawer": [0, 0]},
	# The rack of the Southwest: files across the whole width, their faces in one plane. What the others have on the back wall
	# stands `front` nearer. The output file has two rows of eight, in `order`: each walk beside the phase it goes with.
	"rack_west": {"w": 610.0, "h": 1676.0, "d": 762.0, "key": 0, "front": 260.0, "shelves": [[1262, 500]], "ctl": [63.5, 1330, 300], "mmu": [430, 556, 310], "supply": [70, 780, 315],
		"det": [70, 1115, 317], "ls": [[74, 655, 43, 8], [74, 515, 43, 8]], "order": [1, 2, 9, 3, 4, 10, 13, 14, 5, 6, 11, 7, 8, 12, 15, 16], "fl": [224, 795, 43], "ftr": [90, 412, 72], "k1": [0, 0],
		"terms": [70, 285, 470], "jumpers": [90, 366, 420], "power": [314, 776, 440], "panel": [64, 230, 483, 560], "pouch": [40, 1000], "drawer": [0, 0], "rail": [182, 985]},
}
const PINS := 93.0                  # from here down on a load switch's face are its input pins
const LED := {"flasher": 48, "supply": 52, "det": 56, "mmu": 72, "icons": 80, "ctl": 128, "surge": 132, "contactor": 134, "ftr": 135, "lamp": 141, "evp": 145, "link": 154, "ped": 155}

var site: SignalSite
var panel: FrontPanel
var kind := "nema_p"
var open := false
var locked := true
var police_open := false
var police_locked := true
var _l: Dictionary
var _door: Node3D
var _police: Node3D
var _in: Node3D
var _parts := {}
var _z := 0.0                       # while something of a front panel is built: how far it stands before the back wall
var _west := false
var uses := {}                       # the things to point at, by name, for the walk-through
var _screen: Label3D
var _cursor: Label3D
var _mm_text: Label3D
var _lcd: StandardMaterial3D
var _lcd_on: Array = []             # the screen's colour when lit, and its glow
var _keys: Array = []               # where this controller's keys are on its face
var _key_scale := 1.0
var _mm_lcd: StandardMaterial3D
var _leds := ShaderMaterial.new()
var _on := PackedFloat32Array()
var _toggles: Array = []
var _lamps: Array = []               # [material, whether it is lit]
var _batt: Label3D
var _light: OmniLight3D
var _t := 0.0
var _out_t := 0.0
var _close := true                   # somebody is near enough to see a switch move
var _speaker: AudioStreamPlayer3D
var _hum: AudioStreamPlayer3D


func _init(s: SignalSite) -> void:
	site = s
	kind = s.d.cabinet.kind if LAYOUT.has(s.d.cabinet.kind) else "nema_p"
	_l = LAYOUT[kind]
	_west = kind == "rack_west"
	panel = FrontPanel.make(s)
	_leds.shader = load("res://shaders/led.gdshader")
	_on.resize(160)
	position = Vector3(s.d.cabinet.p[0], s.d.cabinet.p[1] + 0.12, s.d.cabinet.p[2])
	var f := Vector3(s.d.cabinet.face[0], 0, s.d.cabinet.face[1])
	basis = Basis.looking_at(f, Vector3.UP)
	_shell()


# ---------------------------------------------------------------- building blocks

## Millimetres from the front view to this node's space.
func _p(x: float, y: float, z: float) -> Vector3:
	return Vector3(_l.w / 2.0 - x, y, _l.d / 2.0 - z - _z) / 1000.0


func _b(kit: Dictionary, key: String, x: float, y: float, z: float, w: float, h: float, d: float) -> void:
	Hardware.box(kit, key, Transform3D(Basis.IDENTITY, _p(x + w / 2.0, y + h / 2.0, z + d / 2.0)), Vector3(w, h, d) / 2000.0)


func _mesh(parent: Node3D, kit: Dictionary, reach := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = Hardware.commit(kit)
	if reach > 0.0:
		mi.visibility_range_end = reach
	parent.add_child(mi)
	return mi


## How far lettering stands off its face. Five kilometres from the middle of the map a position is only
## good to half a millimetre, so anything closer sinks into the face behind it.
const LIFT := 1.4


## A label on a face toward the viewer.
func _text(parent: Node3D, t: String, x: float, y: float, z: float, high: float, color := Color(0.06, 0.06, 0.06), max_w := 0.0) -> Label3D:
	var l := SignArt.text(parent, t, high / 1000.0, color, _p(x, y, z + LIFT), max_w / 1000.0)
	l.rotation.y = PI
	l.visibility_range_end = 5.0
	return l


func _use(parent: Node3D, x: float, y: float, z: float, w: float, h: float, d: float, name_: Variant, act := Callable(), hint: Variant = "") -> Usable:
	return Usable.make(parent, _p(x + w / 2.0, y + h / 2.0, z + d / 2.0), Vector3(w, h, d) / 1000.0, name_, act, hint)


## Where on a part's face the player points, in millimetres from its top left corner.
static func spot(u: Usable) -> Vector2:
	var s: Vector3 = (u.get_child(0) as CollisionShape3D).shape.size
	return Vector2(s.x / 2.0 - u.info.hit.x, s.y / 2.0 - u.info.hit.y) * 1000.0 if u.info.has("hit") else Vector2.ZERO


func _led(st: SurfaceTool, x: float, y: float, z: float, r: float, col: Color, n: int) -> void:
	for q: Array in [[-1, -1], [1, -1], [1, 1], [-1, -1], [1, 1], [-1, 1]]:
		st.set_color(col)
		st.set_uv(Vector2(q[0], q[1]))
		st.set_uv2(Vector2(n, 0))
		st.set_normal(Vector3(0, 0, -1))
		st.add_vertex(_p(x + q[0] * r, y + q[1] * r, z))


func _led_mesh(parent: Node3D, st: SurfaceTool) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = _leds
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)


static func _new_leds() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st


# ---------------------------------------------------------------- outside

## Bare metal, or the paint that goes with the poles. A few of the bare ones were painted later.
static func skin_of(s: SignalSite) -> String:
	var h := hash("%d paint" % s.id) % 100
	if s.d.style in ["black", "ornamental"]:
		return "paint_black" if h < 60 else ("paint_bronze" if h < 80 else "paint_green")
	return "paint_tan" if h < 8 else "brushed"


func _shell() -> void:
	var w: float = _l.w
	var h: float = _l.h
	var d: float = _l.d
	var kit := {}
	var skin := skin_of(site)
	_b(kit, "concrete", -140, -420, -140, w + 280, 420, d + 280)
	_b(kit, skin, 0, 0, 0, 3, h, d)
	_b(kit, skin, w - 3, 0, 0, 3, h, d)
	_b(kit, skin, 0, 0, 0, w, h, 3)
	_b(kit, skin, -18, h - 4, -10, w + 36, 40, d + 52)
	_b(kit, skin, 0, 0, d - 4, w, 145, 4)
	_b(kit, skin, 0, h - 147, d - 4, w, 147, 4)
	_b(kit, skin, 0, 145, d - 4, 25, h - 290, 4)
	_b(kit, skin, w - 25, 145, d - 4, 25, h - 290, 4)
	_mesh(self, kit, 400.0)
	var body := StaticBody3D.new()
	body.collision_layer = 2
	for side: Array in [[0, 0, 0, w, h, 40], [0, 0, 0, 30, h, d], [w - 30, 0, 0, 30, h, d], [0, h - 40, 0, w, 60, d]]:
		var cs := CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = Vector3(side[3], side[4], side[5]) / 1000.0
		cs.shape = b
		cs.position = _p(side[0] + side[3] / 2.0, side[1] + side[4] / 2.0, side[2] + side[5] / 2.0)
		body.add_child(cs)
	add_child(body)
	_door = Node3D.new()
	_door.position = Vector3(-w / 2000.0, 0, -d / 2000.0)
	add_child(_door)
	_door_outside(skin)
	_speaker = AudioStreamPlayer3D.new()
	_speaker.unit_size = 2.0
	_speaker.max_distance = 18.0
	_speaker.position = _p(w / 2, h / 2, d / 2)
	add_child(_speaker)
	_side_boxes(skin)
	if site.d.cabinet.has("service"):
		_service()


## Bolted to the sides: the generator inlet with its transfer switch, and a battery cabinet where there is one.
func _side_boxes(skin: String) -> void:
	var w: float = _l.w
	var d: float = _l.d
	var ink := Color(0.1, 0.1, 0.1) if skin in ["brushed", "paint_tan"] else Color(0.75, 0.75, 0.75)
	var f := d - 130.0
	var kit := {}
	_b(kit, skin, -240, 520, f - 190, 240, 330, 190)
	_b(kit, "dull", -222, 575, f, 204, 200, 2)
	_b(kit, "charcoal", -205, 595, f + 2, 78, 78, 22)
	for i in 3:
		_b(kit, "alu", -190 + i * 20, 628, f + 24, 6, 14, 2)
	_mesh(self, kit, 200.0)
	_text(self, "GENERATOR", -120, 808, f, 20, ink)
	var pale := Color(0.85, 0.85, 0.85)
	_text(self, "INLET", -166, 685, f + 2, 9, pale)
	_text(self, "TRANSFER", -68, 735, f + 2, 9, pale)
	_text(self, "LINE", -98, 665, f + 2, 8, pale)
	_text(self, "GEN", -38, 665, f + 2, 8, pale)
	_toggle(self, _p(-68, 665, f + 2), func() -> bool: return site.cab.inlet == "LINE")
	_lamps.append([_pilot(-190, 750, f + 2), func() -> bool: return site.cab.utility])
	_text(self, "UTILITY", -150, 750, f + 2, 8, pale)
	_lamps.append([_pilot(-190, 725, f + 2), func() -> bool: return site.cab.generator])
	_text(self, "GEN", -160, 725, f + 2, 8, pale)
	uses.inlet = _use(self, -212, 588, f, 92, 92, 40, func() -> String: return "Generator inlet" + (", generator running" if site.cab.generator else ""), func() -> void: GameState.plug_in.emit(self), func() -> String: return "Unplug it and put it back" if site.cab.generator else "Bring the generator and plug it in")
	uses.transfer = _use(self, -108, 635, f, 80, 62, 40, func() -> String: return "Transfer switch: %s" % site.cab.inlet, func() -> void:
		site.cab.inlet = "GEN" if site.cab.inlet == "LINE" else "LINE"
		play("clunk")
		GameState.deed.emit("transfer", site, site.cab.inlet), "Throw the switch")
	if site.cab.battery.is_empty():
		return
	if site.d.cabinet.get("bbs", false):
		_backup(skin)
		return
	var b := {}
	_b(b, skin, w, 150, 120, 300, 720, d - 240)
	_b(b, "dull", w + 60, 700, d - 120, 180, 70, 2)
	for i in 5:
		_b(b, "dull", w + 70, 200 + i * 26, d - 120, 160, 8, 2)
	_mesh(self, b, 200.0)
	_text(self, "BATTERY BACKUP", w + 150, 800, d - 120, 20, ink, 260)
	_batt = _text(self, "", w + 150, 735, d - 118, 17, Color(0.45, 1.0, 0.5), 170)
	_batt.shaded = false
	uses.battery = _use(self, w + 40, 660, d - 120, 220, 130, 30, func() -> String: return "Battery backup: " + _batt_words())


func _batt_words() -> String:
	var b := site.cab.battery
	if not site.cab.bbs_good():
		return "no batteries in it" if not site.cab.bbs.in else ("BYPASS" if site.cab.bypass else "BATTERY FAULT")
	var full := roundi(b.left / b.cap * 100.0)
	return "%s, %d%%%s" % ["on battery" if site.cab.source() == "battery" else ("flat" if full == 0 else "standing by"), full, ", about %d min" % ceili(b.left / 60.0) if site.cab.source() == "battery" else ""]


func _pilot(x: float, y: float, z: float) -> StandardMaterial3D:
	var mi := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 0.007
	s.height = 0.014
	mi.mesh = s
	var m := StandardMaterial3D.new()
	m.emission = Color(0.2, 1.0, 0.3)
	mi.material_override = m
	mi.position = _p(x, y, z)
	mi.visibility_range_end = 12.0
	add_child(mi)
	return m


## Things on the door sit in its own node: x from the left as before, `out` in front of its skin.
func _d(x: float, y: float, out: float) -> Vector3:
	return _p(x, y, _l.d + out) - _door.position


func _db(kit: Dictionary, key: String, x: float, y: float, out: float, w: float, h: float, d: float) -> void:
	Hardware.box(kit, key, Transform3D(Basis.IDENTITY, _d(x + w / 2.0, y + h / 2.0, out + d / 2.0)), Vector3(w, h, d) / 2000.0)


func _door_text(t: String, x: float, y: float, out: float, high: float, color: Color, inside := false, max_w := 0.0) -> Label3D:
	var l := SignArt.text(_door, t, high / 1000.0, color, _d(x, y, out - LIFT if inside else out + LIFT), max_w / 1000.0)
	l.rotation.y = 0.0 if inside else PI
	l.visibility_range_end = 6.0
	return l


func _door_use(x: float, y: float, out: float, w: float, h: float, d: float, name_: Variant, act: Callable, hint: Variant) -> Usable:
	return Usable.make(_door, _d(x + w / 2.0, y + h / 2.0, out + d / 2.0), Vector3(w, h, d) / 1000.0, name_, act, hint)


func _door_outside(skin: String) -> void:
	var w: float = _l.w
	var h: float = _l.h
	var kit := {}
	_db(kit, skin, 6, 148, 2, w - 12, h - 296, 4)
	_db(kit, skin, 6, 148, 0, 12, h - 296, 30)
	_db(kit, skin, 6, 148, 0, w - 12, 12, 30)
	_db(kit, skin, 6, h - 160, 0, w - 12, 12, 30)
	# Louvres low on the door.
	var lx := w * 0.5 - 190.0
	for i in 9:
		_db(kit, "dull", lx, 250 + i * 30, 5, 380, 9, 2)
		_db(kit, skin, lx, 259 + i * 30, 5, 380, 8, 12)
	# Handle and lock on the left, hinge on the right.
	_db(kit, "galv", 60, 640, 6, 26, 110, 34)
	_db(kit, "galv", 60, 636, 30, 100, 24, 20)
	_db(kit, "galv", 58, 778, 6, 34, 34, 10)
	for y: float in [260.0, h * 0.5, h - 270.0]:
		_db(kit, "galv", w - 16, y, 4, 14, 90, 10)
	# The police panel's recess.
	var px := w * 0.5 - 20.0
	_db(kit, "dull", px, 892, 6, 165, 145, 1)
	_mesh(_door, kit, 400.0)
	_door_text(str(site.d.name), w * 0.5, h - 205, 7.5, 20, Color(0.1, 0.1, 0.1) if skin in ["brushed", "paint_tan"] else Color(0.7, 0.7, 0.7), false, w - 200)
	_door_text("SIGNAL %04d" % (site.id + 1), w * 0.5, h - 240, 7.5, 24, Color(0.1, 0.1, 0.1) if skin in ["brushed", "paint_tan"] else Color(0.7, 0.7, 0.7))
	var tag := Node3D.new()
	tag.position = _d(w * 0.5 - 170, 1000, 8)
	tag.rotation.y = PI
	_door.add_child(tag)
	SignArt.plate(tag, 0.15, 0.10, Color(0.88, 0.60, 0.05), Color(0.02, 0.02, 0.02))
	SignArt.text(tag, "DANGER", 0.018, Color(0.02, 0.02, 0.02), Vector3(0, 0.02, 0.005))
	SignArt.text(tag, "120 VOLTS", 0.014, Color(0.02, 0.02, 0.02), Vector3(0, -0.015, 0.005))
	uses.door = _door_use(30, 630, 6, 150, 200, 50, "Cabinet door", _try_door, _door_hint)
	_police_panel(px)
	# The police door over it.
	_police = Node3D.new()
	_police.position = _d(px + 165, 892, 8)
	_door.add_child(_police)
	var pk := {}
	Hardware.box(pk, skin, Transform3D(Basis.IDENTITY, Vector3(0.0825, 0.0725, -0.012)), Vector3(0.085, 0.076, 0.003))
	Hardware.box(pk, "galv", Transform3D(Basis.IDENTITY, Vector3(0.148, 0.0725, -0.018)), Vector3(0.009, 0.009, 0.004))
	_mesh(_police, pk, 200.0)
	var l := SignArt.text(_police, "POLICE", 0.016, Color(0.05, 0.05, 0.05) if skin in ["brushed", "paint_tan"] else Color(0.75, 0.75, 0.75), Vector3(0.0825, 0.10, -0.0155))
	l.rotation.y = PI
	l.visibility_range_end = 6.0
	var u := Usable.make(_police, Vector3(0.0825, 0.0725, -0.015), Vector3(0.17, 0.15, 0.02), "Police panel door", _try_police, func() -> String:
		if police_locked:
			return "Unlock with %s" % Kit.KEYS[1] if GameState.help >= 1 else "Unlock"
		return "Close and lock" if police_open else "Open")
	u.reach = 2.0
	uses.police = u
	var body := AnimatableBody3D.new()
	body.sync_to_physics = false
	body.collision_layer = 2
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(w, h - 296, 30) / 1000.0
	cs.shape = bx
	cs.position = _d(w / 2, h / 2, -10)
	body.add_child(cs)
	_door.add_child(body)


func _police_panel(px: float) -> void:
	var c := Color(0.85, 0.85, 0.85)
	var y := 1010.0
	for s: Array in [
		["SIGNALS", "ON", "OFF", func() -> bool: return site.cab.sw.police_signals, func() -> void: site.cab.sw.police_signals = not site.cab.sw.police_signals],
		["FLASH", "AUTO", "FLASH", func() -> bool: return not site.cab.sw.police_flash, func() -> void: site.cab.sw.police_flash = not site.cab.sw.police_flash],
		["CONTROL", "AUTO", "MANUAL", func() -> bool: return not site.cab.sw.police_manual, func() -> void: site.cab.sw.police_manual = not site.cab.sw.police_manual]]:
		_door_text(s[0], px + 42, y, 7.8, 9, c)
		_door_text(s[1], px + 88, y, 7.8, 7, c)
		_door_text(s[2], px + 146, y, 7.8, 7, c)
		_toggle(_door, _d(px + 116, y, 7), s[3])
		var getter: Callable = s[3]
		var act: Callable = s[4]
		var u := _door_use(px + 60, y - 17, 7, 100, 34, 14, func() -> String: return "Police switch: %s is %s" % [s[0], s[1] if getter.call() else s[2]], func() -> void:
			act.call()
			_click()
			GameState.deed.emit("police_switch", site, s[0]), "Throw the switch")
		u.reach = 1.7
		uses["police:" + s[0]] = u
		y -= 42.0
	_door_use(px + 4, 900, 7, 40, 100, 20, "Hand button", func() -> void:
		site.ctl.advance_press = true
		_click(), func() -> String: return "Advance to the next interval" if site.cab.sw.police_manual else "Works when CONTROL is on MANUAL").reach = 1.7


## A lever that leans to the left, seen from its front, while `getter` is true. `right` turns that round.
func _toggle(parent: Node3D, at: Vector3, getter: Callable, right := false) -> void:
	var n := Node3D.new()
	n.position = at
	var kit := {}
	Hardware.tube(kit, "galv", [Vector3.ZERO, Vector3(0, 0, -0.005)], [0.008, 0.007], 12)
	Hardware.tube(kit, "alu", [Vector3.ZERO, Vector3(0, 0, -0.018), Vector3(0, 0, -0.021)], [0.0025, 0.004, 0.0025], 10)
	_mesh(n, kit, 12.0)
	parent.add_child(n)
	_toggles.append([n, getter, -1.0 if right else 1.0])


# ---------------------------------------------------------------- doors

func _door_hint() -> String:
	if open:
		return "Close the door"
	if locked:
		return "Unlock with %s" % Kit.KEYS[_l.key] if GameState.help >= 1 else "Unlock"
	return "Open the door"


## Tries the key in hand. With help on, the right one is found on the ring.
func _key_fits(which: int) -> bool:
	if GameState.help >= 2:
		Kit.key = which
	if Kit.key == which:
		return true
	GameState.toast.emit("The %s doesn't fit this lock. Press %s for the next key." % [Kit.KEYS[Kit.key], Keys.title("next_key")], "warn")
	play("rattle")
	return false


func _try_door() -> void:
	if not open and locked:
		var who: Crew = GameState.player.life if GameState.player else null
		if who and who.id == "police":
			GameState.toast.emit("Your key only fits the small police panel. This door is the signal crew's.", "warn")
			play("rattle")
			return
		if not _key_fits(_l.key):
			return
		locked = false
	set_open(not open)


func set_open(on: bool, now := false) -> void:
	open = on
	if on:
		_build_inside()
		site.ctl._note("DOOR OPEN")
		GameState.deed.emit("door_open", site, null)
	else:
		locked = true
		site.ctl._note("DOOR CLOSED")
		GameState.deed.emit("door_closed", site, null)
	play("door")
	var to := deg_to_rad(118.0) if on else 0.0
	if now:
		_door.rotation.y = to
		return
	var tw := create_tween()
	tw.tween_property(_door, "rotation:y", to, 0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if not on:
		tw.tween_callback(_clear_inside)


## What somebody else has done to its doors.
func follow(doors: Variant) -> void:
	if doors is Array:
		if doors[0] != open:
			locked = not doors[0]
			set_open(doors[0])
		if doors[1] != police_open:
			police_locked = not doors[1]
			police_open = doors[1]
			play("door")
			create_tween().tween_property(_police, "rotation:y", deg_to_rad(125.0) if police_open else 0.0, 0.4)


func _try_police() -> void:
	if police_locked:
		if not _key_fits(1):
			return
		police_locked = false
	police_open = not police_open
	if not police_open:
		police_locked = true
	play("door")
	create_tween().tween_property(_police, "rotation:y", deg_to_rad(125.0) if police_open else 0.0, 0.4)


func _clear_inside() -> void:
	if _in and not open:
		# Forget the levers in here before they go: the breakers are inside, those on the door are marked.
		_toggles = _toggles.filter(func(t: Array) -> bool: return is_instance_valid(t[0]) and not _in.is_ancestor_of(t[0]) and not t[0].has_meta("inside"))
		_in.queue_free()
		_in = null
		_parts.clear()
		_screen = null
		_mm_text = null
		for c in _door.get_children():
			if c.has_meta("inside"):
				c.queue_free()


# ---------------------------------------------------------------- inside

func _build_inside() -> void:
	if _in:
		return
	_in = Node3D.new()
	add_child(_in)
	var w: float = _l.w
	var h: float = _l.h
	var d: float = _l.d
	var kit := {}
	_b(kit, "inner", 4, 60, 4, w - 8, h - 70, 2)
	_b(kit, "inner", 4, 4, 4, 2, h - 14, d - 12)
	_b(kit, "inner", w - 6, 4, 4, 2, h - 14, d - 12)
	_b(kit, "inner", 4, h - 60, 4, w - 8, 4, d - 60)
	_b(kit, "concrete", 4, 0, 4, w - 8, 3, d - 12)
	for s: Array in _l.shelves:
		_b(kit, "alu", 6, s[0] + 26, 40, w - 12, 4, s[1])
		_b(kit, "alu", 6, s[0] + 2, 38 + s[1], w - 12, 28, 3)
	_z = _l.get("front", 0.0)
	var pn: Array = _l.panel
	_b(kit, "bare", pn[0], pn[1], 36, pn[2], pn[3], 5)
	# Conduits through the floor, with the field cables coming up out of them.
	for i in 4:
		var x := Wiring.conduit_x(_l, i)
		Hardware.tube(kit, "conduit", [_p(x, 0, 200), _p(x, 62, 200)], [0.042, 0.042], 18)
		Hardware.tube(kit, "dull", [_p(x, 62, 200), _p(x, 64, 200)], [0.038, 0.038], 14)
	var wires := MeshInstance3D.new()
	var out := _z
	_z = 0.0      # the wiring knows of the front panel itself
	wires.mesh = Wiring.build(self)
	_z = out
	_in.add_child(wires)
	# Terminal rows above the load switches.
	if kind == "nema_p":
		for row in 2:
			var y := 533.0 - row * 63.0
			_b(kit, "dull", 102, y, 41, 914, 46, 12)
			for i in 60:
				_b(kit, "alu", 106 + i * 15.1, y + 27, 53, 9, 10, 2)
				_b(kit, "alu", 106 + i * 15.1, y + 8, 53, 9, 10, 2)
	_b(kit, "copper", w - 32, 137, 368 if d > 500 else 250, 10, 170, 12)
	_b(kit, "copper", w - 32, 137, 420 if d > 500 else 300, 10, 120, 12)
	_z = 0.0
	if _west:
		_rack(kit)
	_mesh(_in, kit)
	_light = OmniLight3D.new()
	_light.position = _p(w / 2, h - 150, d - 60)
	_light.omni_range = 1.7
	_light.light_energy = 0.7
	_light.light_color = Color(0.92, 0.96, 1.0)
	_in.add_child(_light)
	_z = _l.get("front", 0.0)
	_load_bay()
	_z = 0.0
	_controller()
	_monitor()
	_shelf_units()
	if _west:
		_power_assembly()
	else:
		_power()
	_z = _l.get("front", 0.0)
	_terminals()
	_z = 0.0
	if not _west:
		_button_strip()
	_door_inside()
	_hum = AudioStreamPlayer3D.new()
	_hum.stream = Sounds.hum()
	_hum.unit_size = 0.7
	_hum.max_distance = 6.0
	_hum.position = _p(w / 2, h / 2, 100)
	_in.add_child(_hum)
	_hum.play()
	_refresh(true)


## A part in a socket: its own node, which goes when it is pulled.
func _part(key: String, item: Dictionary, type: String, build: Callable, at: Array, called: String, extra := Callable()) -> void:
	var name_ := SignalGear.say(called)
	var n := Node3D.new()
	_in.add_child(n)
	_parts[key] = [n, item]
	var kit := {}
	var st := _new_leds()
	build.call(n, kit, st)
	_mesh(n, kit)
	var m := st.commit()
	if m.get_surface_count() > 0:
		_led_mesh(n, st)
	n.visible = item.in
	var u := _use(_in, at[0], at[1], at[2], at[3], at[4], at[5], func() -> String: return name_ if item.in else name_ + " socket, empty")
	u.part = type
	uses[key] = u
	u.second = func() -> void: _swap(item, type, n, name_)
	u.second_hint = func() -> String:
		if item.in:
			return "Pull it out"
		return "Fit the %s" % Kit.low(type) if Kit.has(type) else "Needs %s from the truck" % Kit.a(type)
	u.hold = 0.8
	if extra.is_valid():
		extra.call(u)


func _swap(item: Dictionary, type: String, n: Node3D, name_: String) -> void:
	if item.in:
		if not Kit.take_out(type, item.bad.duplicate()):
			GameState.toast.emit("Your hands are full. Put something back in the truck first.", "warn")
			return
		item.in = false
		GameState.deed.emit("pulled", site, [type, name_, item.bad.duplicate()])
		item.bad = {}
	else:
		var got := Kit.draw(type)
		if got.is_empty():
			GameState.toast.emit("You need %s. Get one from the truck." % Kit.a(type), "warn")
			return
		item.in = true
		item.bad = got.bad
		GameState.deed.emit("fitted", site, [type, name_, got])
		if type.begins_with("controller") and got.new:
			# A unit off the shelf has no program for this street.
			site.ctl.prog = Controller.blank()
			for q: int in [2, 4, 6, 8]:
				site.ctl.prog.in_use[q] = true
			site.ctl.power_up()
	n.visible = item.in
	play("clunk" if item.in else "unplug")


func _load_bay() -> void:
	var rows: Array = _l.ls
	var order: Array = _l.get("order", range(1, 17))
	var slot := 0
	for row: Array in rows:
		for i in int(row[3]):
			var x: float = row[0] + i * row[2]
			var y: float = row[1]
			var c: int = order[slot]
			var kit := {}
			_b(kit, "dull", x - 2, y - 24, 41, 42, 132, 8)
			for k in 3:
				_b(kit, "alu", x + 5 + k * 11, y - 19, 49, 7, 9, 3)
			_mesh(_in, kit)
			_text(_in, str(c), x + 19, y - 33, 42, 9)
			var what := site.cab.name_of(c) if site.cab.used[c] else "spare"
			_part("ls%d" % c, site.cab.ls[c], "load_switch", func(_n: Node3D, k2: Dictionary, st: SurfaceTool) -> void:
				_b(k2, "charcoal", x, y, 50, 38, 106, 196)
				_b(k2, "alu", x + 1, y + 1, 246, 36, 104, 3)
				_b(k2, "dull", x + 13, y + 22, 249, 12, 44, 14)
				for e in 3:
					_b(k2, "alu", x + 4.3 + e * 12.7, y + 5, 250, 4, 4, 7)
					_led(st, x + 19, y + 95 - e * 9.0, 249.6, 2.6, [Hardware.RED, Hardware.YELLOW, Hardware.GREEN][e], (c - 1) * 3 + e), [x, y, 50, 38, 106, 212], "Load switch %d, %s" % [c, what], func(u: Usable) -> void:
				# The meter reads the output for the third of its face it is held to: red, yellow, green. At the foot
				# are three pins for what the controller asks of it.
				var plain: Callable = u.label
				var held := func() -> Array:
					var at := spot(u)
					return ["in", clampi(int(at.x / 12.7), 0, 2)] if at.y > PINS else ["out", clampi(int(at.y / 35.4), 0, 2)]
				u.label = func() -> String:
					if Kit.tool != "meter" or not site.cab.ls[c].in:
						return plain.call()
					var q: Array = held.call()
					return SignalGear.say("Load switch %d %sput, %s%s") % [c, q[0], ["red", "yellow", "green"][q[1]], "  (near 0 V is a call, 24 V is none)" if q[0] == "in" and site.cab.dc_v() > 5.0 else ""]
				u.info.probe = func() -> String:
					var q: Array = held.call()
					return "%s:%d:%d" % [q[0], c, q[1]])
			slot += 1
	for i in 2:
		var x: float = _l.fl[0] + i * _l.fl[2]
		var y: float = _l.fl[1]
		var spare := i == 1
		var item: Dictionary = site.cab.flasher if not spare else {"in": true, "bad": {}}
		_part("fl%d" % i, item, "flasher", func(_n: Node3D, k2: Dictionary, st: SurfaceTool) -> void:
			_b(k2, "bare", x, y, 50, 38, 106, 180)
			_b(k2, "dull", x + 13, y + 22, 230, 12, 40, 14)
			for e in 2:
				_led(st, x + 12 + e * 14, y + 92, 230.6, 2.6, Hardware.RED, LED.flasher + i * 2 + e), [x, y, 50, 38, 106, 195], "Flasher" if not spare else "Spare flasher position")
		_text(_in, "FL%d" % (i + 1), x + 19, y - 12, 42, 9)
	for i in range(1, 7):
		var x: float = _l.ftr[0] + ((i - 1) % (6 if kind != "nema_m" else 4)) * _l.ftr[2]
		var y: float = _l.ftr[1] - (66.0 * int((i - 1) / 4) if kind == "nema_m" else 0.0)
		if kind == "nema_m":
			x = _l.ftr[0] + ((i - 1) % 2) * 60.0
			y = _l.ftr[1] - ((i - 1) / 2) * 68.0 + 20.0
		var n := i
		_part("ftr%d" % i, site.cab.ftr[i], "relay", func(_n: Node3D, k2: Dictionary, st: SurfaceTool) -> void:
			_b(k2, "clear", x, y, 50, 50, 56, 76)
			_b(k2, "copper", x + 12, y + 10, 60, 24, 30, 40)
			_b(k2, "alu", x + 8, y + 8, 56, 34, 40, 4)
			_led(st, x + 25, y + 48, 126.6, 2.2, Hardware.GREEN, LED.ftr + n - 1), [x, y, 50, 50, 56, 80], "Flash transfer relay %d" % i)
		_text(_in, "K%d" % i, x + 25, y - 6, 42, 7)
	# Flash jumpers: a plug for each channel, red or yellow.
	var j: Array = _l.jumpers
	var jk := {}
	_b(jk, "dull", j[0], j[1], 41, j[2], 26, 12)
	for c in range(1, 17):
		if site.cab.used[c] and site.cab.flash_prog[c] > 0:
			_b(jk, "red" if site.cab.flash_prog[c] == 1 else "yellow", j[0] + (c - 0.75) * j[2] / 16.0, j[1] + 6, 53, j[2] / 34.0, 14, 9)
	_mesh(_in, jk)
	_use(_in, j[0], j[1], 41, j[2], 26, 24, "Flash color jumpers, by channel")


func _terminals() -> void:
	var t: Array = _l.terms
	var kit := {}
	_b(kit, "dull", t[0] - 4, t[1], 41, t[2] + 8, 36, 40)
	var cw: float = t[2] / 16.0
	for ch in 16:
		for c in 3:
			var x: float = t[0] + ch * cw + (c + 0.5) * cw / 3.0
			_b(kit, "alu", x - cw / 8.0, t[1] + 12, 81, cw / 4.0, 14, 3)
			_b(kit, ["w_red", "w_orange", "w_green"][c], x - 2, t[1] + 1, 81, 4, 9, 3)
	_mesh(_in, kit)
	for ch in 16:
		_text(_in, str(ch + 1), t[0] + (ch + 0.5) * cw, t[1] + 30.5, 81.5, 6, Color(0.9, 0.9, 0.9))
	var u := _use(_in, t[0], t[1] - 4, 80, t[2], 44, 14, "", Callable())
	uses.terms = u
	var which := func() -> Vector2i:
		var s := spot(u)
		var ch := clampi(int(s.x / cw), 0, 15)
		return Vector2i(ch + 1, clampi(int((s.x - ch * cw) / (cw / 3.0)), 0, 2))
	u.label = func() -> String:
		var q: Vector2i = which.call()
		return "Field terminal %d %s, %s%s" % [q.x, ["red", "yellow", "green"][q.y], site.cab.name_of(q.x) if site.cab.used[q.x] else "spare", "  (wires lifted)" if site.cab.lifted.has(q.x) else ""]
	u.info.probe = func() -> String:
		var q: Vector2i = which.call()
		return "field:%d:%d" % [q.x, q.y]
	u.second_hint = func() -> String: return "Reconnect the wires" if site.cab.lifted.has(which.call().x) else "Lift the field wires"
	u.hold = 0.8
	u.second = func() -> void:
		var ch: int = which.call().x
		if site.cab.lifted.has(ch):
			site.cab.lifted.erase(ch)
			GameState.deed.emit("landed", site, ch)
		else:
			var hot := 0.0
			for c in 3:
				hot = maxf(hot, site.cab.volts[ch * 3 + c])
			if hot > 60.0 and site.cab.mode == Cabinet.NORMAL:
				GameState.deed.emit("live_wire", site, ch)
				GameState.toast.emit("That terminal was live at 120 V. Switch to flash or open the breaker first.", "danger")
			site.cab.lifted[ch] = true
			GameState.deed.emit("lifted", site, ch)
		_click()


# ---------------------------------------------------------------- the controller

const KEYS := [["MAIN", "MAIN", 255, 110, 13, 8], ["SUB", "SUB", 275, 110, 13, 8], ["NEXT\nDATA", "DATA", 295, 110, 13, 8], ["NEXT\nPAGE", "PAGE", 315, 110, 13, 8],
	["\u25b2", "UP", 285, 124, 24, 8], ["\u25c4", "LEFT", 260, 138, 9, 20], ["\u25ba", "RIGHT", 310, 138, 9, 20], ["\u25bc", "DOWN", 285, 152, 24, 8], ["ENTER", "ENTER", 285, 138, 25, 13],
	["HELP", "HELP", 257, 166, 14, 8], ["STATUS", "STATUS", 285, 166, 25, 8], ["BACK", "BACK", 313, 166, 14, 8],
	["1", "1", 346, 111, 17, 12], ["2", "2", 371, 111, 17, 12], ["3", "3", 396, 111, 17, 12], ["4", "4", 346, 130, 17, 12], ["5", "5", 371, 130, 17, 12], ["6", "6", 396, 130, 17, 12],
	["7", "7", 346, 148, 17, 12], ["8", "8", 371, 148, 17, 12], ["9", "9", 396, 148, 17, 12], ["FUNC", "FUNC", 346, 166, 17, 12], ["0", "0", 371, 166, 17, 12], ["CLEAR", "CLEAR", 396, 166, 17, 12]]

## The rack unit's two keypads, in millimetres from the top left of its 483 x 178 face.
const RACK_KEYS := [["MENU", "MAIN", 272, 26, 20, 15], ["\u25b2", "UP", 296, 26, 20, 15], ["YES", "YES", 320, 26, 20, 15],
	["\u25c4", "LEFT", 272, 46, 20, 15], ["?", "HELP", 296, 46, 20, 15], ["\u25ba", "RIGHT", 320, 46, 20, 15],
	["NEXT", "PAGE", 272, 66, 20, 15], ["\u25bc", "DOWN", 296, 66, 20, 15], ["NO", "NO", 320, 66, 20, 15],
	["ESC", "CLEAR", 272, 86, 20, 15], ["ENT", "ENTER", 308, 86, 44, 15],
	["1", "1", 360, 26, 20, 15], ["2", "2", 384, 26, 20, 15], ["3", "3", 408, 26, 20, 15], ["A", "A", 432, 26, 20, 15],
	["4", "4", 360, 46, 20, 15], ["5", "5", 384, 46, 20, 15], ["6", "6", 408, 46, 20, 15], ["B", "B", 432, 46, 20, 15],
	["7", "7", 360, 66, 20, 15], ["8", "8", 384, 66, 20, 15], ["9", "9", 408, 66, 20, 15], ["C", "C", 432, 66, 20, 15],
	["D", "D", 360, 86, 20, 15], ["0", "0", 384, 86, 20, 15], ["E", "E", 408, 86, 20, 15], ["F", "F", 432, 86, 20, 15]]


func _controller() -> void:
	if site.cab.unit_kind == "rack":
		_rack_controller()
	else:
		_shelf_controller()


## A slide-in rack unit: bare aluminium face with ears and handles, a wide short screen, black keypads.
func _rack_controller() -> void:
	var o: Array = _l.ctl
	var wide := 483.0
	var high := 178.0
	var x0: float = _l.w / 2.0 - wide / 2.0 if kind in ["rack_332", "rack_west"] else o[0]
	var z: float = o[2] + 230.0
	var fx := func(x: float) -> float: return x0 + x
	var fy := func(y: float) -> float: return o[1] + high - y
	_keys = RACK_KEYS
	_key_scale = 1.0
	_lcd_on = [Color(0.50, 0.58, 0.62), Color(0.30, 0.42, 0.52)]
	_part("ctl", site.cab.unit, "controller_rack", func(n: Node3D, kit: Dictionary, st: SurfaceTool) -> void:
		var ink := Color(0.05, 0.06, 0.08)
		var pale := Color(0.92, 0.93, 0.94)
		_b(kit, "alu", x0 + 20, o[1] + 2, o[2], wide - 40, high - 4, 226)
		_b(kit, "face", x0, o[1], z - 4, wide, high, 4)
		# Handles, and the screws that hold it in the rack.
		for hx: float in [30.0, 453.0]:
			Hardware.tube(kit, "galv", [_p(fx.call(hx), fy.call(38), z), _p(fx.call(hx), fy.call(38), z + 34), _p(fx.call(hx), fy.call(140), z + 34), _p(fx.call(hx), fy.call(140), z)], [0.0045, 0.0045, 0.0045, 0.0045], 10)
		for q: Array in [[8, 14], [8, 164], [475, 14], [475, 164]]:
			Hardware.tube(kit, "galv", [_p(fx.call(q[0]), fy.call(q[1]), z), _p(fx.call(q[0]), fy.call(q[1]), z + 4)], [0.0052, 0.0048], 12)
		_b(kit, "charcoal", fx.call(46), fy.call(92), z, 206, 78, 1.0)
		_b(kit, "charcoal", fx.call(258), fy.call(98), z, 188, 86, 1.0)
		for k: Array in RACK_KEYS:
			var x: float = fx.call(k[2])
			var y: float = fy.call(k[3])
			_b(kit, "inner" if str(k[0]).length() == 1 and str(k[0]) in "0123456789" else "alu", x - k[4] / 2.0, y - k[5] / 2.0, z + 1.0, k[4], k[5], 3.0)
			_text(n, k[0], x, y, z + 4.2, 4.2 if str(k[0]).length() > 1 else 7.5, ink, k[4] - 3.0)
		_text(n, "BRELLOW", fx.call(92), fy.call(112), z, 11, Color(0.10, 0.22, 0.16))
		_text(n, "2070-L" if not _west else "RC-8", fx.call(152), fy.call(112.5), z, 8, ink)
		_text(n, "WAYFLINT 6.2", fx.call(216), fy.call(113), z, 4.5, ink)
		# Below: status lights, the auxiliary switch, ports and fuses.
		_led(st, fx.call(60), fy.call(136), z + 0.9, 2.4, Hardware.GREEN, LED.ctl)
		_text(n, "ACTIVE", fx.call(60), fy.call(143), z, 3.2, ink)
		for i in 3:
			_led(st, fx.call(82 + i * 16), fy.call(136), z + 0.9, 2.0, [Hardware.YELLOW, Hardware.YELLOW, Hardware.GREEN][i], LED.ctl + 1 + i)
			_text(n, ["TX", "RX", "CPU"][i], fx.call(82 + i * 16), fy.call(143), z, 3.2, ink)
		_b(kit, "dull", fx.call(152), fy.call(144), z, 12, 18, 2)
		_b(kit, "ivory", fx.call(155), fy.call(134), z + 2, 6, 7, 3)
		_text(n, "AUX", fx.call(158), fy.call(149), z, 3.2, ink)
		_b(kit, "alu", fx.call(186), fy.call(144), z, 22, 17, 1.5)
		_b(kit, "dull", fx.call(189), fy.call(142), z + 1.5, 16, 13, 0.6)
		_text(n, "ETHERNET", fx.call(197), fy.call(149), z, 3.2, ink)
		_b(kit, "alu", fx.call(222), fy.call(142), z, 16, 8, 1.5)
		_b(kit, "dull", fx.call(224), fy.call(140), z + 1.5, 12, 4, 0.6)
		_text(n, "DATA KEY", fx.call(230), fy.call(149), z, 3.2, ink)
		_b(kit, "blue", fx.call(225), fy.call(139), z + 2, 10, 3, 14)
		for i in 3:
			var px: float = 262.0 + i * 62.0
			_b(kit, "alu", fx.call(px), fy.call(148), z, 54, 16, 3)
			_b(kit, "dull", fx.call(px + 6), fy.call(145), z + 3, 42, 10, 0.8)
			for s: float in [3.0, 51.0]:
				Hardware.tube(kit, "galv", [_p(fx.call(px + s), fy.call(140), z + 3), _p(fx.call(px + s), fy.call(140), z + 6)], [0.002, 0.002], 8)
			_text(n, ["C50S", "SP1", "SP2"][i], fx.call(px + 27), fy.call(153), z, 3.2, ink)
		_text(n, "DISCONNECT POWER BEFORE REMOVAL", fx.call(241), fy.call(168), z, 3.4, ink)
		for i in 9:
			_b(kit, "dull", fx.call(60 + i * 8), fy.call(170), z, 4.5, 8, 0.4)
		_screen_glass(n, fx.call(149), fy.call(53), z + 1.0, 188.0, 62.0)
		_cursor = _lcd_label(n, fx.call(149), fy.call(53), z + 2.4, 182.0, 56.0, panel.w, panel.rows, Color(0.05, 0.10, 0.22))
		_screen = _lcd_label(n, fx.call(149), fy.call(53), z + 1.6, 182.0, 56.0, panel.w, panel.rows, Color(0.02, 0.04, 0.12)), [x0, o[1], o[2], wide, high, 240], "Controller", func(u: Usable) -> void:
		_key_act(u, _p(fx.call(246), fy.call(86), z + 345.0)))


## The lit glass behind a screen's letters.
func _screen_glass(n: Node3D, x: float, y: float, z: float, w: float, h: float) -> void:
	_lcd = StandardMaterial3D.new()
	_lcd.emission_enabled = true
	_lcd.roughness = 0.2
	var q := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(w / 1000.0, h / 1000.0, 0.0004)
	q.mesh = bm
	q.material_override = _lcd
	q.position = _p(x, y, z + 1.0)
	n.add_child(q)


## What is printed on a key.
func key_name(k: String) -> String:
	for q: Array in _keys:
		if q[1] == k:
			return {"UP": "up arrow", "DOWN": "down arrow", "LEFT": "left arrow", "RIGHT": "right arrow"}.get(k, str(q[0]).replace("\n", " "))
	return k


## Where something is, for the walk-through: a name from `uses`, and after a slash a key of the
## controller, "reset", or a field terminal's channel and colour. Null when it is not there now.
func point(id: String) -> Variant:
	var b := id.split("/")
	var u: Variant = uses.get(b[0])
	if u == null or not is_instance_valid(u) or not (u as Usable).is_inside_tree():
		return null
	var s: Vector3 = ((u as Usable).get_child(0) as CollisionShape3D).shape.size
	var at := Vector2(s.x, s.y) * 500.0
	if b.size() > 1:
		if b[1] == "reset":
			at = Vector2(24, 118)
		elif b[1] == "help":
			at = Vector2(53, 118)
		elif b[1] == "in":
			at = Vector2(6.3 + int(b[2]) * 12.7, 99.0)
		elif b[0] == "terms":
			var cw: float = _l.terms[2] / 16.0
			at = Vector2((int(b[1]) - 1) * cw + ((int(b[2]) + 0.5) * cw / 3.0 if b.size() > 2 else cw / 2.0), 22)
		elif b[0] == "walks":
			var i := Controller.PEDS.find(int(b[1]))
			at = Vector2(15, 25 + i * 22) if _west else Vector2((i + 0.5) * _l.walks[2] / 4.0, 17)
		else:
			for k: Array in _keys:
				if k[1] == b[1]:
					at = Vector2(k[2], k[3] / _key_scale)
	return (u as Usable).to_global(Vector3(s.x / 2.0 - at.x / 1000.0, s.y / 2.0 - at.y / 1000.0, -s.z / 2.0))


## Aim at a key and use it, or look closer from `eye`.
func _key_act(u: Usable, eye: Vector3) -> void:
	u.hint = func() -> String: return "Press %s" % _key_at(u) if _key_at(u) != "" else "Look closer"
	u.act = func() -> void:
		var k := _key_at(u)
		if k == "":
			GameState.look_closer.emit(u)
		else:
			panel.key(k)
			play("beep")
	u.view = Transform3D(Basis.looking_at(Vector3(0, 0, 1), Vector3.UP), eye)
	u.info.keys = true


func _shelf_controller() -> void:
	var o: Array = _l.ctl
	var wide := 430.0
	var high := 208.0
	_keys = KEYS
	_key_scale = 240.0 / high
	_lcd_on = [Color(0.36, 0.46, 0.05), Color(0.42, 0.55, 0.02)]
	# The panel is drawn for a 260 mm face; the connectors below the keys are folded up a little.
	var z: float = o[2] + 230.0
	var fx := func(x: float) -> float: return o[0] + x
	var fy := func(y: float) -> float: return o[1] + high - y * high / 240.0
	_part("ctl", site.cab.unit, "controller", func(n: Node3D, kit: Dictionary, st: SurfaceTool) -> void:
		_b(kit, "alu", o[0], o[1], o[2], wide, high, 226)
		_b(kit, "charcoal", o[0], o[1], z - 4, 232, high, 4)
		_b(kit, "blue", o[0] + 232, o[1] + 52, z - 4, wide - 232, high - 52, 4)
		_b(kit, "charcoal", o[0] + 232, o[1], z - 4, wide - 232, 52, 4)
		_b(kit, "white", fx.call(253), fy.call(86), z, 146, 66, 0.8)
		for q: Array in [[6, 8], [424, 8], [6, 232], [424, 232]]:
			Hardware.tube(kit, "galv", [_p(fx.call(q[0]), fy.call(q[1]), z), _p(fx.call(q[0]), fy.call(q[1]), z + 9)], [0.006, 0.006], 12)
		for i in 4:
			var c := _p(fx.call([83, 174, 266, 360][i]), fy.call(209), z)
			Hardware.tube(kit, "dull", [c, c + Vector3(0, 0, -0.012)], [0.0205, 0.0205], 22)
			Hardware.tube(kit, "alu", [c + Vector3(0, 0, -0.012), c + Vector3(0, 0, -0.030)], [0.022, 0.022], 22)
			_text(n, ["D", "C", "B", "A"][i], fx.call([83, 174, 266, 360][i]) - 30, fy.call(196), z + 0.6, 7, Color(0.85, 0.85, 0.85))
		for q: Array in [[97, 94, 31], [71, 128, 53], [98, 140, 39], [45, 133, 31]]:
			_b(kit, "alu", fx.call(q[0]) - 5, fy.call(q[1]) - q[2] / 2.0, z, 10, q[2], 5)
			_b(kit, "dull", fx.call(q[0]) - 3, fy.call(q[1]) - q[2] / 2.0 + 4, z + 5, 6, q[2] - 8, 1)
		for q: Array in [[409, 198, "AC 1A"], [409, 222, "24V 3/4A"]]:
			Hardware.tube(kit, "dull", [_p(fx.call(q[0]), fy.call(q[1]), z), _p(fx.call(q[0]), fy.call(q[1]), z + 12)], [0.007, 0.006], 14)
			_text(n, q[2], fx.call(q[0]) - 2, fy.call(q[1] - 10), z + 0.6, 3.6, Color(0.85, 0.85, 0.85))
		_text(n, "ORDMERE", fx.call(120), fy.call(28), z + 0.6, 15, Color(0.88, 0.90, 0.95))
		_text(n, "T6-140", fx.call(120), fy.call(48), z + 0.6, 10, Color(0.62, 0.76, 0.98))
		for k: Array in KEYS:
			var x: float = fx.call(k[2])
			var y: float = fy.call(k[3])
			_b(kit, "ivory", x - k[4] / 2.0, y - k[5] / 2.0, z, k[4], k[5], 3.0)
			_text(n, k[0], x, y, z + 3.3, 2.2 if "\n" in k[0] else (3.0 if str(k[0]).length() > 2 else 6.0), Color(0.05, 0.05, 0.06), k[4] - 1.5)
		_led(st, fx.call(213), fy.call(56), z + 0.8, 2.4, Hardware.GREEN, LED.ctl)
		for i in 3:
			_led(st, fx.call(30), fy.call(126 + i * 6), z + 0.8, 1.6, Hardware.RED, LED.ctl + 1 + i)
		_screen_glass(n, fx.call(326), fy.call(48), z + 0.2, 140.0, 60.5)
		_cursor = _lcd_label(n, fx.call(326), fy.call(48), z + 2.6, 137.0, 58.0, panel.w, panel.rows, Color(0.10, 0.15, 0.03))
		_screen = _lcd_label(n, fx.call(326), fy.call(48), z + 1.7, 137.0, 58.0, panel.w, panel.rows, Color(0.06, 0.09, 0.02)), [o[0], o[1], o[2], wide, high, 246], "Controller", func(u: Usable) -> void:
		_key_act(u, _p(fx.call(290), fy.call(105), z + 330.0)))


func _key_at(u: Usable) -> String:
	var s := spot(u)
	s.y *= _key_scale
	for k: Array in _keys:
		if absf(s.x - k[2]) <= k[4] / 2.0 + 1.0 and absf(s.y - k[3]) <= k[5] / 2.0 + 1.5:
			return k[1]
	return ""


func _lcd_label(n: Node3D, x: float, y: float, z: float, w: float, h: float, cols: int, rows: int, color: Color) -> Label3D:
	var l := Label3D.new()
	l.font = UI.mono_font()
	l.font_size = 40
	l.outline_size = 0
	l.modulate = color
	l.shaded = false
	l.double_sided = false
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	l.autowrap_trim_flags = 0       # or it drops blank lines and the spaces a line starts with
	l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var line := l.font.get_height(40) - 6.0
	l.line_spacing = -6.0
	l.pixel_size = h / 1000.0 / rows / line
	l.scale.x = w / 1000.0 / cols / (l.font.get_string_size("0000000000", HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x / 10.0 * l.pixel_size)
	l.position = _p(x - w / 2.0, y, z + LIFT)
	l.rotation.y = PI
	l.visibility_range_end = 5.0
	n.add_child(l)
	return l


# ---------------------------------------------------------------- the monitor

func _monitor() -> void:
	var o: Array = _l.mmu
	var h := 262.0 if kind == "nema_p" else 190.0
	var z: float = o[2] + 200.0
	var top: float = o[1] + h
	var item: Dictionary = site.cab.mmu
	_part("mmu", item, "monitor", func(n: Node3D, kit: Dictionary, st: SurfaceTool) -> void:
		_b(kit, "charcoal", o[0], o[1], o[2], 114, h, 198)
		_b(kit, "bare", o[0] + 1, o[1] + 1, z - 2, 112, h - 2, 2)
		_text(n, "HOLVANE MM-16" if not _west else "HOLVANE CM-16", o[0] + 57, top - 9, z + 0.6, 7)
		for i in 5:
			var x: float = o[0] + 13.0 + i * 22.0
			_led(st, x, top - 66, z + 0.8, 2.4, [Hardware.GREEN, Hardware.RED, Hardware.RED, Hardware.YELLOW, Hardware.YELLOW][i], LED.mmu + i)
			_text(n, ["POWER", "FAULT", "DIAG", "RX", "TX"][i], x, top - 72, z + 0.6, 3)
		for ch in 16:
			for c in 3:
				_led(st, o[0] + 9.5 + ch * 6.3, top - 82 - c * 7.0, z + 0.8, 2.0, [Hardware.RED, Hardware.YELLOW, Hardware.GREEN][c], LED.icons + ch * 3 + c)
			if ch % 2 == 0:
				_text(n, str(ch + 1), o[0] + 9.5 + ch * 6.3, top - 103, z + 0.6, 3)
		_b(kit, "red", o[0] + 12, top - 124, z, 24, 12, 5)
		_text(n, "RESET", o[0] + 24, top - 118, z + 5.5, 4, Color(0.95, 0.95, 0.95))
		_b(kit, "ivory", o[0] + 46, top - 122, z, 14, 8, 3)
		_text(n, "HELP", o[0] + 53, top - 118, z + 3.4, 3)
		for i in 2:
			Hardware.tube(kit, "alu", [_p(o[0] + 30 + i * 54, o[1] + 24, z), _p(o[0] + 30 + i * 54, o[1] + 24, z + 22)], [0.018, 0.018], 18)
		_mm_lcd = StandardMaterial3D.new()
		_mm_lcd.emission_enabled = true
		var q := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.098, 0.040, 0.0004)
		q.mesh = bm
		q.material_override = _mm_lcd
		q.position = _p(o[0] + 57, top - 37, z + 0.6)
		n.add_child(q)
		_mm_text = _lcd_label(n, o[0] + 57, top - 37, z + 1.0, 94.0, 36.0, 20, 4, Color(0.75, 0.92, 1.0)), [o[0], o[1], o[2], 114, h, 214], "Malfunction monitor", func(u: Usable) -> void:
		u.hint = func() -> String:
			var s := spot(u)
			if s.x > 10 and s.x < 38 and absf(s.y - 118) < 9: return "Press RESET"
			if s.x > 44 and s.x < 62 and absf(s.y - 118) < 8: return "Press HELP"
			return "Look closer"
		u.act = func() -> void:
			match u.hint.call():
				"Press RESET":
					GameState.deed.emit("reset", site, site.cab.fault)
					site.cab.reset()
					play("beep")
				"Press HELP":
					GameState.toast.emit(monitor_help(), "info")
					GameState.deed.emit("monitor_help", site, null)
					play("beep")
				_:
					GameState.look_closer.emit(u)
		u.view = Transform3D(Basis.looking_at(Vector3(0, 0, 1), Vector3.UP), _p(o[0] + 57, top - 66, z + 300.0)))
	var line := _use(_in, o[0] + 64, o[1] + 4, z + 12, 40, 40, 14, func() -> String: return "Controller voltage monitor line%s" % ("  (near 0 V is healthy, 24 V is not)" if Kit.tool == "meter" else ""))
	line.info.probe = func() -> String: return "cvm"
	uses.cvm = line
	# The program card stands in a slot in the monitor's face.
	var ck := Node3D.new()
	_in.add_child(ck)
	var kit := {}
	_b(kit, "pcb", o[0] + 70, top - 126, z - 30, 34, 12, 38)
	_b(kit, "ivory", o[0] + 76, top - 124, z + 8, 22, 8, 5)
	_mesh(ck, kit)
	_parts["card"] = [ck, null]
	ck.visible = item.card
	# It is marked with the signal it was made for.
	var c := site.cab
	var u := _use(_in, o[0] + 68, top - 128, z, 38, 16, 16, func() -> String: return "Program card for signal %04d%s" % [site.id + (1 if c.card_bad != "wrong" else OTHER), "" if item.card else ", not seated"])
	uses.card = u
	u.second_hint = func() -> String:
		if item.card:
			return "Pull the card"
		return {"dirty": "Clean the contacts and seat the card", "wrong": "Seat this signal's own card, %04d" % (site.id + 1)}.get(c.card_bad, "Seat the card")
	u.second = func() -> void:
		item.card = not item.card
		if item.card and c.card_bad != "":
			c.program_card()
		ck.position = Vector3.ZERO if item.card else Vector3(0, 0, -0.022)
		ck.visible = true
		GameState.deed.emit("card", site, item.card)
		play("clunk" if item.card else "unplug")
	ck.visible = true
	ck.position = Vector3.ZERO if item.card else Vector3(0, 0, -0.022)


## A signal by the shop bench: whose card it is that got into the wrong monitor.
const OTHER := 24


func monitor_help() -> String:
	return SignalGear.say(_help())


func _help() -> String:
	var b := site.cab
	match b.fault:
		"RED FAIL": return "RED FAIL: channel %s had no light on. Compare what the controller sent with what's at the terminals: check the load switch first, then the flash relay, then the wires." % b.channels_text(b.fault_ch)
		"CONFLICT": return "CONFLICT: channels %s were green or yellow together. Pull the load switch for the one that should have been red. If the voltage stays, look at the field wires. If those two may run together here, look at the program card." % b.channels_text(b.fault_ch)
		"DUAL IND": return "DUAL INDICATION: two colors at once on channel %s. A shorted load switch, or two field wires touching." % b.channels_text(b.fault_ch)
		"SHORT YELLOW": return "CLEARANCE: channel %s had a yellow under 2.7 seconds. Check the controller's timing." % b.channels_text(b.fault_ch)
		"CVM": return "CONTROLLER VOLTAGE MONITOR: the controller isn't running or isn't healthy. Check its power and its switch."
		"24V-1": return "24 VOLTS LOW: check the cabinet power supply."
		"PROGRAM CARD": return "The monitor can't read its program card. See that the card is all the way in and that its contacts are clean."
	if b.m_state != Cabinet.M_MONITOR:
		return "Wait for the start-up to finish."
	if b.m_log.is_empty():
		return "No fault now, and none stored."
	var past := b.m_log.slice(-3).map(func(e: Array) -> String: return "%02d:%02d %s%s" % [int(e[0] / 3600.0), int(e[0] / 60.0) % 60, e[1], " on " + b.channels_text(e[2]) if not e[2].is_empty() else ""])
	past.reverse()
	return "No fault now. The last ones it stored: %s." % ", ".join(past)


# ---------------------------------------------------------------- shelves and power

func _shelf_units() -> void:
	var o: Array = _l.supply
	_part("supply", site.cab.supply, "supply", func(n: Node3D, kit: Dictionary, st: SurfaceTool) -> void:
		_b(kit, "bare", o[0], o[1], o[2], 147, 147, 180)
		_b(kit, "charcoal", o[0] + 4, o[1] + 4, o[2] + 180, 139, 139, 2)
		_text(n, "CABINET POWER SUPPLY" if not _west else "24 VOLT SUPPLY", o[0] + 73, o[1] + 132, o[2] + 182.6, 6, Color(0.9, 0.9, 0.9))
		for i in 4:
			_led(st, o[0] + 30 + i * 28, o[1] + 104, o[2] + 182.8, 2.6, Hardware.GREEN, LED.supply + i)
			_text(n, ["24V DC", "12V DC", "12V AC", "LINE"][i], o[0] + 30 + i * 28, o[1] + 94, o[2] + 182.6, 4.2, Color(0.9, 0.9, 0.9))
			Hardware.tube(kit, "dull", [_p(o[0] + 30 + i * 28, o[1] + 66, o[2] + 182), _p(o[0] + 30 + i * 28, o[1] + 66, o[2] + 192)], [0.007, 0.006], 12)
		Hardware.tube(kit, "red", [_p(o[0] + 44, o[1] + 26, o[2] + 182), _p(o[0] + 44, o[1] + 26, o[2] + 194)], [0.005, 0.005], 10)
		Hardware.tube(kit, "dull", [_p(o[0] + 100, o[1] + 26, o[2] + 182), _p(o[0] + 100, o[1] + 26, o[2] + 194)], [0.005, 0.005], 10), [o[0], o[1], o[2], 147, 147, 194], "Cabinet power supply")
	var tp := _use(_in, o[0] + 26, o[1] + 12, o[2] + 190, 92, 30, 10, "24 V test point")
	tp.info.probe = func() -> String: return "24v"
	uses.tp24 = tp
	var d: Array = _l.det
	var kit := {}
	var wide := 401.0 if not _west else 470.0
	var first := 44.0 if not _west else 8.0
	_b(kit, "bare", d[0], d[1], d[2], wide, 6, 210)
	_b(kit, "bare", d[0], d[1] + 136, d[2], wide, 6, 210)
	_b(kit, "bare", d[0], d[1], d[2], 3, 142, 210)
	_b(kit, "bare", d[0] + wide - 3, d[1], d[2], 3, 142, 210)
	if not _west:
		_b(kit, "blue", d[0] + 6, d[1] + 8, d[2] + 10, 30, 125, 198)
		_text(_in, "BIU", d[0] + 21, d[1] + 120, d[2] + 209, 7, Color(0.9, 0.9, 0.95))
	else:
		_input_file(kit, first)
	_mesh(_in, kit)
	var part := site.card_part()
	var whole: bool = site.sees in ["fisheye", "puck"]
	for i in site.cards_n():
		var x: float = d[0] + first + i * 40.0
		var names := ("loops %d and %d" % [i * 2 + 1, i * 2 + 2] if site.by_phase.is_empty() else "phase %d: stop line and advance" % site.by_phase[i]) if site.sees == "loop" else str(site.sensors[i].name)
		var title: String = "Detector card" if site.sees == "loop" else Sensors.TYPES[site.sensors[i].type][3]
		_part("det%d" % (i + 1), site.cab.cards[i + 1], part, func(n: Node3D, k2: Dictionary, st: SurfaceTool) -> void:
			_b(k2, "pcb", x + 12, d[1] + 10, d[2] + 10, 3, 118, 180)
			_b(k2, {"video_card": "charcoal", "radar_card": "ivory", "hub_card": "bare"}.get(part, "alu"), x, d[1] + 8, d[2] + 190, 30, 125, 3)
			if part != "detector_card":
				var ink := Color(0.92, 0.92, 0.92) if part == "video_card" else Color(0.05, 0.05, 0.06)
				_text(n, {"video_card": "VIDEO", "radar_card": "RADAR", "hub_card": "RADIO"}[part], x + 15, d[1] + 125, d[2] + 193.4, 5, ink)
				# One light for each phase on a card that serves the whole junction.
				for c in 8 if whole else 2:
					var at := Vector2(x + (9 if c % 2 == 0 else 21), d[1] + 112 - (c / 2) * 15) if whole else Vector2(x + 15, d[1] + 110 - c * 18)
					_led(st, at.x, at.y, d[2] + 193.6, 2.2, Hardware.RED, LED.det + (c if whole else i * 2 + c))
					_text(n, str(c + 1) if whole else ["THRU", "TURN"][c], at.x, at.y - 6, d[2] + 193.4, 4, ink)
				_b(k2, "dull", x + 8, d[1] + 32, d[2] + 193, 14, 12, 4)
				_b(k2, "dull", x + 11, d[1] + 14, d[2] + 193, 8, 8, 6)
				return
			for c in 2:
				_led(st, x + 15, d[1] + 112 - c * 50, d[2] + 193.6, 2.6, Hardware.RED, LED.det + i * 2 + c)
				_text(n, str(i * 2 + 1 + c) if site.by_phase.is_empty() else "%d %s" % [site.by_phase[i], ["STOP", "ADV"][c]], x + 15, d[1] + 103 - c * 50, d[2] + 193.4, 6)
				_b(k2, "dull", x + 10, d[1] + 78 - c * 50, d[2] + 193, 10, 16, 3), [x, d[1] + 8, d[2] + 10, 30, 125, 190], "%s %d, %s" % [title, i + 1, names], func(u: Usable) -> void:
				u.hint = func() -> String: return "" if not site.cab.cards[i + 1].in else ("Plug in the monitor and see its picture" if part == "video_card" else "Plug in the laptop and see what it sees")
				u.act = func() -> void:
					if site.cab.cards[i + 1].in:
						_click()
						GameState.deed.emit("looked", site, "card%d" % (i + 1))
						GameState.detector.emit(site, i + 1))
	if not site.evp.is_empty():
		var x: float = d[0] + first + 8 * 40.0
		_part("evp", site.cab.evp, "evp_card", func(n: Node3D, k2: Dictionary, st: SurfaceTool) -> void:
			_b(k2, "pcb", x + 12, d[1] + 10, d[2] + 10, 3, 118, 180)
			_b(k2, "blue", x, d[1] + 8, d[2] + 190, 30, 125, 3)
			_text(n, "PREEMPT", x + 15, d[1] + 125, d[2] + 193.4, 5, Color(0.95, 0.95, 0.95))
			_led(st, x + 15, d[1] + 114, d[2] + 193.6, 2.2, Hardware.GREEN, LED.evp)
			var i := 0
			for q: int in site.evp:
				_led(st, x + 9, d[1] + 96 - i * 17, d[2] + 193.6, 2.6, Hardware.YELLOW, LED.evp + 1 + i)
				_text(n, "PH %d" % q, x + 20, d[1] + 96 - i * 17, d[2] + 193.4, 5, Color(0.95, 0.95, 0.95))
				i += 1
			_b(k2, "dull", x + 10, d[1] + 18, d[2] + 193, 10, 10, 4)
			_text(n, "TEST", x + 15, d[1] + 33, d[2] + 193.4, 4.5, Color(0.95, 0.95, 0.95)), [x, d[1] + 8, d[2] + 10, 30, 125, 190], "Preemption card, for fire engines", func(u: Usable) -> void:
				u.hint = func() -> String: return "Press TEST: a call on phase %d" % _test_phase() if site.cab.evp.in else ""
				u.act = func() -> void:
					if not site.cab.evp.in:
						return
					_click()
					# The test goes through the card, not past it: a dead card does nothing.
					site.evp_seen[_test_phase()] = 25.0
					GameState.deed.emit("evp_test", site, _test_phase()))
	if not site.rail.is_empty():
		_railroad()


## The street that is not green now, so that a test shows.
func _test_phase() -> int:
	for q: int in site.evp:
		if site.evp_seen.get(q, 0.0) > 0.0:
			return q
	for q: int in site.evp:
		if q not in [site.ctl.phase[0], site.ctl.phase[1]]:
			return q
	return site.evp.keys()[0]


## The relay that the railroad's circuit holds in, with its terminals.
func _railroad() -> void:
	var x: float = _l.get("rail", [742.0, 253.0])[0]
	var y: float = _l.get("rail", [742.0, 253.0])[1]
	_z = _l.get("front", 0.0)
	var kit := {}
	_b(kit, "dull", x - 6, y - 6, 41, 246, 84, 6)
	_b(kit, "dull", x + 78, y + 4, 47, 150, 36, 22)
	for i in 6:
		_b(kit, "alu", x + 86 + i * 24, y + 14, 69, 14, 14, 3)
		_b(kit, "w_blue" if i < 2 else "w_white", x + 91 + i * 24, y + 28, 69, 4, 16, 3)
	_mesh(_in, kit)
	var pale := Color(0.95, 0.75, 0.2)
	_text(_in, "RAILROAD INTERCONNECT", x + 152, y + 66, 47, 9, pale)
	_text(_in, "24 V WITH NO TRAIN", x + 152, y + 53, 47, 7, Color(0.9, 0.9, 0.9))
	_part("link", site.cab.link, "rail_relay", func(_n: Node3D, k2: Dictionary, st: SurfaceTool) -> void:
		_b(k2, "clear", x, y, 50, 56, 60, 76)
		_b(k2, "copper", x + 14, y + 10, 60, 26, 32, 40)
		_b(k2, "alu", x + 9, y + 8, 56, 38, 42, 4)
		_led(st, x + 28, y + 52, 126.6, 2.6, Hardware.GREEN, LED.link), [x, y, 50, 56, 60, 80], "Railroad interconnect relay", func(u: Usable) -> void: u.info.probe = func() -> String: return "link")
	var u := _use(_in, x + 78, y, 60, 150, 46, 26, "Railroad circuit, from the crossing's signal house")
	u.info.probe = func() -> String: return "rail"
	uses.rail = u
	_z = 0.0


func _power() -> void:
	var o: Array = _l.power
	var side := kind == "nema_p" or kind == "nema_m"
	var kit := {}
	_b(kit, "white", o[0], o[1], o[2], 90, 290 if side else 160, 30)
	_mesh(_in, kit)
	_breakers(o, 232.0 if side else 118.0, 52.0 if side else 44.0)
	if side:
		_bus_parts(o, Vector2(o[0], o[1]), Vector2(o[0], o[1]), Vector2(o[0], o[1]))


func _breakers(o: Array, top: float, step: float) -> void:
	var rows := [["MAIN", "main", "40A"], ["SIGNAL", "signal", "30A"], ["AUX", "aux", "15A"]]
	for i in 3:
		var y: float = o[1] + top - i * step
		var k: String = rows[i][1]
		_text(_in, "%s %s" % [rows[i][0], rows[i][2]], o[0] + 45, y + 33, o[2] + 30.6, 7)
		var bk := {}
		_b(bk, "dull", o[0] + 16, y, o[2] + 30, 58, 26, 22)
		_mesh(_in, bk)
		_text(_in, "OFF", o[0] + 26, y + 13, o[2] + 52.4, 6, Color(0.9, 0.9, 0.9))
		_text(_in, "ON", o[0] + 65, y + 13, o[2] + 52.4, 6, Color(0.9, 0.9, 0.9))
		_toggle(_in, _p(o[0] + 45, y + 13, o[2] + 52), func() -> bool: return site.cab.breaker[k], true)
		var u := _use(_in, o[0] + 12, y - 4, o[2] + 30, 66, 34, 40, func() -> String: return "%s breaker is %s" % [rows[i][0].capitalize(), "on" if site.cab.breaker[k] else "off"], func() -> void:
			site.cab.breaker[k] = not site.cab.breaker[k]
			GameState.deed.emit("breaker", site, [k, site.cab.breaker[k]])
			play("clunk"), "Throw the breaker")
		u.info.probe = func() -> String: return "main" if k == "main" else "filtered"
		uses["breaker:" + k] = u


## The incoming line, the relay that feeds the load switches and the surge protector, each from a corner of its own.
func _bus_parts(o: Array, l: Vector2, c: Vector2, s: Vector2) -> void:
	var lug := _use(_in, l.x + 20, l.y + 270, o[2] + 26, 50, 18, 16, "Line in from the meter")
	uses.line = lug
	lug.info.probe = func() -> String: return "line"
	_part("contactor", site.cab.contactor, "contactor", func(n: Node3D, k2: Dictionary, st: SurfaceTool) -> void:
		_b(k2, "charcoal", c.x + 6, c.y + 58, o[2] + 30, 78, 44, 50)
		_led(st, c.x + 45, c.y + 92, o[2] + 80.6, 2.6, Hardware.GREEN, LED.contactor)
		_text(n, "SIGNAL BUS", c.x + 45, c.y + 78, o[2] + 80.4, 6, Color(0.9, 0.9, 0.9)), [c.x + 6, c.y + 58, o[2] + 30, 78, 44, 52], "Signal bus contactor", func(u: Usable) -> void: u.info.probe = func() -> String: return "bus")
	_part("surge", site.cab.surge, "surge", func(n: Node3D, k2: Dictionary, st: SurfaceTool) -> void:
		_b(k2, "dull", s.x + 6, s.y + 6, o[2] + 30, 78, 46, 60)
		_led(st, s.x + 30, s.y + 42, o[2] + 90.6, 2.6, Hardware.GREEN, LED.surge)
		_led(st, s.x + 60, s.y + 42, o[2] + 90.6, 2.6, Hardware.RED, LED.surge + 1)
		_text(n, "SURGE", s.x + 45, s.y + 24, o[2] + 90.4, 7, Color(0.9, 0.9, 0.9)), [s.x + 6, s.y + 6, o[2] + 30, 78, 46, 62], "Surge protector")


# ---------------------------------------------------------------- the rack cabinet of the Southwest

## The frame, the trays of the output file and the blank panels: what does not come out.
func _rack(kit: Dictionary) -> void:
	for x: float in [54.0, 548.0]:
		_b(kit, "bare", x, 110, 494, 8, 1500, 14)
		_b(kit, "bare", x, 110, 60, 8, 1500, 14)
	var f: float = _l.front
	for row: Array in _l.ls:
		_b(kit, "bare", 64, row[1] + 110, 46 + f, 360, 4, 190)
		_b(kit, "bare", 64, row[1] - 30, 46 + f, 360, 4, 190)
	_b(kit, "bare", 422, _l.ls[1][1] - 30, 46 + f, 3, 254, 190)
	# The assembly with the power in it: a face for all that is let into it.
	_b(kit, "bare", 63.5, 770, 470, 483, 176, 6)
	for x: float in [70.0, 540.0]:
		for y: float in [778.0, 938.0, 1122.0, 1250.0]:
			Hardware.tube(kit, "galv", [_p(x, y, 508), _p(x, y, 511)], [0.0045, 0.004], 8)
	# Where a second input file would go. A signal beside a railroad has that relay here.
	if site.rail.is_empty():
		_b(kit, "bare", 63.5, 955, 500, 483, 148, 4)
		for i in 11:
			_b(kit, "dull", 74 + i * 42.5, 975, 504, 1.2, 108, 0.6)
	else:
		_b(kit, "bare", 63.5, 955, 41 + f, 483, 148, 4)
	_b(kit, "bare", 63.5, 1520, 500, 483, 88, 4)
	for i in 5:
		_b(kit, "dull", 200, 1534 + i * 14, 504, 210, 6, 1)


## The slots that are not used, and at the end the card that keeps the walk buttons' wires apart from the rest, with a
## light for each.
func _input_file(kit: Dictionary, first: float) -> void:
	var d: Array = _l.det
	for i in 11:
		if i >= site.cards_n() and i != 9 and not (i == 8 and not site.evp.is_empty()):
			_b(kit, "bare", d[0] + first + i * 40, d[1] + 8, d[2] + 188, 34, 125, 3)
	var x: float = d[0] + first + 9 * 40.0
	_b(kit, "pcb", x + 12, d[1] + 10, d[2] + 10, 3, 118, 180)
	_b(kit, "ivory", x, d[1] + 8, d[2] + 190, 30, 125, 3)
	var st := _new_leds()
	var ink := Color(0.05, 0.05, 0.06)
	_text(_in, "WALK", x + 15, d[1] + 125, d[2] + 193.4, 5, ink)
	for i in 4:
		_led(st, x + 8, d[1] + 108 - i * 22, d[2] + 193.6, 2.6, Hardware.RED, LED.ped + i)
		_text(_in, "PH %d" % Controller.PEDS[i], x + 20, d[1] + 108 - i * 22, d[2] + 193.4, 4.5, ink)
	_led_mesh(_in, st)
	uses.walks = _use(_in, x, d[1] + 8, d[2] + 10, 30, 125, 190, "")
	_button_points(uses.walks, "Walk button card", func(at: Vector2) -> int: return int((at.y - 14.0) / 22.0))


## Where the wires of the push buttons come in: a terminal for each phase that people walk with. It stands off the panel
## like the field terminals, with the lamp wires behind it.
func _button_strip() -> void:
	var q: Array = _l.walks
	var kit := {}
	_b(kit, "dull", q[0] - 3, q[1], 52, q[2] + 6, 30, 26)
	var wide: float = q[2] / 4.0
	for i in 4:
		var x: float = q[0] + i * wide
		for k in 2:
			_b(kit, "alu", x + wide * (0.18 + k * 0.4), q[1] + 9, 78, wide * 0.26, 10, 3)
			_b(kit, ["white", "charcoal"][k], x + wide * (0.18 + k * 0.4) + 2, q[1] + 1, 78, 4, 8, 3)
		_text(_in, "PB %d" % Controller.PEDS[i], x + wide / 2.0, q[1] + 24, 78.4, 5, Color(0.9, 0.9, 0.9))
	_mesh(_in, kit)
	uses.walks = _use(_in, q[0], q[1] - 2, 53, q[2], 34, 28, "")
	_button_points(uses.walks, "Button terminal", func(at: Vector2) -> int: return int(at.x / wide))


## Names the terminal under the crosshair and gives the meter its reading. `which` tells the place from the spot.
func _button_points(u: Usable, name_: String, which: Callable) -> void:
	var phase := func() -> int: return Controller.PEDS[clampi(which.call(spot(u)), 0, 3)]
	u.label = func() -> String:
		var p: int = phase.call()
		if not site.d.peds.any(func(q: Dictionary) -> bool: return q.get("button", false) and int(q.phase) == p):
			return "%s, phase %d, no buttons" % [name_, p]
		return "%s, phase %d%s" % [name_, p, "  (about %d V at rest, near 0 V is a press)" % site.rest_volts() if Kit.tool == "meter" and GameState.help >= 1 else ""]
	u.info.point = func() -> String: return "walk:%d" % phase.call()
	u.info.reading = func() -> String: return SignalSite.dc(site.call_volts(phase.call()))


## One tray with everything that has to do with power, from left to right: the supply (see _shelf_units) and the flashers,
## the breakers, the relay and the surge protector, and the switches for testing.
func _power_assembly() -> void:
	var o: Array = _l.power
	var kit := {}
	_b(kit, "white", o[0], o[1], o[2], 90, 164, 30)
	_b(kit, "dull", o[0] + 20, o[1] + 148, o[2] + 26, 50, 14, 10)
	for i in 3:
		_b(kit, "copper", o[0] + 25 + i * 15, o[1] + 151, o[2] + 36, 9, 8, 3)
	_breakers(o, 104.0, 46.0)
	var x: float = o[0] + 90.0
	_bus_parts(o, Vector2(o[0], o[1] - 122.0), Vector2(x - 2.0, o[1] + 40.0), Vector2(x - 2.0, o[1] + 14.0))
	var c := Color(0.07, 0.07, 0.07)
	for s: Array in _switches():
		var y: float = o[1] + 136.0 - 50.0 * _switches().find_custom(func(q: Array) -> bool: return q[0] == s[0])
		var at := Vector2(o[0] + 204.0, y)
		_text(_in, s[0], at.x, at.y + 17, 476, 6.5, c)
		_text(_in, s[1], at.x - 17, at.y, 476, 5, c)
		_text(_in, s[2], at.x + 17, at.y, 476, 5, c)
		_toggle(_in, _p(at.x, at.y, 476), s[3])
		_toggles[-1][0].set_meta("inside", true)
		uses["sw:" + s[0]] = _use(_in, at.x - 26, at.y - 16, 476, 52, 40, 24, func() -> String: return "%s switch: %s" % [str(s[0]).capitalize(), s[1] if s[3].call() else s[2]], func() -> void:
			s[4].call()
			_click()
			GameState.deed.emit("switch", site, [s[0], s[3].call()]), "Throw the switch")
	_mesh(_in, kit)


## The batteries' own cabinet on the side. Its door opens without a key; what is inside is built when it does.
var _b_door: Node3D
var _b_in: Node3D
var _b_shown := false              # open, as it stands here: another player may have moved it

const B := {"x": 612.0, "y": 60.0, "z": 330.0, "w": 330.0, "h": 900.0, "d": 330.0}


func _backup(skin: String) -> void:
	var kit := {}
	var front: float = B.z + B.d
	_b(kit, "concrete", B.x - 2, -420, B.z - 60, B.w + 60, 478, B.d + 120)
	_b(kit, skin, B.x, B.y, B.z, 3, B.h, B.d)
	_b(kit, skin, B.x + B.w - 3, B.y, B.z, 3, B.h, B.d)
	_b(kit, skin, B.x, B.y, B.z, B.w, B.h, 3)
	_b(kit, skin, B.x, B.y, B.z, B.w, 3, B.d)
	_b(kit, skin, B.x, B.y + B.h - 3, B.z, B.w + 10, 16, B.d + 20)
	_mesh(self, kit, 300.0)
	var ink := Color(0.1, 0.1, 0.1) if skin in ["brushed", "paint_tan"] else Color(0.75, 0.75, 0.75)
	_b_door = Node3D.new()
	_b_door.position = _p(B.x + B.w, 0, front)
	add_child(_b_door)
	var on := func(x: float, y: float, out: float) -> Vector3: return _p(x, y, front + out) - _b_door.position
	var dk := {}
	var plate := func(key: String, x: float, y: float, out: float, w: float, h: float, d: float) -> void: Hardware.box(dk, key, Transform3D(Basis.IDENTITY, on.call(x + w / 2.0, y + h / 2.0, out + d / 2.0)), Vector3(w, h, d) / 2000.0)
	plate.call(skin, B.x, B.y, 0.0, B.w, B.h - 4.0, 4.0)
	for i in 6:
		plate.call("dull", B.x + 80, B.y + 90 + i * 26, 4.0, 170, 8, 2)
	plate.call("galv", B.x + 24, B.y + 470, 4.0, 22, 80, 22)
	_mesh(_b_door, dk, 200.0)
	var l := SignArt.text(_b_door, "BATTERY BACKUP", 0.020, ink, on.call(B.x + B.w / 2.0, B.y + 760, 4.0 + LIFT), 0.26)
	l.rotation.y = PI
	l.visibility_range_end = 6.0
	# A small window, so that it can be read without opening it.
	_batt = SignArt.text(_b_door, "", 0.017, Color(0.45, 1.0, 0.5), on.call(B.x + B.w / 2.0, B.y + 700, 6.0 + LIFT), 0.20)
	_batt.rotation.y = PI
	_batt.shaded = false
	_batt.visibility_range_end = 6.0
	var wk := {}
	Hardware.box(wk, "dull", Transform3D(Basis.IDENTITY, on.call(B.x + B.w / 2.0, B.y + 700, 5.0)), Vector3(0.115, 0.026, 0.001))
	_mesh(_b_door, wk, 60.0)
	var u := Usable.make(_b_door, on.call(B.x + B.w / 2.0, B.y + B.h / 2.0, 14.0), Vector3(B.w, B.h, 24.0) / 1000.0, func() -> String: return "Battery cabinet: " + _batt_words(), func() -> void: open_backup(not site.cab.bbs_open), func() -> String: return "Close it" if site.cab.bbs_open else "Open it")
	uses.battery = u
	uses.bbs_door = u
	if site.cab.bbs_open:
		open_backup(true, true)


func open_backup(on: bool, now := false) -> void:
	if _b_door == null:
		return
	site.cab.bbs_open = on
	_b_shown = on
	if on and _b_in == null:
		_backup_inside()
	var to := deg_to_rad(112.0) if on else 0.0
	if now:
		_b_door.rotation.y = to
		return
	play("door")
	var t := create_tween()
	t.tween_property(_b_door, "rotation:y", to, 0.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if not on:
		t.tween_callback(func() -> void:
			if _b_in and not site.cab.bbs_open:
				_toggles = _toggles.filter(func(q: Array) -> bool: return is_instance_valid(q[0]) and not _b_in.is_ancestor_of(q[0]))
				_b_in.queue_free()
				_b_in = null
				for k: String in ["bbs", "bbs_unit", "bypass"]:
					uses.erase(k))


func _backup_inside() -> void:
	_b_in = Node3D.new()
	add_child(_b_in)
	var c := site.cab
	var pale := Color(0.88, 0.88, 0.88)
	var kit := {}
	var x: float = B.x + 14.0
	var top: float = B.y + 640.0
	var z: float = B.z + 20.0
	_b(kit, "bare", x, B.y + 300, z, B.w - 28, 4, 290)
	_b(kit, "bare", x, B.y + 40, z, B.w - 28, 4, 290)
	# The inverter, and beside it the switch that takes it out of the way.
	_b(kit, "charcoal", x, top, z, 200, 170, 250)
	for i in 7:
		_b(kit, "dull", x + 14 + i * 9, top + 18, z + 250, 4, 60, 1)
	_b(kit, "bare", x + 212, top, z, 88, 170, 250)
	_mesh(_b_in, kit)
	_text(_b_in, "DUSKHOLD 1100", x + 100, top + 156, z + 250, 9, pale)
	_text(_b_in, "BYPASS", x + 256, top + 150, z + 250, 9, Color(0.05, 0.05, 0.05))
	_text(_b_in, "NORMAL", x + 234, top + 60, z + 250, 6.5, Color(0.05, 0.05, 0.05))
	_text(_b_in, "BYPASS", x + 279, top + 60, z + 250, 6.5, Color(0.05, 0.05, 0.05))
	var screen := _text(_b_in, "", x + 100, top + 112, z + 251, 11, Color(0.55, 0.9, 1.0), 176)
	screen.shaded = false
	var glass := {}
	_b(glass, "dull", x + 10, top + 86, z + 250, 180, 52, 1)
	_mesh(_b_in, glass)
	screen.set_meta("lines", true)
	_b_in.set_meta("screen", screen)
	uses.bbs_unit = _use(_b_in, x, top, z, 200, 170, 256, func() -> String: return "Backup inverter: " + _batt_words())
	_toggle(_b_in, _p(x + 256, top + 90, z + 250), func() -> bool: return not c.bypass)
	uses.bypass = _use(_b_in, x + 214, top + 4, z + 250, 84, 160, 30, func() -> String: return "Backup switch: %s" % ("BYPASS" if c.bypass else "NORMAL"), func() -> void:
		c.bypass = not c.bypass
		play("clunk")
		GameState.deed.emit("bypass", site, c.bypass), "Turn the switch")
	# Four batteries in two layers. They go in and out as one set.
	var n := Node3D.new()
	_b_in.add_child(n)
	var bk := {}
	for i in 4:
		var bx := x + 6 + (i % 2) * 148
		var by: float = B.y + (46 if i < 2 else 306)
		_b(bk, "charcoal", bx, by, z + 40, 138, 200, 220)
		_b(bk, "dull", bx + 2, by + 200, z + 44, 134, 8, 212)
		for t in 2:
			_b(bk, "red" if t == 0 else "w_black", bx + 18 + t * 78, by + 206, z + 226, 24, 14, 24)
	for by: float in [B.y + 262.0, B.y + 522.0]:
		Hardware.tube(bk, "w_black", [_p(x + 114, by, z + 240), _p(x + 134, by + 14, z + 244), _p(x + 176, by + 14, z + 244), _p(x + 184, by, z + 240)], [0.006, 0.006, 0.006, 0.006], 8)
	Hardware.tube(bk, "w_red", [_p(x + 36, B.y + 526, z + 240), _p(x + 20, B.y + 580, z + 244), _p(x + 30, top + 4, z + 246)], [0.006, 0.006, 0.006], 8)
	_mesh(n, bk)
	for i in 4:
		_text(n, "12 V", x + 75 + (i % 2) * 148, B.y + (150 if i < 2 else 410), z + 260, 15, pale)
	n.visible = c.bbs.in
	_b_in.set_meta("batteries", n)
	var name_ := "Backup batteries"
	var u := _use(_b_in, x, B.y + 40, z + 30, B.w - 28, 500, 250, func() -> String: return name_ if c.bbs.in else "Battery shelves, empty")
	u.part = "bbs"
	uses.bbs = u
	u.info.probe = func() -> String: return "string"
	u.hold = 2.0
	u.second_hint = func() -> String:
		if not c.bypass:
			return "Turn the switch to BYPASS first"
		if c.bbs.in:
			return "Take the batteries out"
		return "Put in the new batteries" if Kit.has("bbs") else "Needs %s from the truck" % Kit.a("bbs")
	u.second = func() -> void:
		if not c.bypass:
			GameState.toast.emit("The inverter is still on these batteries. Turn the switch to BYPASS first.", "warn")
			return
		_swap(c.bbs, "bbs", n, name_)
		if c.bbs.in and c.bbs.bad.is_empty() and not c.battery.is_empty():
			c.battery.left = c.battery.cap


## The meter in a pedestal of its own, a few steps along the walk.
func _service() -> void:
	var s: Array = site.d.cabinet.service
	var n := Node3D.new()
	add_child(n)
	n.transform = transform.affine_inverse() * Transform3D(basis, Vector3(s[0], s[1], s[2]))
	var kit := {}
	var put := func(key: String, at: Vector3, half: Vector3) -> void: Hardware.box(kit, key, Transform3D(Basis.IDENTITY, at), half)
	put.call("concrete", Vector3(0, -0.17, 0), Vector3(0.31, 0.28, 0.31))
	put.call("alu", Vector3(0, 0.65, 0), Vector3(0.205, 0.60, 0.21))
	put.call("alu", Vector3(0, 1.262, -0.01), Vector3(0.22, 0.012, 0.235))
	# The door of the breakers below, the meter behind its window above. The front is -Z, as on the cabinet.
	put.call("dull", Vector3(0, 0.845, -0.2105), Vector3(0.196, 0.002, 0.001))
	put.call("galv", Vector3(0.155, 0.55, -0.222), Vector3(0.012, 0.035, 0.012))
	put.call("dull", Vector3(0, 1.04, -0.2105), Vector3(0.125, 0.125, 0.001))
	Hardware.tube(kit, "galv", [Vector3(0, 1.04, -0.205), Vector3(0, 1.04, -0.235)], [0.092, 0.092], 20)
	Hardware.tube(kit, "white", [Vector3(0, 1.04, -0.235), Vector3(0, 1.04, -0.262)], [0.080, 0.078], 20)
	put.call("dull", Vector3(0, 1.065, -0.2625), Vector3(0.045, 0.016, 0.001))
	_mesh(n, kit, 300.0)
	var text := func(t: String, at: Vector3, high: float, c: Color) -> void:
		var l := SignArt.text(n, t, high, c, at)
		l.rotation.y = PI
		l.visibility_range_end = 6.0
	text.call("%05d" % (10000 + (site.id * 7717) % 89999), Vector3(0, 1.065, -0.2655), 0.022, Color(0.75, 0.85, 0.75))
	text.call("SIGNAL SERVICE", Vector3(0, 0.79, -0.2135), 0.020, Color(0.1, 0.1, 0.1))
	text.call("120 / 240 VOLTS", Vector3(0, 0.755, -0.2135), 0.014, Color(0.1, 0.1, 0.1))
	var u := Usable.make(n, Vector3(0, 0.95, -0.22), Vector3(0.42, 0.62, 0.10), func() -> String: return "Meter pedestal: %s" % ("the power company's side is live" if site.cab.utility else "no power from the street"))
	u.info.probe = func() -> String: return "service"
	uses.service = u
	var body := StaticBody3D.new()
	body.collision_layer = 2
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(0.40, 1.25, 0.40)
	cs.shape = bx
	cs.position.y = 0.63
	body.add_child(cs)
	n.add_child(body)


## The technician's own switches: [name, what it says on the left, on the right, whether it is to the left, throw it].
func _switches() -> Array:
	var stops := ["AUTO", "STOP", "RUN"]
	return [
		["CONTROLLER", "ON", "OFF", func() -> bool: return site.cab.sw.controller, func() -> void: site.cab.sw.controller = not site.cab.sw.controller],
		["STOP TIME", "AUTO", "STOP", func() -> bool: return site.cab.sw.stop_time == "AUTO", func() -> void: site.cab.sw.stop_time = stops[(stops.find(site.cab.sw.stop_time) + 1) % 2]],
		["SIGNALS", "AUTO", "FLASH", func() -> bool: return not site.cab.sw.flash, func() -> void: site.cab.sw.flash = not site.cab.sw.flash]]


func _door_inside() -> void:
	var w: float = _l.w
	var before := _door.get_child_count()
	var toggles_before := _toggles.size()
	var kit := {}
	var sx := w * 0.5 - 200.0
	if not _west:
		_db(kit, "alu", sx, 892, -70, 170, 145, 68)
	_db(kit, "alu", w * 0.5 - 20, 892, -70, 165, 145, 68)
	_db(kit, "alu", 60, 653, -26, w - 200, 90, 24)
	_db(kit, "filter", w * 0.5 - 200, 239, -40, 400, 290, 38)
	_db(kit, "white", _l.pouch[0], _l.pouch[1], -10, 200 if w < 1000 else 260, 216, 6)
	_mesh(_door, kit)
	if not _west:
		var loom := MeshInstance3D.new()
		loom.mesh = Wiring.door(self)
		_door.add_child(loom)
	var c := Color(0.07, 0.07, 0.07)
	var y := 1012.0
	for s: Array in _switches() if not _west else []:
		# Seen from inside, left and right are the other way round.
		_door_text(s[0], sx + 128, y, -70.6, 8, c, true)
		_door_text(s[1], sx + 72, y, -70.6, 7, c, true)
		_door_text(s[2], sx + 20, y, -70.6, 7, c, true)
		var getter: Callable = s[3]
		var act: Callable = s[4]
		var n := Node3D.new()
		n.position = _d(sx + 46, y, -70)
		n.rotation.y = PI
		_door.add_child(n)
		_toggle(n, Vector3.ZERO, getter)
		uses["sw:" + s[0]] = _door_use(sx + 6, y - 18, -90, 100, 36, 22, func() -> String: return "%s switch: %s" % [str(s[0]).capitalize(), s[1] if getter.call() else s[2]], func() -> void:
			act.call()
			_click()
			GameState.deed.emit("switch", site, [s[0], getter.call()]), "Throw the switch")
		y -= 44.0
	_door_text("SIGNAL PLAN", _l.pouch[0] + 110, _l.pouch[1] + 180, -11, 12, c, true)
	_door_text("+ TIMING SHEET", _l.pouch[0] + 110, _l.pouch[1] + 158, -11, 9, c, true)
	_door_text("+ LOG BOOK", _l.pouch[0] + 110, _l.pouch[1] + 140, -11, 9, c, true)
	uses.papers = _door_use(_l.pouch[0], _l.pouch[1], -62, 220, 216, 50, "Papers: signal plan, timing sheet, log book", func() -> void: GameState.paper.emit(site), "Read")
	var filt := _door_use(w * 0.5 - 200, 239, -44, 400, 290, 44, func() -> String: return "Air filter, %s" % ("gray with dust" if site.dusty else "clean"), Callable(), "")
	filt.hold = 1.0
	filt.second_hint = func() -> String: return "" if not site.dusty else ("Change the filter" if Kit.has("filter") else "Needs an air filter from the truck")
	filt.second = func() -> void:
		if not site.dusty:
			return
		if Kit.draw("filter").is_empty():
			GameState.toast.emit("You need an air filter. Get one from the truck.", "warn")
			return
		site.dusty = false
		_click()
		GameState.deed.emit("filter", site, null)
	uses.filter = filt
	for i in range(before, _door.get_child_count()):
		_door.get_child(i).set_meta("inside", true)
	for i in range(toggles_before, _toggles.size()):
		_toggles[i][0].set_meta("inside", true)


# ---------------------------------------------------------------- every frame

func play(what: String) -> void:
	_speaker.stream = Sounds.small(what)
	_speaker.play()


func _click() -> void:
	play("click")


func _process(delta: float) -> void:
	_out_t -= delta
	# Shut and with nobody at it, a look four times a second is enough.
	if _in == null and not _close and _out_t > 0.0:
		return
	for t: Array in _toggles:
		if not is_instance_valid(t[0]):
			continue
		var to: float = (-0.6 if t[1].call() else 0.6) * t[2]
		var now: float = t[0].rotation.y
		if absf(now - to) > 0.001:
			t[0].rotation = Vector3(0, lerp_angle(now, to, minf(1.0, delta * 22.0) if _close else 1.0), 0)
	if _out_t <= 0.0:
		_out_t = Dice.looks.randf_range(0.2, 0.3)     # not all of them in one frame
		var cam := get_viewport().get_camera_3d()
		_close = cam == null or cam.global_position.distance_squared_to(global_position) < 400.0
		for q: Array in _lamps:
			var on: bool = q[1].call()
			q[0].emission_enabled = on
			q[0].albedo_color = Color(0.2, 1.0, 0.3) if on else Color(0.04, 0.09, 0.05)
		if _batt:
			var c := site.cab
			var full := roundi(c.battery.left / c.battery.cap * 100.0)
			_batt.modulate = Color(0.45, 1.0, 0.5) if c.bbs_good() else Color(1.0, 0.45, 0.25)
			_batt.text = ("BYPASS" if c.bypass else "BATTERY FAULT") if not c.bbs_good() else "ON BATT %d%%" % full if c.source() == "battery" else ("" if full == 0 and not c.utility else "READY %d%%" % full)
		# Another player may have been at the batteries.
		if _b_door and _b_shown != site.cab.bbs_open:
			open_backup(site.cab.bbs_open)
		if _b_in:
			_b_in.get_meta("batteries").visible = site.cab.bbs.in
			_b_in.get_meta("screen").text = _batt.text + "\n%s V" % ("%.1f" % site.cab.read("string"))
	if _in == null:
		return
	_t -= delta
	panel.tick(delta)
	if _t <= 0.0:
		_t = 0.05
		_refresh()


func _refresh(all := false) -> void:
	var b := site.cab
	var ctl_on := b.controller_on()
	var dc := b.dc_v() > 18.0
	for ch in range(1, 17):
		for c in 3:
			_on[(ch - 1) * 3 + c] = 1.0 if ctl_on and dc and b.used[ch] and b.ls[ch].in and site.ctl.out[ch] & (1 << c) else 0.0
	var live: bool = b.filtered_v() > 80.0
	var flash := b._flash_t < 0.5
	_on[LED.flasher] = 1.0 if live and (flash or b.flasher.bad.has("stuck1")) and not b.flasher.bad.has("1") else 0.0
	_on[LED.flasher + 1] = 1.0 if live and (not flash or b.flasher.bad.has("stuck2")) and not b.flasher.bad.has("2") else 0.0
	for i in 4:
		_on[LED.supply + i] = 1.0 if live and (i == 3 or dc) else (0.25 if live and b.dc_v() > 4.0 else 0.0)
	var whole: bool = site.sees in ["fisheye", "puck"]
	for i in 16:
		_on[LED.det + i] = 1.0 if live and not b.cards[1 if whole else i / 2 + 1].bad.has("dead") and site.card_lights[i].any(func(q: int) -> bool: return site.ctl.detectors[q].on) else 0.0
	var mon: bool = live and not b.mmu.bad.has("dead")
	_on[LED.mmu] = 1.0 if mon else 0.0
	_on[LED.mmu + 1] = 1.0 if mon and b.m_state == Cabinet.M_FAULT else 0.0
	_on[LED.mmu + 2] = 1.0 if live and b.mmu.bad.has("dead") else 0.0
	_on[LED.mmu + 3] = 1.0 if mon and ctl_on and int(b.t * 10.0) % 2 == 0 else 0.0
	_on[LED.mmu + 4] = 1.0 if mon and ctl_on and int(b.t * 10.0) % 2 == 1 else 0.0
	var v := b.fault_volts if b.m_state == Cabinet.M_FAULT else b.volts
	for ch in range(1, 17):
		for c in 3:
			var x := 1.0 if mon and v[ch * 3 + c] > 60.0 else 0.0
			if mon and b.m_state == Cabinet.M_FAULT and ch in b.fault_ch and int(Dice.msec() / 250) % 2 == 0:
				x = 0.35 if x == 0.0 else 0.3
			_on[LED.icons + (ch - 1) * 3 + c] = x
	_on[LED.ctl] = 1.0 if ctl_on else 0.0
	for i in 3:
		_on[LED.ctl + 1 + i] = 1.0 if ctl_on and hash(int(b.t * 8.0) + i * 17) % 3 == 0 else 0.0
	_on[LED.surge] = 1.0 if live and not b.surge.bad.has("dead") else 0.0
	_on[LED.surge + 1] = 1.0 if live and b.surge.bad.has("dead") or b.surge.bad.has("short") else 0.0
	_on[LED.contactor] = 1.0 if b.bus_v() > 60.0 else 0.0
	_on[LED.evp] = 1.0 if live and not b.evp.bad.has("dead") else 0.0
	var ei := 0
	for q: int in site.evp:
		ei += 1
		_on[LED.evp + ei] = 1.0 if live and not b.evp.bad.has("dead") and site.evp_calls(q) else 0.0
	_on[LED.link] = 1.0 if live and not site.rail.is_empty() and not site.rail.call and not b.link.bad.has("open") else 0.0
	if _west:
		for i in 4:
			_on[LED.ped + i] = 1.0 if live and b.dc_v() > 5.0 and site.call_volts(Controller.PEDS[i]) < 8.0 else 0.0
	for i in 6:
		_on[LED.ftr + i] = 1.0 if b.mode == Cabinet.NORMAL else 0.0
	_leds.set_shader_parameter("on", _on)
	_light.visible = b.main_v() > 80.0 and b.breaker.aux
	_hum.volume_db = 0.0 if live else -60.0
	for k: String in _parts:
		if _parts[k][1] != null:
			_parts[k][0].visible = _parts[k][1].in
	if _screen:
		_lcd.albedo_color = _lcd_on[0] if ctl_on else Color(0.17, 0.20, 0.10)
		_lcd.emission = _lcd_on[1]
		_lcd.emission_energy_multiplier = 0.9 if ctl_on else 0.0
		if ctl_on and not b.unit.bad.has("screen"):
			var rows := panel.lines()
			var cur := panel.cursor_at()
			var blink := int(Dice.msec() / 350) % 3 != 0
			if cur.z > 0 and blink:
				# The field under the cursor is shown reversed, as a real unit's is.
				var under := PackedStringArray()
				for i in panel.rows:
					under.append(" ".repeat(panel.w))
				under[cur.y] = (" ".repeat(cur.x) + "\u2588".repeat(cur.z)).rpad(panel.w)
				_cursor.text = "\n".join(under)
				_cursor.modulate = Color(0.10, 0.15, 0.03, 0.35) if site.cab.unit_kind == "shelf" else Color(0.05, 0.10, 0.22, 0.35)
			else:
				_cursor.text = ""
			_screen.text = "\n".join(rows)
		else:
			_screen.text = ""
			_cursor.text = ""
	if _mm_text:
		_mm_lcd.albedo_color = Color(0.03, 0.06, 0.16)
		_mm_lcd.emission = Color(0.03, 0.09, 0.32)
		_mm_lcd.emission_energy_multiplier = 1.0 if mon else 0.0
		var rows := PackedStringArray()
		for s in b.screen():
			rows.append(s.left(20).rpad(20))
		_mm_text.text = "\n".join(rows) if mon else ""
