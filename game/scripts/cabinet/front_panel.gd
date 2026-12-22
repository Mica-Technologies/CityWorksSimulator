class_name FrontPanel
extends RefCounted
## The controller's screen and keys: 40 columns by 16 lines, menus and data entry as on a shelf-mount
## NEMA unit. It edits the database the signal is running on, so a change shows in the street.

const W := 40
const H := 16
const MENUS := {
	"": ["MAIN MENU", ["1. SETUP", "2. TIMING", "3. COORDINATION", "4. PREEMPT", "5. TIME BASE", "6. DETECTORS", "7. STATUS", "8. LOGS", "9. DIAGNOSTICS"]],
	"1": ["SETUP", ["1. SEQUENCE + RINGS", "2. PHASES IN USE", "3. OUTPUT CHANNELS"]],
	"2": ["TIMING", ["1. PHASE TIMING", "2. PEDESTRIAN TIMING", "3. PHASE OPTIONS", "4. FLASHING ARROWS", "5. START-UP + FLASH"]],
	"3": ["COORDINATION", ["1. OPTIONS", "2. PATTERNS + SPLITS", "3. PLAN CHECK"]],
	"4": ["PREEMPT", ["1. PREEMPT STATUS + TEST"]],
	"5": ["TIME BASE", ["1. CLOCK", "2. DAY PLAN"]],
	"6": ["DETECTORS", ["1. DETECTOR SETUP", "2. DETECTOR STATUS"]],
	"7": ["STATUS", ["1. ACTIVE CONTROLLER", "2. COORDINATOR", "3. MONITOR", "4. OUTPUTS"]],
	"8": ["LOGS", ["1. EVENT LOG", "2. ALARMS", "3. CLEAR ALARMS"]],
	"9": ["DIAGNOSTICS", ["1. UNIT INFORMATION", "2. DATABASE CHECK", "3. LOAD STANDARD TIMING"]],
}

var site: SignalSite
var path := ""
var page := 0
var cursor := 0
var typed := ""
var message := ""
var _message_t := 0.0
var unlocked := true
var changed := {}                   # what was altered since the door was opened, for the job record
var beep := false
var _g: Array = []                  # the character grid
var _f: Array[Dictionary] = []      # fields on this screen: r, c, w, kind, get, set, lo, hi, hint


func _init(s: SignalSite) -> void:
	site = s


func on() -> bool:
	return site.cab.controller_on()


func lines() -> Array[String]:
	_paint()
	var out: Array[String] = []
	for row: PackedStringArray in _g:
		out.append("".join(row))
	return out


## The field under the cursor: x column, y row, z width; z is 0 when there is none.
func cursor_at() -> Vector3i:
	if not on() or _f.is_empty():
		return Vector3i.ZERO
	var f := _f[clampi(cursor, 0, _f.size() - 1)]
	return Vector3i(f.c, f.r, f.w)


func tick(delta: float) -> void:
	_message_t -= delta
	if _message_t <= 0.0:
		message = ""


# ---------------------------------------------------------------- keys

func key(k: String) -> void:
	if not on():
		return
	beep = true
	_paint()
	match k:
		"MAIN": _go("")
		"SUB", "BACK": _go(path.substr(0, path.length() - 1))
		"STATUS": _go("71")
		"UP": _move(0, -1)
		"DOWN": _move(0, 1)
		"LEFT": _move(-1, 0)
		"RIGHT": _move(1, 0)
		"PAGE": page += 1; cursor = 0; typed = ""
		"DATA": cursor = (cursor + 1) % maxi(1, _f.size()); typed = ""
		"CLEAR": typed = ""; message = ""
		"ENTER": _enter()
		"HELP": _help()
		"FUNC": _step(-1)
		_:
			if k.is_valid_int():
				_digit(k)


func _go(to: String) -> void:
	path = to
	page = 0
	cursor = 0
	typed = ""
	message = ""
	_message_t = 0.0


func say(t: String) -> void:
	message = t
	_message_t = 6.0


func _digit(k: String) -> void:
	if path.length() < 2:
		var list: Array = MENUS[path][1]
		var n := int(k)
		if n >= 1 and n <= list.size():
			_go(path + k)
			if path == "83":
				site.ctl.alarms.clear()
				_go("82")
		return
	if _f.is_empty():
		return
	var f := _f[clampi(cursor, 0, _f.size() - 1)]
	if f.kind in ["flag", "pick"]:
		_step(1)
	elif f.kind != "act":
		if typed.length() < (4 if f.kind == "time" else f.w):
			typed += k


func _step(way: int) -> void:
	if _f.is_empty():
		return
	var f := _f[clampi(cursor, 0, _f.size() - 1)]
	if f.kind == "flag":
		_store(f, not f.get.call())
	elif f.kind == "pick":
		var i: int = f.of.find(f.get.call())
		_store(f, f.of[posmod(i + way, f.of.size())])


