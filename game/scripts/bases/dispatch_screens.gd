class_name DispatchScreens
extends Control
## What is on the screens of the dispatch floor, drawn once in a while into one picture that every glass there shows a
## part of: the calls, the units, the map, the radio channels, the telephones and the weather.

const SIZE := Vector2i(2048, 1152)
const TILE := {"calls": Rect2(0, 0, 768, 448), "map": Rect2(768, 0, 768, 448), "radio": Rect2(0, 448, 512, 320), "phones": Rect2(512, 448, 512, 320), "units": Rect2(1024, 448, 512, 320), "weather": Rect2(1536, 448, 512, 320), "clock": Rect2(1536, 0, 512, 128), "system": Rect2(1536, 128, 512, 320), "city": Rect2(0, 768, 1024, 384), "log": Rect2(1024, 768, 1024, 384)}
const BACK := Color("121417")
const LINE := Color("353b43")
const TEXT := Color("e2e5e8")
const DIM := Color("8f969e")
const RED := Color("e5484d")
const AMBER := Color("e8c534")
const GREEN := Color("3fb56b")
const BLUE := Color("4c9be8")
const ACCENT := Color("ff8a2a")

var main: Node
var _font: Font = ThemeDB.fallback_font
var _drawn := {}                    # metres across: the streets of that map


func _init(m: Node) -> void:
	main = m
	size = Vector2(SIZE)
	_font = UI.body_font(true)


func _t(at: Vector2, text: String, s := 20, c := TEXT, w := -1.0) -> void:
	draw_string(_font, at, text, HORIZONTAL_ALIGNMENT_LEFT, w, s, c)


func _head(r: Rect2, title: String, c := ACCENT) -> void:
	draw_rect(r, BACK)
	draw_rect(Rect2(r.position, Vector2(r.size.x, 34)), Color("1e2227"))
	draw_rect(Rect2(r.position, Vector2(8, 34)), c)
	_t(r.position + Vector2(20, 25), title, 21)


func _streets() -> Array:
	var out := []
	for p: Premises.Place in main.premises.places:
		out.append(str(p.d.address))
	return out if not out.is_empty() else ["Main Street"]


func _draw() -> void:
	var clock := 36000.0
	var g: Game = main.dress.game
	if g:
		clock = g.signals.clock
	var where := _streets()
	draw_rect(Rect2(Vector2.ZERO, Vector2(SIZE)), Color.BLACK)
	_calls(TILE.calls, clock, where, g)
	_map(TILE.map, 1500.0, true)
	_map(TILE.city, 3600.0, false)
	_radio(TILE.radio)
	_phones(TILE.phones, where)
	_units(TILE.units)
	_weather(TILE.weather)
	_system(TILE.system)
	_log(TILE.log, clock, g)
	var r: Rect2 = TILE.clock
	draw_rect(r, Color("090a0c"))
	draw_string(_font, r.position + Vector2(0, 98), Hud.clock(clock), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 92, RED)


const CALLS := [["1", "MEDICAL", "M2 E1"], ["2", "ALARM SOUNDING", "E2 L2"], ["2", "CRASH, NO INJURY", "214"], ["3", "TRAFFIC SIGNAL OUT", "DPW"], ["3", "WIRE DOWN", "E3"], ["3", "NOISE", "221"], ["4", "PARKING", "-"], ["4", "FOUND PROPERTY", "-"], ["2", "LIFT ASSIST", "E4"]]


func _calls(r: Rect2, clock: float, where: Array, g: Game) -> void:
	_head(r, "CALLS PENDING AND ACTIVE")
	for q: Array in [[16, "PRI"], [70, "TIME"], [160, "NATURE"], [420, "ADDRESS"], [672, "UNITS"]]:
		_t(r.position + Vector2(q[0], 60), q[1], 16, DIM)
	var rows := []
	if g:
		for q: Array in g.watch.log.slice(0, 2):
			rows.append(["1", "FIRE ALARM", str(q[1]).get_slice(" from ", 1).get_slice(".", 0) if " from " in str(q[1]) else str(q[1]), "E2 L2", q[0]])
	for i in CALLS.size():
		rows.append([CALLS[i][0], CALLS[i][1], where[(i * 3 + 1) % where.size()], CALLS[i][2], clock - 260.0 - i * 410.0])
	for i in mini(rows.size(), 9):
		var y := r.position.y + 72 + i * 41.0
		var q: Array = rows[i]
		var c: Color = {"1": RED, "2": AMBER, "3": BLUE, "4": DIM}[q[0]]
		draw_rect(Rect2(r.position.x + 6, y, r.size.x - 12, 37), Color(c, 0.22 if i < 2 else 0.10))
		draw_rect(Rect2(r.position.x + 12, y + 6, 32, 25), c)
		_t(Vector2(r.position.x + 21, y + 26), q[0], 21, Color.BLACK)
		_t(Vector2(r.position.x + 62, y + 26), Hud.clock(fposmod(q[4], 86400.0)), 19, TEXT, 96)
		_t(Vector2(r.position.x + 160, y + 26), q[1], 19, TEXT, 252)
		_t(Vector2(r.position.x + 420, y + 26), q[2], 19, TEXT, 246)
		_t(Vector2(r.position.x + 672, y + 26), q[3], 19, GREEN, 90)


