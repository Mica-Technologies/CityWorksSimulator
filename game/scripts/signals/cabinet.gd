class_name Cabinet
extends RefCounted
## What is inside a signal cabinet, as a circuit: the utility supply, breakers, switches, load
## switches, flasher, flash transfer relays, the conflict monitor and the field terminals. A fault
## is a change to one part of it; everything a technician sees (a flash, a monitor display, a
## meter reading) follows from the voltages.

const DT := 0.1
const LINE := 120.0
enum { DARK, NORMAL, FLASH }
enum { M_OFF, M_START, M_MONITOR, M_FAULT }
const COLOURS := ["R", "Y", "G"]

## How the monitor names each fault, and whether only the RESET button clears it.
const LATCHED := ["CONFLICT", "RED FAIL", "DUAL IND", "SHORT YELLOW", "PROGRAM CARD"]
const SAG := 6.4                    # volts a tired supply loses when it is warm
const WARMS := 120.0                # seconds from cold to warm with the signal running
const COOLS := 60.0
const TRIP := {"CONFLICT": 0.35, "RED FAIL": 0.85, "DUAL IND": 0.40, "CVM": 0.15, "24V-1": 0.15}

var ctl: Controller
var family := "nema"                # "nema" or "332"
var mode := NORMAL
var used := PackedByteArray()       # channels that are wired
var bike_ch := 0                    # the channel its bicycle faces hang on, or 0

# --- power and switches
var utility := true
var battery := {}                   # empty where there is none: {cap, left} in seconds
var bbs := {"in": true, "bad": {}}         # the batteries of it: bad = {"dead": true}
var bypass := false                 # the backup is switched out, so that its batteries can be changed
var bbs_open := false               # the door of its cabinet, where that is one to open
var generator := false              # one stands beside the cabinet, plugged in and running
var inlet := "LINE"                 # the transfer switch: "LINE" or "GEN", never both
var breaker := {"main": true, "signal": true, "aux": true}
var sw := {"controller": true, "stop_time": "AUTO", "flash": false, "police_flash": false, "police_signals": true, "police_manual": false}

# --- parts. Each has `in` (it is in its socket) and `bad`, a dictionary of what is wrong with it.
var ls: Array[Dictionary] = []      # load switches, 1-16: bad = {"R": "open"|"short"|"weak"}
var ftr: Array[Dictionary] = []     # flash transfer relays, 1-6; relay n moves channels 2n-1 and 2n, or their equals
var flasher := {"in": true, "bad": {}}      # bad = {"1": true, "2": true}
var supply := {"in": true, "bad": {}}       # bad = {"dead": true}, {"low": volts} or {"tired": true}, which sags as it warms up
var warm := 0.0                     # how far a tired supply has warmed up, 0 to 1
var unit_kind := "shelf"               # which controller it takes: a shelf unit, or one that slides in a rack
var unit := {"in": true, "bad": {}}         # the controller: bad = {"dead": true} or {"screen": true}
var contactor := {"in": true, "bad": {}}
var surge := {"in": true, "bad": {}}
var evp := {"in": true, "bad": {}}          # the emergency vehicle card, in the last slot of the detector rack: bad = {"dead": true}
var rail_call := false                      # the railroad has opened its circuit: a train
var link := {"in": true, "bad": {}}         # the relay the railroad works: bad = {"open": true}
var cards: Array[Dictionary] = []   # detector cards, 1-8: two channels each

# --- the monitor
var mmu := {"in": true, "bad": {}, "card": true}
var card_bad := ""                  # what is wrong with its program card: "dirty" contacts, or "wrong", made for another signal
var permit := {}                    # "a-b": true, the pairs its program card allows
var m_state := M_OFF
var m_t := 0.0
var fault := ""
var fault_ch: Array = []
var fault_volts := PackedFloat32Array()
var fault_time := 0.0
var m_log: Array = []               # [seconds of the day, text, channels]
var _timer := {}
var _yellow := PackedFloat32Array()
var _was_green := PackedByteArray()
var _min_yellow := 9.0