func _enter() -> void:
	if path.length() < 2 or _f.is_empty():
		return
	var f := _f[clampi(cursor, 0, _f.size() - 1)]
	if f.kind == "act":
		f.set.call()
		return
	if f.kind in ["flag", "pick"]:
		_step(1)
		return
	if typed == "":
		_move(1, 0)
		return
	var v := float(typed)
	if f.kind == "num1":
		v /= 10.0
	elif f.kind == "time":
		v = float(int(typed) / 100 * 60 + int(typed) % 100)
	typed = ""
	if v < f.lo or v > f.hi or (f.kind == "time" and fmod(v, 1440.0) != v):
		say("RANGE IS %s TO %s" % [_show(f, f.lo), _show(f, f.hi)])
		return
	_store(f, v)


func _store(f: Dictionary, v: Variant) -> void:
	var was: Variant = f.get.call()
	if was == v:
		return
	f.set.call(v)
	changed["%s %s" % [path, f.name]] = [was, v]
	site.ctl._note("DATA CHANGED M-%s" % "-".join(path.split("")))


func _move(dx: int, dy: int) -> void:
	typed = ""
	if _f.is_empty():
		return
	cursor = clampi(cursor, 0, _f.size() - 1)
	var f := _f[cursor]
	if dx != 0:
		cursor = posmod(cursor + dx, _f.size())
		return
	var best := -1
	var score := 1.0e9
	for i in _f.size():
		var q := _f[i]
		var down: int = (q.r - f.r) * dy
		if down <= 0:
			continue
		var s: float = down * 100.0 + absf(q.c - f.c)
		if s < score:
			score = s
			best = i
	if best >= 0:
		cursor = best


func _help() -> void:
	if path.length() < 2:
		say("PRESS THE NUMBER OF AN ITEM")
	elif not _f.is_empty():
		say(_f[clampi(cursor, 0, _f.size() - 1)].hint)


# ---------------------------------------------------------------- drawing

func _put(r: int, c: int, t: String) -> void:
	for i in t.length():
		if r >= 0 and r < H and c + i >= 0 and c + i < W:
			_g[r][c + i] = t[i]


func _show(f: Dictionary, v: Variant) -> String:
	match f.kind:
		"num0": return str(roundi(v))
		"num1": return "%.1f" % v
		"flag": return "X" if v else "."
		"time": return "%02d:%02d" % [int(v) / 60, int(v) % 60]
	return str(v)


func _field(r: int, c: int, w: int, kind: String, name: String, getter: Callable, setter: Callable, lo := 0.0, hi := 0.0, hint := "", of := []) -> void:
	var f := {"r": r, "c": c, "w": w, "kind": kind, "name": name, "get": getter, "set": setter, "lo": lo, "hi": hi, "hint": hint, "of": of}
	var t := str(name) if kind == "act" else _show(f, getter.call())
	if _f.size() == cursor and typed != "":
		t = typed + "_"
	_put(r, c, t.lpad(w) if kind.begins_with("num") else t.rpad(w))
	_f.append(f)


## A row of values by phase, or by whatever `keys` lists.
func _row(r: int, label: String, store: Array, kind: String, lo: float, hi: float, hint: String, keys := [1, 2, 3, 4, 5, 6, 7, 8], c0 := 8, step := 4) -> void:
	_put(r, 0, label)
	for i in keys.size():
		var k: int = keys[i]
		if not site.ctl.prog.in_use[k]:
			_put(r, c0 + i * step, "-".lpad(step - 1))
			continue
		_field(r, c0 + i * step, step - 1, kind, "%s %d" % [label, k], func() -> Variant: return store[k], func(v: Variant) -> void: store[k] = v, lo, hi, hint)


func _hms(s: float) -> String:
	return "%02d:%02d:%02d" % [int(s / 3600.0), int(s / 60.0) % 60, int(s) % 60]


func _paint() -> void:
	_g.clear()
	_f.clear()
	for i in H:
		var row := PackedStringArray()
		row.resize(W)
		row.fill(" ")
		_g.append(row)
	if not on():
		return
	var c := site.ctl
	if c.state == Controller.BOOT:
		_put(6, 12, "SELF TEST  %d%%" % mini(99, int(c.state_t * 50.0)))
		_put(8, 9, "ARDMORE S3-210  V4.10")
		return
	if path.length() < 2:
		_menu()
	else:
		match path:
			"11": _sequence()
			"12": _phases()
			"13": _channels()
			"21": _timing()
			"22": _peds()
			"23": _options()
			"24": _arrows()
			"25": _startup()
			"31": _coord_options()
			"32": _pattern()
			"33": _plan_check()
			"41": _preempt()
			"51": _clock()
			"52": _day_plan()
			"61": _detectors()
			"62": _detector_status()
			"71": _status()
			"72": _coordinator()
			"73": _monitor()
			"74": _outputs()
			"81": _log(c.log, "EVENT LOG")
			"82": _log(c.alarms, "ALARMS")
			"91": _unit()
			"92": _check()
			"93": _standard()
	if message != "":
		_put(15, 0, " ".repeat(W))
		_put(15, 1, message.left(38))


func _head(t: String) -> void:
	_put(0, 0, "M-%s  %s" % ["-".join(path.split("")), t])
	_put(0, 32, _hms(site.ctl.now()))