## The streets of a map as pairs of points, the small ones and then the large. They do not change, and the whole
## city's take too long to work out each time the screens are drawn.
static func lines(net: Dictionary, mid: Vector2, s: float, c: Vector2, box: Rect2) -> Array:
	var out := [PackedVector2Array(), PackedVector2Array()]
	for e: Dictionary in net.edges:
		var big := int(e.cls in ["major", "arterial", "freeway", "highway", "ramp"])
		var last := Vector2.INF
		for i in range(0, e.pts.size() - 1, 2):
			var q: Vector2 = c + (Vector2(e.pts[i], e.pts[i + 1]) - mid) * s
			if last != Vector2.INF and box.has_point(q) and box.has_point(last):
				out[big].append(last)
				out[big].append(q)
			last = q
	return out


## The real streets, with where the services are.
func _map(r: Rect2, across: float, names: bool) -> void:
	draw_rect(r, Color("16191d"))
	var net: Dictionary = main.traffic.net
	var mid := Vector2(500, 100)
	for p: Premises.Place in main.premises.places:
		if p.id == Maps.at("headquarters"):
			mid = Vector2(p.d.origin[0], p.d.origin[2])
	var s := r.size.x / across
	var c := r.get_center()
	var box := r.grow(-2.0)
	if not _drawn.has(across):
		_drawn[across] = lines(net, mid, s, c, box)
	for i in 2:
		var pts: PackedVector2Array = _drawn[across][i]
		if not pts.is_empty():
			draw_multiline(pts, Color("767e87") if i else Color("3c434b"), 5.0 if i and names else 2.5, true)
	var n := 0
	for p: Premises.Place in main.premises.places:
		var q: Vector2 = c + (Vector2(p.d.origin[0], p.d.origin[2]) - mid) * s
		if not box.grow(-14).has_point(q):
			continue
		var fire: bool = p.d.plan == "fire_station"
		var hq := p.id == Maps.at("headquarters")
		draw_circle(q, 9 if hq or fire else 5, RED if fire else BLUE if hq else DIM)
		if fire or hq:
			_t(q + Vector2(13, 7), "HQ" if hq else "STA " + BaseDress.station(p), 17)
		n += 1
	# Units under way.
	for i in 7:
		var q := c + Vector2.from_angle(i * 2.4) * (50.0 + i * 24.0) * Vector2(1.5, 0.8)
		if box.has_point(q):
			draw_colored_polygon(PackedVector2Array([q + Vector2(0, -10), q + Vector2(8, 8), q + Vector2(-8, 8)]), [GREEN, AMBER, GREEN, RED][i % 4])
			if names:
				_t(q + Vector2(11, 7), ["214", "221", "M2", "E3", "208", "217", "M1"][i], 16, TEXT)
	draw_rect(Rect2(r.position, Vector2(190 if names else 230, 30)), Color(0.07, 0.08, 0.09, 0.85))
	_t(r.position + Vector2(10, 22), "UNIT LOCATIONS" if names else "CITY, ALL SERVICES", 18, TEXT)


func _radio(r: Rect2) -> void:
	_head(r, "RADIO", GREEN)
	var list := ["FIRE DISP", "FIRE TAC 1", "FIRE TAC 2", "POLICE N", "POLICE S", "INFO", "MEDICAL", "DPW", "TRAFFIC", "UTILITY", "REGION", "PAGING"]
	for i in 12:
		var b := Rect2(r.position + Vector2(8 + (i % 4) * 126, 42 + (i / 4) * 92), Vector2(120, 86))
		var hot := i in [0, 3]
		draw_rect(b, Color("1c5b38") if hot else Color("2a2f36"))
		draw_rect(Rect2(b.position, Vector2(120, 5)), GREEN if hot else BLUE if i % 5 else AMBER)
		_t(b.position + Vector2(8, 30), list[i], 17, TEXT, 108)
		draw_rect(Rect2(b.position + Vector2(8, 46), Vector2(104, 8)), BACK)
		draw_rect(Rect2(b.position + Vector2(8, 46), Vector2(104.0 * (0.8 if hot else 0.1 + 0.05 * (i % 4)), 8)), GREEN if hot else DIM)
		_t(b.position + Vector2(8, 77), "TALK" if hot else "MON", 14, DIM)