# --- field side. Index is channel * 3 + colour (0 red, 1 yellow, 2 green).
var volts := PackedFloat32Array()
var ls_out := PackedFloat32Array()
var lamp := PackedByteArray()       # 1 where the lamps of that circuit are fed
var last_lit := PackedFloat32Array()    # when each circuit last was
var open_wire := {}                 # circuit index -> true: broken between the terminal and the street
var lifted := {}                    # channel -> true: the technician has lifted its field wires
var shorts: Array = []              # [circuit, circuit]: two wires touching
var grounded := {}                  # circuit index -> true: a wire on ground, which trips the breaker
var load_n := PackedInt32Array()    # how many lamps hang on each circuit
var flash_prog := PackedByteArray() # by channel: 0 dark, 1 red, 2 yellow
var _flash_t := 0.0
var _loss := 0.0
var t := 0.0
var events: Array = []              # things that just happened, for sounds: "relay", "breaker"


func _init(c: Controller) -> void:
	ctl = c
	for i in 17:
		ls.append({"in": true, "bad": {}})
	for i in 7:
		ftr.append({"in": true, "bad": {}})
	for i in 9:
		cards.append({"in": true, "bad": {}})
	used.resize(17)
	_was_green.resize(17)
	_yellow.resize(17)
	flash_prog.resize(17)
	for a: PackedFloat32Array in [volts, ls_out, fault_volts]:
		a.resize(51)
	volts.resize(51)
	ls_out.resize(51)
	fault_volts.resize(51)
	lamp.resize(51)
	last_lit.resize(51)
	last_lit.fill(-9.0)
	load_n.resize(51)


## The phase a channel belongs to.
static func phase_of(ch: int) -> int:
	return ch if ch <= 8 else ((ch - 8) * 2 if ch <= 12 else (ch - 13) * 2 + 1)


static func channel_name(ch: int) -> String:
	if ch <= 8:
		return "Phase %d" % ch
	return "Ped %d" % phase_of(ch) if ch <= 12 else "Phase %d flashing arrow" % phase_of(ch)


## What a channel is for at this signal.
func name_of(ch: int) -> String:
	if not ctl.prog.hybrid.is_empty():
		return Hybrid.channel_name(ch)
	return "Bicycles, with phases 2 and 6" if ch == bike_ch and ch > 0 else channel_name(ch)


## Which pairs the card should allow: movements whose paths do not cross, or who yield by rule.
static func may_run(a: int, b: int) -> bool:
	var p := phase_of(a)
	var q := phase_of(b)
	if Controller.GROUP[p] != Controller.GROUP[q]:
		return false
	if a >= 13 or b >= 13:
		return true
	return p == q or Controller.RING[p] != Controller.RING[q]


func key(a: int, b: int) -> String:
	return "%d-%d" % [mini(a, b), maxi(a, b)]


## The same, for the monitor, which asks about every pair that runs ten times a second at every signal.
static var _keys: Array[String] = []

func _key(a: int, b: int) -> String:
	if _keys.is_empty():
		_keys.resize(17 * 17)
		for x in 17:
			for y in 17:
				_keys[x * 17 + y] = key(x, y)
	return _keys[a * 17 + b]


func program_card() -> void:
	permit.clear()
	card_bad = ""
	for a in range(1, 17):
		for b in range(a + 1, 17):
			if Controller.GROUP[phase_of(a if b == bike_ch else b)] == 0 if bike_ch > 0 and bike_ch in [a, b] else may_run(a, b):
				permit[key(a, b)] = true


## Whether the monitor can read its card.
func card_ok() -> bool:
	return mmu.card and card_bad != "dirty"


## Another signal's card gets into this monitor: it does not allow a pair of greens that belong together here. The channels of the
## pair, or [] where no two go together.
func wrong_card() -> Array:
	var on := pair_of_greens()
	if not on.is_empty():
		card_bad = "wrong"
		permit.erase(key(on[0], on[1]))
	return on


## Two directions of one street, which have their green together.
func pair_of_greens() -> Array:
	for on: Array in [[2, 6], [4, 8]]:
		if used[on[0]] and used[on[1]]:
			return on
	return []


# ---------------------------------------------------------------- questions for the meter

const WEAK := 0.4                   # below this much of its battery the signal goes to flash

## Where the power comes from now: "utility", "generator", "battery" or "".
func source() -> String:
	if inlet == "LINE" and utility:
		return "utility"
	if inlet == "GEN" and generator:
		return "generator"
	return "battery" if battery.get("left", 0.0) > 0.0 and bbs_good() else ""