func _menu() -> void:
	var m: Array = MENUS[path]
	if path == "":
		_put(0, 14, m[0])
		_put(0, 32, _hms(site.ctl.now()))
		for i in m[1].size():
			_put(2 + i % 5, 2 + 19 * (i / 5), m[1][i])
		_put(8, 2, "SIGNAL  %04d" % (site.id + 1))
		_put(9, 2, str(site.ctl.prog.name).to_upper().left(37))
		_put(11, 2, "MODE    %s  %s" % [Controller.COORD[site.ctl.coord], "" if site.ctl.pattern == 0 else "PATTERN %d" % site.ctl.pattern])
		_put(12, 2, "ALARMS  %s" % ("NONE" if site.ctl.alarms.is_empty() else str(site.ctl.alarms.size())))
	else:
		_head(m[0])
		for i in m[1].size():
			_put(3 + i, 6, m[1][i])
	_put(15, 1, "KEYS 1-9 SELECT   SUB = UP ONE LEVEL")


func _sequence() -> void:
	_head("SEQUENCE + RINGS")
	var p := site.ctl.prog
	var n := func(q: int) -> String: return str(q) if p.in_use[q] else "-"
	_put(3, 1, "BARRIER      A          B")
	_put(4, 1, "RING 1    %s   %s   |  %s   %s   |" % [n.call(1), n.call(2), n.call(3), n.call(4)])
	_put(5, 1, "RING 2    %s   %s   |  %s   %s   |" % [n.call(5), n.call(6), n.call(7), n.call(8)])
	_put(7, 1, "PHASE       1  3  5  7")
	_put(8, 1, "NO BACKUP")
	for i in 4:
		var q: int = [1, 3, 5, 7][i]
		if p.in_use[q]:
			_field(8, 13 + i * 3, 1, "flag", "NO BACKUP %d" % q, func() -> bool: return p.no_backup[q], func(v: bool) -> void: p.no_backup[q] = v, 0, 0, "STOPS THE YELLOW TRAP")
		else:
			_put(8, 13 + i * 3, "-")
	var trap := false
	for a: Dictionary in site.approaches:
		if int(a.leftPhase) > 0 and a.left != "protected" and not p.no_backup[int(a.leftPhase)]:
			trap = true
	_put(10, 1, "YELLOW TRAP CHECK    %s" % ("FAIL" if trap else "PASS"))
	for i in site.approaches.size():
		var a: Dictionary = site.approaches[i]
		_put(12 + i % 2, 1 + 20 * (i / 2), "PH %d %s" % [int(a.phase), str(a.bound).to_upper().left(11)])


func _phases() -> void:
	_head("PHASES IN USE")
	var p := site.ctl.prog
	_put(2, 0, "PHASE")
	for q in range(1, 9):
		_put(2, 9 + q * 3, str(q))
		_put(3, 9 + q * 3, "X" if p.in_use[q] else ".")
		_put(4, 9 + q * 3, "X" if p.ped_use[q] else ".")
	_put(3, 0, "VEHICLE")
	_put(4, 0, "PEDESTRIAN")
	_put(5, 0, "MPH 85TH")
	_put(6, 0, "WIDTH FT")
	for q in range(1, 9):
		if p.in_use[q]:
			_put(5, 7 + q * 3, "%3d" % roundi(p.speed[q]))
			_put(6, 7 + q * 3, "%3d" % roundi(p.width_ft[q]))
	_put(9, 0, "2+6 MAJOR STREET   4+8 MINOR STREET")
	_put(10, 0, "1 3 5 7 LEFT TURNS")


func _channels() -> void:
	_head("OUTPUT CHANNELS")
	_put(2, 0, "CH SOURCE    FLASH")
	_put(2, 20, "CH SOURCE    FLASH")
	for ch in range(1, 17):
		var x := 20 * ((ch - 1) / 8)
		var y := 3 + (ch - 1) % 8
		var s := "-"
		if site.cab.used[ch]:
			s = ("PHASE %d" if ch <= 8 else ("PED %d" if ch <= 12 else "ARROW %d")) % Cabinet.phase_of(ch)
		_put(y, x, "%2d %-9s %s" % [ch, s, ["DARK", "RED", "YELLOW"][site.cab.flash_prog[ch]] if s != "-" else ""])
	_put(13, 1, "FLASH COLOUR IS SET BY THE JUMPERS")
	_put(14, 1, "UNDER THE LOAD SWITCHES")


