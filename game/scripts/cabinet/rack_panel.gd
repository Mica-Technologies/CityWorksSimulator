class_name RackPanel
extends FrontPanel
## The rack-mount controller's screen and keys: 40 columns by 8 lines, so most pages are longer than the
## screen and scroll under a heading that stays put. Two keypads: digits with A to F, which jump straight
## to a page, and one with arrows, YES and NO, NEXT and ESC.

const RACK_MENUS := {
	"": ["MAIN MENU", ["1.CONTROLLER", "2.COORDINATION", "3.PREEMPTION", "4.TIME BASE", "5.DETECTORS", "6.MONITOR", "7.STATUS", "8.UTILITIES"]],
	"1": ["CONTROLLER", ["1.PHASE TIMES", "2.PHASE OPTIONS", "3.PED TIMES", "4.FLASH YEL ARROW", "5.UNIT START + FLASH", "6.CHANNELS", "7.SEQUENCE"]],
	"2": ["COORDINATION", ["1.MODES", "2.PATTERN TABLE", "3.COORD STATUS", "4.PLAN CHECK"]],
	"3": ["PREEMPTION", ["1.STATUS + TEST"]],
	"4": ["TIME BASE", ["1.SET CLOCK", "2.DAY PLAN"]],
	"5": ["DETECTORS", ["1.PARAMETERS", "2.LIVE STATUS"]],
	"6": ["MONITOR", ["1.MONITOR STATUS", "2.OUTPUTS"]],
	"7": ["STATUS", ["1.TIMING STATUS", "2.ALARMS", "3.EVENT LOG", "4.CLEAR ALARMS"]],
	"8": ["UTILITIES", ["1.UNIT ID", "2.DATABASE CHECK", "3.LOAD DATA KEY"]],
}
const JUMPS := {"A": "71", "B": "11", "C": "23", "D": "52", "E": "61", "F": "72"}

var _top := 0                       # the first scrolling line on the screen
var _fixed := 1                     # lines at the top that do not scroll
var _used := 0                      # lines the page has


func _init(s: SignalSite) -> void:
	super(s)
	rows = 8
	deep = 48
	clears = ["74", "72"]


func menus() -> Dictionary:
	return RACK_MENUS


func places() -> Dictionary:
	return {"timing": "11", "peds": "13", "options": "12", "clock": "41", "load": "83", "status": "71", "detectors": "51", "monitor": "61", "check": "82", "preempt": "31", "coord": "21", "log": "73"}


func takes(k: String) -> bool:
	return k in ["A", "B", "C", "D", "E", "F", "YES", "NO"]


func key(k: String) -> void:
	if not on():
		return
	if site.ctl.state == Controller.BOOT:
		return
	match k:
		"PAGE":
			# NEXT turns the page where there is one to turn, and otherwise moves a screen down.
			var was := cursor
			super(k)
			if path == "22" or path == "51" and site.ctl.detectors.size() > 44:
				_top = 0
			elif _f.is_empty():
				_scroll(rows - _fixed)
			else:
				# The screen follows the cursor, so that is what has to go down.
				var to: int = _f[clampi(was, 0, _f.size() - 1)].r + rows - _fixed
				cursor = _f.size() - 1
				for i in _f.size():
					if _f[i].r >= to:
						cursor = i
						break
		"UP", "DOWN":
			super(k)
			if _f.is_empty():
				_scroll(-1 if k == "UP" else 1)
			elif k == "UP" and _f[clampi(cursor, 0, _f.size() - 1)].r == _f[0].r:
				_top = 0
		"CLEAR", "BACK":
			# ESC first throws away what is half typed, then goes back a level.
			beep = true
			if typed != "":
				typed = ""
			else:
				_go(path.substr(0, path.length() - 1))
		"YES", "NO":
			beep = true
			_paint()
			if not _f.is_empty():
				var f := _f[clampi(cursor, 0, _f.size() - 1)]
				if f.kind == "flag":
					_store(f, k == "YES")
				elif f.kind == "pick":
					_step(1 if k == "YES" else -1)
		_:
			if JUMPS.has(k):
				beep = true
				_go(JUMPS[k])
			else:
				super(k)


func _go(to: String) -> void:
	super(to)
	_top = 0


func _scroll(by: int) -> void:
	_top = clampi(_top + by, 0, maxi(0, _used - rows))