## Whether the batteries could carry the signal if they had to.
func bbs_good() -> bool:
	return bbs.in and bbs.bad.is_empty() and not bypass


func weak_battery() -> bool:
	return source() == "battery" and battery.left < battery.cap * WEAK


func run_battery(secs: float) -> void:
	if battery.is_empty() or not bbs_good():
		return
	battery.left = maxf(0.0, battery.left - secs) if source() == "battery" else minf(battery.cap, battery.left + secs * 0.3)


func line_v() -> float:
	return LINE if source() != "" else 0.0


func main_v() -> float:
	return line_v() if breaker.main else 0.0


func filtered_v() -> float:
	return main_v() if breaker.signal else 0.0


func dc_v() -> float:
	if filtered_v() < 80.0 or not supply.in or supply.bad.has("dead"):
		return 0.0
	return 24.6 - SAG * warm if supply.bad.has("tired") else float(supply.bad.get("low", 24.6))


func bus_v() -> float:
	return filtered_v() if mode == NORMAL and contactor.in and not contactor.bad.has("open") else 0.0


func controller_on() -> bool:
	return filtered_v() > 80.0 and sw.controller and unit.in and not unit.bad.has("dead")


func healthy() -> bool:
	return mode == NORMAL and m_state == M_MONITOR


## What a meter shows on a test point, volts. `name` is "line", "main", "filtered", "bus", "24v",
## "cvm", or "out:<ch>:<colour>", "field:<ch>:<colour>", "in:<ch>:<colour>".
func read(name: String) -> float:
	var n := Dice.looks.randf_range(-0.4, 0.4)
	match name:
		"line": return maxf(0.0, line_v() + n * 2.0) if line_v() > 0.0 else absf(n) * 0.4
		"main": return maxf(0.0, main_v() + n * 2.0) if main_v() > 0 else absf(n) * 0.4
		"filtered": return maxf(0.0, filtered_v() + n * 2.0) if filtered_v() > 0 else absf(n) * 0.4
		"bus": return bus_v() + n * 2.0 if bus_v() > 0 else absf(n) * 0.4
		"24v": return maxf(0.0, dc_v() + n * 0.2)
		"service": return maxf(0.0, LINE + n * 2.0) if utility else absf(n) * 0.4
		"string": return absf(n) * 0.1 if not bbs.in else ((31.2 if not bbs.bad.is_empty() else (54.2 if source() != "battery" else 46.0 + 5.0 * battery.left / battery.cap)) + n * 0.3)
		"rail": return absf(n) * 0.2 if rail_call else 24.3 + n
		"link": return dc_v() + n * 0.3 if link.in and not link.bad.has("open") and not rail_call and dc_v() > 5.0 else absf(n) * 0.2
		"cvm": return 0.4 + absf(n) if controller_on() and ctl.cvm else 24.1 + n
	var b := name.split(":")
	var ch := int(b[1])
	var i := ch * 3 + int(b[2])
	match b[0]:
		"out": return ls_out[i] + n if ls_out[i] > 1.0 else absf(n)
		"in":
			if dc_v() < 5.0:
				return absf(n) * 0.1
			return 0.5 + absf(n) if controller_on() and ctl.out[ch] & (1 << int(b[2])) else dc_v() + n * 0.3
		"field":
			if volts[i] < 5.0 and mode == NORMAL and used[ch] and (load_n[i] == 0 or lifted.has(ch) or open_wire.has(i)) and int(b[2]) != 1:
				return 38.0 + n * 6.0     # a ghost: leakage into nothing
			return volts[i] + n if volts[i] > 5.0 else absf(n) * 4.0
	return 0.0


## The meter's face for a test point. On a field wire with the power off it reads ohms to ground.
func reading(name: String) -> String:
	if name.begins_with("field:") and filtered_v() < 80.0:
		var b := name.split(":")
		return "0 V  %s" % ("0.4 \u03a9" if grounded.has(int(b[1]) * 3 + int(b[2])) else "OL")
	return ("%.1f V DC" if name in ["24v", "cvm", "rail", "link", "string"] or name.begins_with("in:") else "%.0f V AC") % read(name)


# ---------------------------------------------------------------- one tenth of a second