func _timing() -> void:
	_head("PHASE TIMING")
	var p := site.ctl.prog
	_put(1, 0, "PHASE     1   2   3   4   5   6   7   8")
	_row(2, "MIN GRN", p.min_green, "num0", 2, 60, "SHORTEST GREEN, SECONDS")
	_row(3, "PASSAGE", p.passage, "num1", 0, 9.9, "GREEN EACH CAR ADDS, 0.1 S")
	_row(4, "MAX 1", p.max1, "num0", 5, 255, "LONGEST GREEN WITH A CAR WAITING")
	_row(5, "MAX 2", p.max2, "num0", 5, 255, "USED WHEN PLAN 2 IS ON")
	_row(6, "YELLOW", p.yellow, "num1", 3.0, 9.9, _need("yellow"))
	_row(7, "RED CLR", p.red, "num1", 0, 9.9, _need("red"))
	_row(8, "RED RVT", p.red_revert, "num1", 1, 9.9, "LEAST RED BEFORE GREEN AGAIN")
	_row(9, "ADD/ACT", p.added_init, "num1", 0, 9.9, "MIN GREEN ADDED PER WAITING CAR")
	_row(10, "MAX INI", p.max_init, "num0", 0, 60, "MOST THE MINIMUM CAN GROW TO")
	_row(11, "T-B-R", p.tbr, "num0", 0, 99, "SECONDS BEFORE THE GAP SHRINKS")
	_row(12, "T-T-R", p.ttr, "num0", 0, 99, "SECONDS IT TAKES TO SHRINK")
	_row(13, "MIN GAP", p.min_gap, "num1", 0, 9.9, "GAP AT THE END OF THE REDUCTION")
	_put(15, 1, "TYPE A NUMBER, ENTER.   4 3 = 4.3")
	if GameState.help >= 2 and not _f.is_empty():
		var f := _f[clampi(cursor, 0, _f.size() - 1)]
		if f.r in [6, 7]:
			var q := int(str(f.name).right(1))
			var need := 3.0
			if p.speed[q] > 0:
				need = Controller.ite_yellow(p.speed[q]) if f.r == 6 else (Controller.ite_red(p.speed[q], p.width_ft[q]) if p.width_ft[q] > 0 else 1.0)
			_put(15, 0, (" %d MPH, %d FT: NEEDS %.1f" % [roundi(p.speed[q]), roundi(p.width_ft[q]), need]).rpad(W))


func _need(what: String) -> String:
	return "FROM THE 85TH PERCENTILE SPEED" if what == "yellow" else "TIME TO CLEAR THE CROSSING STREET"


func _peds() -> void:
	_head("PEDESTRIAN TIMING")
	var p := site.ctl.prog
	var at := [2, 4, 6, 8]
	_put(2, 0, "PHASE          2     4     6     8")
	for i in 4:
		var q: int = at[i]
		var x := 13 + i * 6
		if not p.ped_use[q]:
			for r in range(3, 9):
				_put(r, x, "  -")
			continue
		_field(3, x, 3, "num0", "WALK %d" % q, func() -> float: return p.walk[q], func(v: float) -> void: p.walk[q] = v, 4, 60, "7 S OR MORE")
		_field(4, x, 3, "num0", "PED CLR %d" % q, func() -> float: return p.ped_clear[q], func(v: float) -> void: p.ped_clear[q] = v, 3, 99, "CROSSING FEET / 3.5, ROUNDED UP")
		_field(5, x, 3, "num0", "ADV WALK %d" % q, func() -> float: return p.adv_walk[q], func(v: float) -> void: p.adv_walk[q] = v, 0, 10, "WALK STARTS THIS LONG BEFORE GREEN")
		_field(6, x + 2, 1, "flag", "REST WALK %d" % q, func() -> bool: return p.rest_walk[q], func(v: bool) -> void: p.rest_walk[q] = v, 0, 0, "STAY IN WALK WITH NO OTHER CALL")
		_field(7, x + 2, 1, "flag", "RECALL %d" % q, func() -> bool: return p.ped_recall[q], func(v: bool) -> void: p.ped_recall[q] = v, 0, 0, "WALK EVERY CYCLE, NO BUTTON NEEDED")
		if GameState.help >= 2:
			var need := ceili(p.crossing_ft[q] / 3.5)
			_put(10, x, "%3d" % roundi(p.crossing_ft[q]))
			_put(11, x, "%3d" % need)
			_put(12, x, " OK" if p.ped_clear[q] >= need and p.walk[q] >= 7.0 else "LOW")
	_put(3, 0, "WALK")
	_put(4, 0, "PED CLR")
	_put(5, 0, "ADV WALK")
	_put(6, 0, "REST WALK")
	_put(7, 0, "RECALL")
	if GameState.help >= 2:
		_put(10, 0, "CROSSING FT")
		_put(11, 0, "CLR AT 3.5")
		_put(12, 0, "CHECK")


func _options() -> void:
	_head("PHASE OPTIONS")
	var p := site.ctl.prog
	_put(2, 0, "PHASE         1  2  3  4  5  6  7  8")
	var rows := [["MIN RECALL", "recall", "SERVED EVERY CYCLE FOR ITS MINIMUM"], ["MAX RECALL", "max_recall", "SERVED EVERY CYCLE TO ITS MAXIMUM"], ["SOFT RECALL", "soft_recall", "SERVED WHEN NOTHING ELSE CALLS"], ["LOCK CALLS", "lock", "REMEMBERS A CAR THAT HAS LEFT"], ["DUAL ENTRY", "dual_entry", "RUNS WITH THE OTHER RING"], ["SIMULT GAP", "simult_gap", "BOTH RINGS GAP OUT TOGETHER"], ["OMIT", "omit", "NEVER SERVED"]]
	for i in rows.size():
		_put(3 + i, 0, rows[i][0])
		for q in range(1, 9):
			if not p.in_use[q]:
				_put(3 + i, 11 + q * 3, "-")
				continue
			var store: Array = p[rows[i][1]]
			_field(3 + i, 11 + q * 3, 1, "flag", "%s %d" % [rows[i][0], q], func() -> bool: return store[q], func(v: bool) -> void: store[q] = v, 0, 0, rows[i][2])
	_put(12, 0, "TIMING PLAN")
	_field(12, 14, 1, "pick", "TIMING PLAN", func() -> int: return p.plan, func(v: int) -> void: p.plan = v, 0, 0, "2 USES MAX 2", [1, 2])
	_put(15, 1, "ANY DIGIT CHANGES A MARK   X = ON")