func lines() -> Array[String]:
	_paint()
	_used = _fixed
	for i in _g.size():
		if "".join(_g[i]).strip_edges() != "":
			_used = i + 1
	# Keep the field under the cursor on the screen.
	if not _f.is_empty():
		var r: int = _f[clampi(cursor, 0, _f.size() - 1)].r
		if r >= _fixed:
			_top = clampi(_top, r - rows + 1, r - _fixed)
	_top = clampi(_top, 0, maxi(0, _used - rows))
	var out: Array[String] = []
	for i in rows:
		out.append("".join(_g[i if i < _fixed else i + _top]))
	if _used > rows:
		if _top > 0:
			out[_fixed] = out[_fixed].left(39) + "^"
		if _top + rows < _used:
			out[rows - 1] = out[rows - 1].left(39) + "v"
	if message != "":
		out[rows - 1] = (" " + message.left(38)).rpad(w)
	return out


func cursor_at() -> Vector3i:
	var c := super()
	if c.y >= _fixed:
		c.y -= _top
	return c if c.y < rows else Vector3i.ZERO


func _head(t: String) -> void:
	_put(0, 0, ("MM->%s %s" % ["->".join(path.split("")), t]).left(31))
	_put(0, 32, _hms(site.ctl.now()))


func _paint() -> void:
	_blank()
	_fixed = 1
	if not on():
		return
	var c := site.ctl
	if c.state == Controller.BOOT:
		_put(2, 10, "BRELLOW " + ("2070-L" if not SignalGear.west() else "RC-8"))
		_put(3, 10, "WAYFLINT 6.2 LOADING")
		_put(5, 10, "#".repeat(mini(20, int(c.state_t * 10.0))))
		return
	if path.length() < 2:
		_menu()
		return
	match path:
		"11": _timing()
		"12": _options()
		"13": _peds()
		"14": _arrows()
		"15": _startup()
		"16": _channels()
		"17": _sequence()
		"21": _coord_options()
		"22": _pattern()
		"23": _coordinator()
		"24": _plan_check()
		"31": _preempt()
		"41": _clock()
		"42": _day_plan()
		"51": _detectors()
		"52": _detector_status()
		"61": _monitor()
		"62": _outputs()
		"71": _status()
		"72": _log(c.alarms, "ALARMS")
		"73": _log(c.log, "EVENT LOG")
		"81": _unit()
		"82": _check()
		"83": _standard()


func _menu() -> void:
	var m: Array = RACK_MENUS[path]
	if path == "":
		_put(0, 0, "WAYFLINT 6.2  %s" % m[0])
		_put(0, 32, _hms(site.ctl.now()))
	else:
		_head(m[0])
	var half := 4
	for i in m[1].size():
		_put(1 + i % half, 1 + 20 * (i / half), m[1][i])
	if path == "":
		_put(6, 1, str(site.ctl.prog.name).to_upper().left(38))
		_put(7, 1, "%s   ALARMS %s" % ["FREE" if site.ctl.pattern == 0 else "PATTERN %d %s" % [site.ctl.pattern, Controller.COORD[site.ctl.coord]], "NONE" if site.ctl.alarms.is_empty() else str(site.ctl.alarms.size())])
	else:
		_put(7, 1, "# SELECTS   ESC = BACK")


func _phase_row(r: int) -> void:
	_put(r, 0, "PHASE     1   2   3   4   5   6   7   8")


func _timing() -> void:
	_head("PHASE TIMES")
	_phase_row(1)
	_fixed = 2
	var p := site.ctl.prog
	var r := 2
	for q: Array in [["MIN GRN", p.min_green, "num0", 2, 60, "SHORTEST GREEN, SECONDS"], ["GAP,EXT", p.passage, "num1", 0, 9.9, "GREEN EACH CAR ADDS, 0.1 S"],
			["MAX 1", p.max1, "num0", 5, 255, "LONGEST GREEN WITH A CAR WAITING"], ["MAX 2", p.max2, "num0", 5, 255, "USED WHEN PLAN 2 IS ON"],
			["YELLOW", p.yellow, "num1", 3.0, 9.9, _need("yellow")], ["RED CLR", p.red, "num1", 0, 9.9, _need("red")],
			["RED RVT", p.red_revert, "num1", 1, 9.9, "LEAST RED BEFORE GREEN AGAIN"], ["ADD INI", p.added_init, "num1", 0, 9.9, "MIN GREEN ADDED PER WAITING CAR"],
			["MAX INI", p.max_init, "num0", 0, 60, "MOST THE MINIMUM CAN GROW TO"], ["TIME B4", p.tbr, "num0", 0, 99, "SECONDS BEFORE THE GAP SHRINKS"],
			["TIME TO", p.ttr, "num0", 0, 99, "SECONDS IT TAKES TO SHRINK"], ["MIN GAP", p.min_gap, "num1", 0, 9.9, "GAP AT THE END OF THE REDUCTION"],
			["BIKE MN", p.bike_min, "num0", 0, 60, "LEAST GREEN WHEN A BICYCLE IS WAITING"]]:
		_row(r, q[0], q[1], q[2], q[3], q[4], q[5])
		r += 1
		if GameState.help >= 2 and q[0] in ["YELLOW", "RED CLR"]:
			_put(r, 0, " NEEDS")
			for n in range(1, 9):
				if p.in_use[n] and p.speed[n] > 0:
					var need: float = Controller.ite_yellow(p.speed[n]) if q[0] == "YELLOW" else (Controller.ite_red(p.speed[n], p.width_ft[n]) if p.width_ft[n] > 0 else 1.0)
					_put(r, 8 + (n - 1) * 4, "%3.1f" % need)
			r += 1