func tick() -> void:
	t += DT
	_flash_t = fposmod(_flash_t + DT, 1.0)
	if supply.bad.has("tired"):
		# Running the street is what loads it. In flash it cools again.
		warm = clampf(warm + (DT / WARMS if mode == NORMAL else -DT / COOLS), 0.0, 1.0)
	var live := filtered_v() > 80.0
	# The controller.
	var on := controller_on()
	if on:
		if ctl.state == Controller.BOOT and ctl.state_t == 0.0:
			ctl.power_up()
		ctl.stop_time = sw.stop_time == "STOP" or (sw.stop_time == "AUTO" and m_state == M_FAULT)
		ctl.manual = sw.police_manual
		ctl.tick()
	elif ctl.state != Controller.BOOT or ctl.state_t > 0.0:
		ctl.power_down()
	_monitor(live, on)
	# What the cabinet is doing as a whole.
	var was := mode
	if not live or not sw.police_signals:
		mode = DARK
	elif sw.flash or sw.police_flash or weak_battery() or m_state != M_MONITOR or not mmu.in:
		mode = FLASH
	else:
		mode = NORMAL
	if mode != was:
		events.append("relay")
		if mode == NORMAL and on and ctl.state in [Controller.RUN, Controller.START_RED]:
			ctl.leave_flash()
	_drive(on)
	# A surge protector that lightning has burnt through is a short across the line.
	if surge.in and surge.bad.has("short") and breaker.main and line_v() > 0.0:
		breaker.main = false
		events.append("breaker")
	if breaker.signal and main_v() > 0.0 and mode != DARK:
		for i: int in grounded:
			if volts[i] > 60.0 and not lifted.has(i / 3):
				breaker.signal = false
				events.append("breaker")
				break


func _drive(on: bool) -> void:
	volts.fill(0.0)
	ls_out.fill(0.0)
	if mode == DARK:
		lamp.fill(0)
		return
	var bus := bus_v()
	var dc := dc_v() > 18.0
	for ch in range(1, 17):
		if not used[ch]:
			continue
		var l := ls[ch]
		if bus > 0.0 and l.in and l.bad.is_empty():
			var out: int = ctl.out[ch] if on and dc else 0
			for c in 3:
				ls_out[ch * 3 + c] = bus if out & (1 << c) else 1.5
		elif bus > 0.0 and l.in:
			for c in 3:
				var bad: String = l.bad.get(COLOURS[c], "")
				var called: bool = on and dc and (ctl.out[ch] & (1 << c)) != 0
				var v := bus if called else 1.5
				if bad == "open":
					v = 0.0
				elif bad == "short":
					v = bus
				elif bad == "weak" and called:
					v = 74.0
				ls_out[ch * 3 + c] = v
		var r := ftr[relay_of(ch)]
		if mode == NORMAL:
			for c in 3:
				volts[ch * 3 + c] = ls_out[ch * 3 + c]
			# What the load switch sends out goes through the relay, also when nothing flashes.
			if (not r.in or r.bad.has("normal")) and flash_prog[ch] > 0:
				volts[ch * 3 + flash_prog[ch] - 1] = 0.0
		elif flash_prog[ch] > 0 and flasher.in and r.in and not r.bad.has("flash"):
			# Two circuits that alternate: yellow with red, so half the lamps are always lit.
			var side := flash_side(ch)
			var lit := _flash_t < 0.5 if side == "1" else _flash_t >= 0.5
			if (lit or flasher.bad.has("stuck" + side)) and not flasher.bad.has(side):
				volts[ch * 3 + flash_prog[ch] - 1] = LINE
		if r.bad.has("weld") and mode == NORMAL and flash_prog[ch] > 0:
			volts[ch * 3 + flash_prog[ch] - 1] = LINE if _flash_t < 0.5 else 0.0
	for s: Array in shorts:
		if lifted.has(s[0] / 3) or lifted.has(s[1] / 3):
			continue
		var v := maxf(volts[s[0]], volts[s[1]])
		volts[s[0]] = v
		volts[s[1]] = v
	for i in range(3, 51):
		lamp[i] = 1 if volts[i] > 60.0 and not open_wire.has(i) and not lifted.has(i / 3) else 0
		if lamp[i]:
			last_lit[i] = t


## Which of the flasher's two circuits a channel is on.
func flash_side(ch: int) -> String:
	return "1" if flash_prog[ch] == 2 or ch in [4, 8] else "2"