func _arrows() -> void:
	_head("FLASHING YELLOW ARROWS")
	var p := site.ctl.prog
	_put(2, 0, "LEFT PHASE   1   3   5   7")
	_put(3, 0, "OPPOSED BY   2   4   6   8")
	_put(4, 0, "CHANNEL     13  14  15  16")
	_put(5, 0, "IN USE")
	_put(6, 0, "STATE NOW")
	for i in 4:
		var q: int = [1, 3, 5, 7][i]
		_put(5, 13 + i * 4, "X" if p.fya[q] else ".")
		if p.fya[q]:
			_put(6, 12 + i * 4, {0: " - ", 1: "RED", 2: "YEL", 4: "FLA"}.get(site.ctl.out[13 + i], ""))
	_put(8, 0, "THE ARROW FLASHES WITH THE GREEN THAT")
	_put(9, 0, "FACES IT, AND CLEARS WITH THAT YELLOW")


func _startup() -> void:
	_head("START-UP + FLASH")
	var p := site.ctl.prog
	_put(3, 0, "START FLASH      S")
	_field(3, 13, 3, "num0", "START FLASH", func() -> float: return p.start_flash, func(v: float) -> void: p.start_flash = v, 4, 60, "FLASH TIME AFTER POWER COMES ON")
	_put(4, 0, "START ALL RED    S")
	_field(4, 13, 4, "num1", "ALL RED", func() -> float: return p.start_red, func(v: float) -> void: p.start_red = v, 6.0, 15.0, "6 S OR MORE")
	_put(6, 0, "PROGRAM FLASH")
	_field(6, 16, 1, "flag", "PROGRAM FLASH", func() -> bool: return site.ctl.flash_input, func(v: bool) -> void: site.ctl.flash_input = v, 0, 0, "THE CONTROLLER ITSELF FLASHES")
	_put(8, 0, "PHASE        1  2  3  4  5  6  7  8")
	_put(9, 0, "FLASH COLOUR")
	for q in range(1, 9):
		_put(9, 10 + q * 3, [".", "R", "Y"][p.flash_color[q]] if p.in_use[q] else "-")


func _coord_options() -> void:
	_head("COORDINATION OPTIONS")
	var p := site.ctl.prog
	_put(3, 0, "MODE")
	_field(3, 14, 8, "pick", "MODE", func() -> String: return p.mode, func(v: String) -> void: p.mode = v, 0, 0, "TOD FOLLOWS THE DAY PLAN", ["TOD", "FREE", "MANUAL"])
	_put(4, 0, "MANUAL PATT")
	_field(4, 14, 3, "num0", "MANUAL PATTERN", func() -> int: return p.manual_pattern, func(v: float) -> void: p.manual_pattern = int(v), 0, 255, "0 FREE   255 FLASH")
	_put(6, 0, "PATTERN NOW   %s" % ("FREE" if site.ctl.pattern == 0 else str(site.ctl.pattern)))
	_put(7, 0, "COORD PHASES  2 6")
	_put(8, 0, "TRANSITION    SHORTEST WAY")


func _pattern() -> void:
	var p := site.ctl.prog
	_head("PATTERN")
	if p.patterns.is_empty():
		_put(5, 2, "NONE PROGRAMMED - RUNS FREE")
		return
	var n: int = page % p.patterns.size()
	var pl: Dictionary = p.patterns[n]
	_put(0, 14, "%d" % (n + 1))
	_put(2, 0, "CYCLE        S      OFFSET       S")
	_field(2, 8, 3, "num0", "CYCLE %d" % (n + 1), func() -> float: return pl.cycle, func(v: float) -> void: pl.cycle = v, 30, 255, "ALL SIGNALS ON THE ROAD SHARE ONE")
	_field(2, 27, 3, "num0", "OFFSET %d" % (n + 1), func() -> float: return pl.offset, func(v: float) -> void: pl.offset = v, 0, 254, "SECONDS BEHIND THE MASTER CLOCK")
	_put(4, 0, "PHASE     1   2   3   4   5   6   7   8")
	_row(5, "SPLIT", pl.splits, "num0", 0, 255, "GREEN + YELLOW + RED OF THE PHASE")
	_put(6, 0, "MINIMUM")
	for q in range(1, 9):
		if p.in_use[q]:
			var ped: float = p.walk[q] + p.ped_clear[q] if p.ped_use[q] else 0.0
			_put(6, 8 + (q - 1) * 4, "%3d" % ceili(maxf(site.ctl._initial(q), ped) + p.yellow[q] + p.red[q]))
	var a: Array = site.ctl._group_sums(pl, 0)
	var b: Array = site.ctl._group_sums(pl, 1)
	_put(8, 0, "RING 1 SUM  %3d     RING 2 SUM  %3d" % [roundi(a[0] + b[0]), roundi(a[1] + b[1])])
	_put(9, 0, "BARRIER A %d/%d   B %d/%d" % [roundi(a[0]), roundi(a[1]), roundi(b[0]), roundi(b[1])])
	var why := site.ctl.check_plan(n + 1)
	_put(11, 0, "CHECK   %s" % ("OK" if why == "" else why))
	_put(12, 0, "STATUS  %s" % ("RUNNING" if site.ctl.pattern == n + 1 else "NOT RUNNING"))
	_put(15, 1, "NEXT PAGE SHOWS THE OTHER PATTERNS")