func _options() -> void:
	_head("PHASE OPTIONS")
	_put(1, 0, "PHASE         1  2  3  4  5  6  7  8")
	_fixed = 2
	_option_rows(2)
	_put(9, 0, "TIMING PLAN")
	var p := site.ctl.prog
	_field(9, 14, 1, "pick", "TIMING PLAN", func() -> int: return p.plan, func(v: int) -> void: p.plan = v, 0, 0, "2 USES MAX 2", [1, 2])


func _peds() -> void:
	_head("PED TIMES")
	_put(1, 0, "PHASE          2     4     6     8")
	_fixed = 2
	_ped_rows(2)
	if GameState.help >= 2:
		_ped_help(7)


func _arrows() -> void:
	_head("FLASH YEL ARROW")
	_arrow_rows(1)


func _startup() -> void:
	_head("UNIT START + FLASH")
	_startup_rows(1)


func _channels() -> void:
	_head("CHANNELS")
	_put(1, 0, "CH SOURCE    FLASH  CH SOURCE    FLASH")
	_fixed = 2
	_channel_rows(2)


func _sequence() -> void:
	_head("SEQUENCE")
	_sequence_rows(1)


func _coord_options() -> void:
	_head("MODES")
	_coord_rows(1)


func _pattern() -> void:
	_pattern_rows(1)


func _plan_check() -> void:
	_head("PLAN CHECK")
	_plan_rows(1)


func _coordinator() -> void:
	_head("COORD STATUS")
	var c := site.ctl
	_put(1, 0, "MODE %-8s PATTERN %s" % [c.prog.mode, "FREE" if c.pattern == 0 else str(c.pattern)])
	_put(2, 0, "SYNC %s" % Controller.COORD[c.coord])
	if c.coordinated():
		var e := fposmod(c._master() - c.offset - c.lc + c.cycle / 2.0, c.cycle) - c.cycle / 2.0
		_put(3, 0, "CYCLE %3d  OFFSET %3d  ERROR %+3d" % [roundi(c.cycle), roundi(c.offset), roundi(e)])
		_put(4, 0, "MASTER %3d   LOCAL %3d" % [int(c._master()), int(c.lc)])
		_put(5, 0, "FORCE OFF")
		for q in range(1, 9):
			if c.prog.in_use[q]:
				_put(6 + (q - 1) / 4, ((q - 1) % 4) * 10, "P%d %3d" % [q, roundi(c.fo[q])])


func _preempt() -> void:
	_head("PREEMPT TEST")
	_preempt_rows(2)


func _clock() -> void:
	_head("SET CLOCK")
	_clock_rows(2)


func _day_plan() -> void:
	_head("DAY PLAN 1")
	_put(1, 0, "EVENT  TIME    PATTERN  0=FREE 255=FLASH")
	_fixed = 2
	_day_rows(2)


func _detectors() -> void:
	_head("DET PARAMETERS")
	_put(1, 0, "DET PHASE MODE    DELAY EXTEND  FAILED")
	_fixed = 2
	_detector_rows(2, 44)


func _detector_status() -> void:
	_head("DET STATUS")
	var d := site.ctl.detectors
	for k in mini(80, d.size()):
		var q: Dictionary = d[k]
		_put(1 + k / 2, 20 * (k % 2), "%2d P%d %s" % [k + 1, q.phase, "FAILED" if q.failed else ("ON %4d S" % mini(9999, int(q.t_on)) if q.on else "off")])