## Whether a channel's lamps get their turn in flash: its relay hands them over, and its side of the flasher works.
func flashes(ch: int) -> bool:
	var r := ftr[relay_of(ch)]
	return flash_prog[ch] > 0 and flasher.in and r.in and not r.bad.has("flash") and not flasher.bad.has(flash_side(ch)) and not flasher.bad.has("stuck" + flash_side(ch))


## The channels that go over to the flasher with one relay.
func on_relay(n: int) -> Array:
	return range(1, 17).filter(func(ch: int) -> bool: return used[ch] and flash_prog[ch] > 0 and relay_of(ch) == n)


## The relays with two channels that rest on red: losing one takes the red of both.
func red_pairs() -> Array:
	return range(1, 7).filter(func(n: int) -> bool:
		var l := on_relay(n)
		return l.size() == 2 and l.all(func(ch: int) -> bool: return ch <= 8 and flash_prog[ch] == 1))


static func relay_of(ch: int) -> int:
	return [0, 1, 2, 3, 4, 1, 2, 3, 4, 5, 5, 5, 5, 6, 6, 6, 6][ch]


# ---------------------------------------------------------------- the monitor

func _monitor(live: bool, on: bool) -> void:
	if not live or not mmu.in or mmu.bad.has("dead"):
		if m_state != M_FAULT or not mmu.in:
			m_state = M_OFF
		m_t = 0.0
		_timer.clear()
		return
	m_t += DT
	var cvm := on and ctl.cvm
	var dc := dc_v() > 20.0
	match m_state:
		M_OFF:
			m_state = M_START
			m_t = 0.0
		M_START:
			if not card_ok():
				_trip("PROGRAM CARD", [])
			elif m_t >= 7.0 and cvm and dc:
				_resume()
		M_FAULT:
			if fault not in LATCHED and m_t > 6.0 and cvm and dc and (fault != "24V-1" or dc_v() > 22.0):
				_resume()
		M_MONITOR:
			_watch(cvm, dc)


func _resume() -> void:
	m_state = M_MONITOR
	m_t = 0.0
	fault = ""
	fault_ch = []
	_timer.clear()
	_yellow.fill(0.0)
	_was_green.fill(0)


func _watch(cvm: bool, dc: bool) -> void:
	if not card_ok():
		_trip("PROGRAM CARD", [])
		return
	_held("CVM", not cvm, [])
	_held("24V-1", not dc, [])
	if mode != NORMAL or m_t < 0.5:
		_yellow.fill(0.0)
		_was_green.fill(0)
		return
	if not ctl.prog.hybrid.is_empty():
		Hybrid.watch(self)
		return
	var go: Array[int] = []
	var red_fail := []
	var dual := []
	for ch in range(1, 17):
		if not used[ch]:
			continue
		var r := volts[ch * 3] > 60.0
		var y := volts[ch * 3 + 1] > 20.0
		var g := volts[ch * 3 + 2] > 20.0
		var car := ch <= 8 or ch == bike_ch     # three colours, one of them always lit
		# A yellow arrow gives way to nobody either: on a flashing arrow's channel it counts as well.
		if g or y and (car or ch > 12):
			go.append(ch)
		if car:
			if not r and volts[ch * 3 + 1] < 60.0 and volts[ch * 3 + 2] < 60.0:
				red_fail.append(ch)
			if (r and (y or g)) or (y and g):
				dual.append(ch)
			# Yellow must follow green, and last.
			if y and not g:
				_yellow[ch] += DT
			elif r and not g and _was_green[ch]:
				if _yellow[ch] < 2.65:
					_min_yellow = _yellow[ch]
					_trip("SHORT YELLOW", [ch])
					return
				_was_green[ch] = 0
			if g:
				_was_green[ch] = 1
				_yellow[ch] = 0.0
		elif ch <= 12:
			if r and g:
				dual.append(ch)
		else:
			# A flashing arrow is dark for half of each second; its own green arrow counts for it too.
			if not r and volts[ch * 3 + 1] < 60.0 and volts[ch * 3 + 2] < 60.0 and volts[phase_of(ch) * 3 + 2] < 60.0:
				red_fail.append(ch)
			if (r and (y or g)) or (y and g):
				dual.append(ch)
	var bad := []
	for i in go.size():
		for j in range(i + 1, go.size()):
			if not permit.has(_key(go[i], go[j])):
				for c: int in [go[i], go[j]]:
					if c not in bad:
						bad.append(c)
	_held("CONFLICT", not bad.is_empty(), bad)
	var failed := red_fail
	if not red_fail.is_empty() or not _timer.is_empty():
		# A flashing arrow that is only between two flashes when it trips is not one that failed.
		for ch in range(13, 17):
			var key := "DARK %d" % ch
			if ch in red_fail:
				_timer[key] = _timer.get(key, 0.0) + DT
			else:
				_timer.erase(key)
		failed = red_fail.filter(func(ch: int) -> bool: return ch < 13 or _timer["DARK %d" % ch] > 0.65)
	_held("RED FAIL", not red_fail.is_empty(), failed if not failed.is_empty() else red_fail)
	_held("DUAL IND", not dual.is_empty(), dual)