func _plan_check() -> void:
	_head("PLAN CHECK")
	var p := site.ctl.prog
	for n in p.patterns.size():
		var why := site.ctl.check_plan(n + 1)
		_put(2 + n, 1, "PATTERN %d  CYCLE %3d  %s" % [n + 1, roundi(p.patterns[n].cycle), "OK" if why == "" else why])
	if p.patterns.is_empty():
		_put(3, 1, "NO PATTERNS")


func _preempt() -> void:
	_head("PREEMPT")
	_put(3, 1, "ACTIVE NOW   %s" % ("NONE" if site.ctl.preempt == 0 else "PHASE %d" % site.ctl.preempt))
	_put(5, 1, "TEST CALL")
	for i in 4:
		var q: int = [2, 4, 6, 8][i]
		if site.ctl.prog.in_use[q]:
			_field(5, 13 + i * 6, 4, "act", "PH %d" % q, func() -> void: pass, func() -> void: site.ctl.preempt = 0 if site.ctl.preempt == q else q, 0, 0, "ENTER STARTS AND ENDS THE CALL")
	_put(15, 1, "ENTER STARTS AND ENDS A TEST CALL")


func _clock() -> void:
	_head("CLOCK")
	var c := site.ctl
	_put(3, 1, "TIME NOW   %s" % _hms(c.now()))
	_put(5, 1, "SET TO")
	_field(5, 12, 5, "time", "CLOCK", func() -> float: return floorf(c.now() / 60.0), func(v: float) -> void: c.clock_error = v * 60.0 - c.clock, 0, 1439, "HHMM, 24 HOUR")
	_put(7, 1, "FROM NETWORK")
	_field(7, 15, 8, "act", "SYNC NOW", func() -> void: pass, func() -> void:
		changed["51 CLOCK"] = [c.clock_error, 0.0]
		c.clock_error = 0.0
		c._note("CLOCK SET")
		say("CLOCK SET"), 0, 0, "TAKES THE TIME FROM THE NETWORK")
	_put(15, 1, "TYPE HHMM THEN ENTER")


func _day_plan() -> void:
	_head("DAY PLAN 1")
	var p := site.ctl.prog
	_put(2, 0, "EVENT  TIME    PATTERN")
	if p.day_plan.is_empty():
		_put(4, 2, "EMPTY - RUNS FREE ALL DAY")
	var now := site.ctl.now() / 60.0
	for i in p.day_plan.size():
		var e: Array = p.day_plan[i]
		_put(3 + i, 2, str(i + 1))
		_field(3 + i, 7, 5, "time", "EVENT %d TIME" % (i + 1), func() -> float: return e[0], func(v: float) -> void: e[0] = int(v), 0, 1439, "HHMM, 24 HOUR")
		_field(3 + i, 16, 3, "num0", "EVENT %d PATTERN" % (i + 1), func() -> float: return e[1], func(v: float) -> void: e[1] = int(v), 0, 255, "0 FREE   255 FLASH")
		if now >= e[0] and (i == p.day_plan.size() - 1 or now < p.day_plan[i + 1][0]):
			_put(3 + i, 22, "< NOW")
	_put(15, 1, "0 = FREE   255 = FLASH")


func _detectors() -> void:
	_head("DETECTOR SETUP")
	var d := site.ctl.detectors
	var n := maxi(1, ceili(d.size() / 11.0))
	_put(2, 0, "DET PHASE MODE    DELAY EXTEND  FAILED")
	for i in 11:
		var k := (page % n) * 11 + i
		if k >= d.size():
			break
		var q: Dictionary = d[k]
		_put(3 + i, 0, "%3d" % (k + 1))
		_field(3 + i, 5, 1, "num0", "DET %d PHASE" % (k + 1), func() -> int: return q.phase, func(v: float) -> void: q.phase = int(v), 1, 8, "PHASE THIS DETECTOR CALLS")
		_put(3 + i, 10, str(q.mode).to_upper().left(7))
		_field(3 + i, 18, 5, "num1", "DET %d DELAY" % (k + 1), func() -> float: return q.delay, func(v: float) -> void: q.delay = v, 0, 30, "WAITS BEFORE IT CALLS")
		_field(3 + i, 24, 5, "num1", "DET %d EXTEND" % (k + 1), func() -> float: return q.extend, func(v: float) -> void: q.extend = v, 0, 15, "HOLDS THE CALL ON AFTER THE CAR")
		_field(3 + i, 34, 1, "flag", "DET %d OFF" % (k + 1), func() -> bool: return q.failed, func(v: bool) -> void: q.failed = v, 0, 0, "X IGNORES THIS DETECTOR")