func _phones(r: Rect2, where: Array) -> void:
	_head(r, "TELEPHONES", AMBER)
	for i in 6:
		var y := r.position.y + 44 + i * 45.0
		var st: String = ["CONNECTED", "RINGING", "IDLE", "IDLE", "ON HOLD", "IDLE"][i]
		var c: Color = {"CONNECTED": GREEN, "RINGING": RED, "IDLE": LINE, "ON HOLD": AMBER}[st]
		draw_rect(Rect2(r.position.x + 8, y, r.size.x - 16, 40), Color(c, 0.25))
		draw_rect(Rect2(r.position.x + 8, y, 8, 40), c)
		_t(Vector2(r.position.x + 26, y + 27), "911-%d" % (i + 1) if i < 4 else "ADMIN %d" % (i - 3), 19)
		_t(Vector2(r.position.x + 130, y + 27), st, 18, TEXT if st != "IDLE" else DIM)
		if st != "IDLE":
			_t(Vector2(r.position.x + 262, y + 27), where[(i * 5 + 2) % where.size()], 17, TEXT, 236)


func _units(r: Rect2) -> void:
	_head(r, "UNITS", GREEN)
	var list := ["E1", "E2", "E3", "E4", "L1", "L2", "M1", "M2", "C1", "201", "208", "214", "217", "221", "226", "230", "K9", "S1", "S2", "DPW"]
	for i in 20:
		var b := Rect2(r.position + Vector2(8 + (i % 5) * 100, 42 + (i / 5) * 68), Vector2(94, 62))
		var c: Color = [GREEN, GREEN, AMBER, GREEN, BLUE, GREEN, RED][(i * 3) % 7]
		draw_rect(b, Color(c, 0.30))
		draw_rect(b, c, false, 2.0)
		_t(b.position + Vector2(10, 28), list[i], 22)
		_t(b.position + Vector2(10, 50), {GREEN: "IN SERV", AMBER: "ENROUTE", BLUE: "TRAINING", RED: "ON SCENE"}[c], 14, DIM)


func _weather(r: Rect2) -> void:
	_head(r, "WEATHER RADAR")
	var c := r.get_center() + Vector2(0, 16)
	for i in 4:
		draw_arc(c, 34.0 * (i + 1), 0, TAU, 48, LINE, 1.5)
	draw_line(c - Vector2(236, 0), c + Vector2(236, 0), LINE, 1.5)
	draw_line(c - Vector2(0, 138), c + Vector2(0, 136), LINE, 1.5)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 170:
		var t := rng.randf()
		var q := c + Vector2(-190 + 300 * t + rng.randfn(0, 22), -90 + 120 * t + rng.randfn(0, 20))
		if r.grow(-14).has_point(q) and q.y > r.position.y + 48:
			draw_circle(q, rng.randf_range(4, 12), Color([Color("1f7a3d"), Color("2e9b4a"), Color("c9b52e"), Color("c4542a")][mini(3, rng.randi() % 5)], 0.6))


func _system(r: Rect2) -> void:
	_head(r, "SYSTEM STATUS", GREEN)
	for i in 6:
		var y := r.position.y + 72 + i * 44.0
		_t(Vector2(r.position.x + 20, y), ["Tower 1, Headquarters", "Tower 2, North", "Tower 3, South", "Microwave path A", "Microwave path B", "Backup power"][i], 20)
		var bad := i == 4
		draw_rect(Rect2(r.position.x + 330, y - 20, 160, 28), Color(AMBER if bad else GREEN, 0.30))
		_t(Vector2(r.position.x + 342, y), "DEGRADED" if bad else "NORMAL", 18, AMBER if bad else GREEN)


func _log(r: Rect2, clock: float, g: Game) -> void:
	_head(r, "NOTICES AND ROAD CLOSURES", AMBER)
	var rows := []
	if g:
		for q: Array in g.watch.log.slice(0, 3):
			rows.append("%s  %s" % [Hud.clock(q[0]), q[1]])
	rows.append_array(["Hydrants out of service: 3. See the map layer.", "Bridge work on the river crossing, one lane, nights.", "Ladder 1 at training until 1500 hours.", "Signal crew working on the corridor: expect flashing operation.", "Radio test on the hour, all stations answer.", "Shelter open at the high school gymnasium.", "Shift change at 0700 and 1900 hours."])
	for i in mini(rows.size(), 8):
		draw_circle(r.position + Vector2(24, 60 + i * 41), 5, AMBER if i < 3 else DIM)
		_t(r.position + Vector2(42, 67 + i * 41), rows[i], 22, TEXT if i < 4 else DIM, r.size.x - 60)