func _monitor() -> void:
	var b := site.cab
	_head("MONITOR")
	_put(1, 0, "STATE  %s" % ["OFF", "START-UP", "OK", "FAULT  " + b.fault][b.m_state])
	if b.m_state == Cabinet.M_FAULT:
		_put(2, 0, "CHAN %s  AT %s" % [b.channels_text(b.fault_ch), _hms(b.fault_time)])
	else:
		_put(2, 0, "24V %s   HEALTH LINE %s" % ["OK" if b.dc_v() > 20.0 else "LOW", "OK" if site.ctl.cvm else "OFF"])
	_put(3, 0, "CHANNEL     1234567890123456")
	_field_rows(4)


func _outputs() -> void:
	_head("OUTPUTS")
	_put(2, 0, "CHANNEL    1234567890123456")
	for c in 3:
		var a := ""
		for ch in range(1, 17):
			a += "-" if not site.cab.used[ch] else ("X" if site.ctl.out[ch] & (1 << c) else ".")
		_put(3 + c, 0, "%s        %s" % [["RED", "YEL", "GRN"][c], a])
	_put(6, 0, "1-8 PHASES  9-12 PEDS  13-16 ARROWS" if site.cab.bike_ch == 0 else "1-8 PHASES  9-12 PEDS  %d BICYCLES" % site.cab.bike_ch)


func _status() -> void:
	var c := site.ctl
	var p := c.prog
	var top := "%s %s" % [Controller.COORD[c.coord], "" if c.pattern == 0 else "PAT %d CYC %d" % [c.pattern, roundi(c.cycle)]]
	match c.state:
		Controller.START_FLASH: top = "START FLASH %.1f" % maxf(0.0, p.start_flash - c.state_t)
		Controller.START_RED: top = "START ALL RED"
		Controller.FLASHING: top = "PROGRAM FLASH"
	if c.stop_time:
		top = "STOP TIME"
	elif c.manual:
		top = "MANUAL CONTROL"
	elif c.preempt_name() != "NONE":
		top = "PREEMPT " + c.preempt_name()
	_put(0, 0, top.left(31))
	_put(0, 32, _hms(c.now()))
	for r in 2:
		_put(1 + r, 0, "R%d P%s %-7s %5.1f  MAX %3d  END %s" % [r + 1, c.phase[r] if c.phase[r] else "-", c.interval_name(r), c.left_of(r), _max_left(r), Controller.WHY[c.ended[r]]])
	var colour := ""
	var nx := ""
	for q in range(1, 9):
		colour += ({0: ".", 1: "R", 2: "Y", 4: "G"}[c.out[q]] if p.in_use[q] else "-") + "  "
		nx += ("N" if q in [c.next[0], c.next[1]] else ".") + "  "
	_put(3, 0, "PHASE     1  2  3  4  5  6  7  8")
	_put(4, 0, "SIGNAL    " + colour)
	_put(5, 0, "VEH CALL")
	_put(6, 0, "PED")
	_put(7, 0, "NEXT      " + nx)
	for q in range(1, 9):
		if p.in_use[q]:
			_field(5, 7 + q * 3, 1, "act", _call_mark(q), func() -> void: pass, func() -> void: c.place_call(q), 0, 0, "ENT PLACES A CALL")
	for q: int in Controller.PEDS:
		if p.ped_use[q]:
			_field(6, 7 + q * 3, 1, "act", "P" if c.ped_call[q] else ".", func() -> void: pass, func() -> void: c.place_call(q, true), 0, 0, "ENT PLACES A WALK CALL")
			_put(6, 8 + q * 3, ["D", "W", "C"][c.ped[q]])


func _log(list: Array, title: String) -> void:
	_head(title)
	for i in mini(deep - 1, list.size()):
		var e: Array = list[list.size() - 1 - i]
		_put(1 + i, 0, "%s %s" % [_hms(e[0]), str(e[1]).left(29)])
	if list.is_empty():
		_put(3, 3, "EMPTY")


func _unit() -> void:
	_head("UNIT ID")
	_put(2, 1, "BRELLOW %s   WAYFLINT 6.2" % ("2070-L" if not SignalGear.west() else "RC-8"))
	_put(3, 1, "SERIAL  K%05d    SIGNAL  %04d" % [40210 + site.id * 13, site.id + 1])
	_put(4, 1, str(site.ctl.prog.name).to_upper().left(38))
	_put(6, 1, "DATA KEY  PRESENT")


func _check() -> void:
	_head("DATABASE CHECK")
	_check_rows(1)


func _standard() -> void:
	_head("LOAD DATA KEY")
	_put(2, 1, "LOADS THE FILED TIMING FOR THIS SIGNAL")
	_put(3, 1, "OVER WHAT IS IN THE UNIT.")
	_load_field(5)