func _detector_status() -> void:
	_head("DETECTOR STATUS")
	var d := site.ctl.detectors
	var n := maxi(1, ceili(d.size() / 24.0))
	for i in 24:
		var k := (page % n) * 24 + i
		if k >= d.size():
			break
		var q: Dictionary = d[k]
		var s := "CAR %4d" % mini(9999, int(q.t_on)) if q.on else "."
		if q.failed:
			s = "OFF"
		_put(2 + i % 12, 20 * (i / 12), "%2d PH%d %s" % [k + 1, q.phase, s])
	var b := ""
	for q: int in Controller.PEDS:
		if site.ctl.prog.ped_use[q]:
			b += "%d%s " % [q, "P" if site.ctl.ped_call[q] else "."]
	_put(14, 0, "PED CALLS  " + b)
	_put(15, 1, "SECONDS A CAR HAS BEEN ON THE LOOP")


func _status() -> void:
	var c := site.ctl
	var p := c.prog
	var mode: String = Controller.COORD[c.coord]
	_put(0, 0, "%s %s" % [mode, "" if c.pattern == 0 else "PAT %d C%d" % [c.pattern, roundi(c.cycle)]])
	_put(0, 32, _hms(c.now()))
	match c.state:
		Controller.START_FLASH: _put(1, 0, "START-UP FLASH %.1f" % maxf(0.0, p.start_flash - c.state_t))
		Controller.START_RED: _put(1, 0, "START-UP CLEARANCE")
		Controller.FLASHING: _put(1, 0, "PROGRAM FLASH")
	if c.stop_time:
		_put(1, 28, "STOP TIME")
	elif c.manual:
		_put(1, 26, "MANUAL CONTROL")
	_put(2, 0, "RING       1       2")
	_put(3, 0, "PHASE      %s       %s" % [c.phase[0] if c.phase[0] else "-", c.phase[1] if c.phase[1] else "-"])
	_put(4, 0, "INTERVAL   %-7s %-7s" % [c.interval_name(0), c.interval_name(1)])
	_put(5, 0, "TIMER      %4.1f    %4.1f" % [c.left_of(0), c.left_of(1)])
	_put(6, 0, "MAX TO GO  %3d     %3d" % [_max_left(0), _max_left(1)])
	_put(7, 0, "ENDED BY   %-7s %-7s" % [Controller.WHY[c.ended[0]], Controller.WHY[c.ended[1]]])
	_put(8, 0, "PHASE     1 2 3 4 5 6 7 8")
	var colour := ""
	var nx := ""
	for q in range(1, 9):
		colour += ({0: ".", 1: "R", 2: "Y", 4: "G"}[c.out[q]] if p.in_use[q] else "-") + " "
		nx += ("N" if q in [c.next[0], c.next[1]] else ".") + " "
	_put(9, 0, "COLOUR    " + colour)
	_put(10, 0, "NEXT      " + nx)
	_put(11, 0, "VEH CALL")
	_put(12, 0, "PED CALL")
	_put(13, 0, "PED STAT")
	for q in range(1, 9):
		if p.in_use[q]:
			var s := "."
			for d in c.detectors:
				if d.phase == q and d.on and not d.failed:
					s = "D"
			if p.max_recall[q]: s = "M"
			elif s == "." and p.recall[q]: s = "R"
			elif s == "." and c.call[q]: s = "L"
			_field(11, 8 + q * 2, 1, "act", s, func() -> void: pass, func() -> void: c.place_call(q), 0, 0, "ENTER PLACES A CALL")
	for q: int in Controller.PEDS:
		if p.ped_use[q]:
			_field(12, 8 + q * 2, 1, "act", "P" if c.ped_call[q] else ".", func() -> void: pass, func() -> void: c.place_call(q, true), 0, 0, "ENTER PLACES A WALK CALL")
			_put(13, 8 + q * 2, ["D", "W", "C"][c.ped[q]])
	_put(14, 0, "PREEMPT %s   MONITOR %s" % ["NONE" if c.preempt == 0 else str(c.preempt), "OK" if site.cab.m_state == Cabinet.M_MONITOR else ("FAULT" if site.cab.m_state == Cabinet.M_FAULT else "--")])
	_put(15, 1, "ENTER ON A CALL ROW PLACES A CALL")


func _max_left(r: int) -> int:
	var c := site.ctl
	if c.phase[r] == 0 or c.iv[r] != Controller.GREEN:
		return 0
	return maxi(0, ceili(c._max(c.phase[r]) - c.max_t[r]))