func _held(what: String, on: bool, chans: Array) -> void:
	if m_state != M_MONITOR:
		return
	if not on:
		_timer.erase(what)
		return
	_timer[what] = _timer.get(what, 0.0) + DT
	if _timer[what] >= TRIP[what]:
		_trip(what, chans)


func _trip(what: String, chans: Array) -> void:
	m_state = M_FAULT
	m_t = 0.0
	fault = what
	fault_ch = chans
	fault_volts = volts.duplicate()
	fault_time = ctl.clock
	m_log.append([ctl.clock, what, chans.duplicate()])
	if m_log.size() > 60:
		m_log.remove_at(0)


## The RESET button. A fault that is still there comes straight back.
func reset() -> void:
	if m_state == M_FAULT:
		if fault == "PROGRAM CARD" and not card_ok():
			return
		m_state = M_START
		m_t = 5.0
		fault = ""
		fault_ch = []
		_timer.clear()


func channels_text(chans: Array) -> String:
	var s := ""
	for c: int in chans:
		s += " %d" % c
	return s.strip_edges()


## The monitor's display, four lines of twenty.
func screen() -> Array[String]:
	if m_state == M_OFF:
		return ["", "", "", ""]
	var c := "%02d:%02d:%02d" % [int(ctl.clock / 3600.0), int(ctl.clock / 60.0) % 60, int(ctl.clock) % 60]
	if m_state == M_START:
		return ["STARTUP DELAY", c, "WAITING FOR:", "CONTROLLER" if not ctl.cvm else ("+24V" if dc_v() < 20 else "MIN FLASH")]
	if m_state == M_MONITOR:
		return ["MONITOR OK" if not (sw.flash or sw.police_flash or weak_battery()) else "LOCAL FLASH", c, "LINE %dV 60.0HZ" % roundi(line_v() + 0.4), "RED ENABLE ON" if mode == NORMAL else "RED ENABLE OFF"]
	match fault:
		"CONFLICT", "DUAL IND", "RED FAIL":
			var s := ""
			for ch: int in fault_ch.slice(0, 2):
				if fault == "CONFLICT":
					s += "%dG %dV  " % [ch, roundi(maxf(fault_volts[ch * 3 + 2], fault_volts[ch * 3 + 1]))]
				else:
					s += "%dR%d Y%d G%d " % [ch, roundi(fault_volts[ch * 3]), roundi(fault_volts[ch * 3 + 1]), roundi(fault_volts[ch * 3 + 2])]
			return ["%s %dMS" % [fault, roundi(TRIP[fault] * 1000)], "CH " + channels_text(fault_ch), s.strip_edges(), "RESET REQUIRED"]
		"SHORT YELLOW":
			return ["CLEARANCE FAIL", "CH " + channels_text(fault_ch), "YELLOW %.1fS" % _min_yellow, "RESET REQUIRED"]
		"24V-1":
			return ["+24V MONITOR 1", "NOW %.1f VDC" % dc_v(), "AUTO RESTART", "WHEN > 22V"]
		"CVM":
			return ["CVM FAULT", "CONTROLLER VOLTAGE", "MONITOR INPUT FALSE", "AUTO RESTART"]
		"PROGRAM CARD":
			return ["PROGRAM CARD", "NOT SEATED", "", "RESET REQUIRED"]
	return [fault, "", "", ""]