func _coordinator() -> void:
	_head("COORDINATOR")
	var c := site.ctl
	_put(2, 0, "SOURCE   %s" % ("TIME OF DAY" if c.prog.mode == "TOD" else c.prog.mode))
	_put(3, 0, "PATTERN  %s" % ("FREE" if c.pattern == 0 else str(c.pattern)))
	_put(4, 0, "STATE    %s" % Controller.COORD[c.coord])
	if c.coordinated():
		_put(6, 0, "CYCLE          %3d" % roundi(c.cycle))
		_put(7, 0, "OFFSET         %3d" % roundi(c.offset))
		_put(8, 0, "MASTER CLOCK   %3d" % int(c._master()))
		_put(9, 0, "LOCAL COUNT    %3d" % int(c.lc))
		var e := fposmod(c._master() - c.offset - c.lc + c.cycle / 2.0, c.cycle) - c.cycle / 2.0
		_put(10, 0, "ERROR          %+3d" % roundi(e))
		for q in range(1, 9):
			if c.prog.in_use[q]:
				_put(12 + (q - 1) / 4, ((q - 1) % 4) * 10, "FO%d %3d" % [q, roundi(c.fo[q])])


func _monitor() -> void:
	var b := site.cab
	_head("MONITOR")
	_put(1, 0, "STATE  %s" % ["OFF", "START-UP", "OK", "FAULT  " + b.fault][b.m_state])
	if b.m_state == Cabinet.M_FAULT:
		_put(2, 0, "CHANNEL %s   AT %s" % [b.channels_text(b.fault_ch), _hms(b.fault_time)])
	_put(4, 0, "CHANNEL    1234567890123456")
	var v := b.fault_volts if b.m_state == Cabinet.M_FAULT else b.volts
	var miss := ""
	for c in 3:
		var a := ""
		var m := ""
		for ch in range(1, 17):
			var sent: bool = b.controller_on() and site.ctl.out[ch] & (1 << c)
			a += "-" if not b.used[ch] else ("X" if sent else ".")
			m += "-" if not b.used[ch] else ("X" if v[ch * 3 + c] > 60.0 else ".")
		_put(5 + c * 2, 0, "SENT  %s  %s" % [["RED", "YEL", "GRN"][c], a])
		_put(6 + c * 2, 0, "FIELD %s  %s" % [["RED", "YEL", "GRN"][c], m])
	for ch in range(1, 17):
		miss += "*" if ch in b.fault_ch and b.m_state == Cabinet.M_FAULT else " "
	_put(11, 11, miss)
	_put(12, 0, "+24V %s   CONTROLLER VOLTAGE %s" % ["OK" if b.dc_v() > 20.0 else "LOW", "OK" if site.ctl.cvm else "OFF"])
	if GameState.help >= 2 and b.m_state == Cabinet.M_FAULT:
		_put(14, 0, "SENT BUT NOT IN THE FIELD: LOOK AT THE")
		_put(15, 0, "LOAD SWITCH, THEN THE WIRES")


func _outputs() -> void:
	_head("OUTPUTS")
	_put(2, 0, "CHANNEL    1234567890123456")
	for c in 3:
		var a := ""
		for ch in range(1, 17):
			a += "-" if not site.cab.used[ch] else ("X" if site.ctl.out[ch] & (1 << c) else ".")
		_put(3 + c, 0, "%s        %s" % [["RED", "YEL", "GRN"][c], a])
	_put(7, 0, "1-8 PHASES   9-12 PEDS 2 4 6 8")
	_put(8, 0, "13-16 FLASHING ARROWS 1 3 5 7")


func _log(list: Array, title: String) -> void:
	_head(title)
	var n := maxi(1, ceili(list.size() / 13.0))
	page = page % n
	for i in 13:
		var k := list.size() - 1 - page * 13 - i
		if k < 0:
			break
		_put(2 + i, 0, "%s %s" % [_hms(list[k][0]), str(list[k][1]).left(30)])
	if list.is_empty():
		_put(4, 3, "EMPTY")
	_put(15, 1, "NEXT PAGE = OLDER")


func _unit() -> void:
	_head("UNIT INFORMATION")
	_put(3, 1, "ARDMORE S3-210")
	_put(4, 1, "SOFTWARE    4.10")
	_put(5, 1, "SERIAL      %06d" % (110200 + site.id * 37))
	_put(6, 1, "SIGNAL      %04d" % (site.id + 1))
	_put(7, 1, str(site.ctl.prog.name).to_upper().left(38))
	_put(9, 1, "CLOCK BATTERY  GOOD")


func _check() -> void:
	_head("DATABASE CHECK")
	var bad := site.ctl.audit()
	var r := 2
	for e: Array in bad:
		if r > 13:
			break
		_put(r, 1, "PH %d %-9s %5.1f  NEEDS %5.1f" % [e[0], str(e[1]).to_upper().replace("_", " "), e[2], e[3]])
		r += 1
	for n in site.ctl.prog.patterns.size():
		var why := site.ctl.check_plan(n + 1)
		if why != "" and r < 14:
			_put(r, 1, "PATTERN %d  %s" % [n + 1, why])
			r += 1
	if r == 2:
		_put(4, 1, "NO PROBLEMS FOUND")


func _standard() -> void:
	_head("STANDARD TIMING")
	_put(3, 1, "LOADS THE FILED TIMING SHEET FOR THIS")
	_put(4, 1, "SIGNAL OVER WHAT IS IN THE UNIT.")
	_field(7, 1, 8, "act", "LOAD NOW", func() -> void: pass, func() -> void:
		site.reload_program()
		changed["93 LOAD"] = [0, 1]
		say("LOADED"), 0, 0, "ENTER LOADS IT")
