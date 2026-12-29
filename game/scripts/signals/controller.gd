class_name Controller
extends RefCounted
## An actuated eight-phase, dual-ring controller, stepped ten times a second: detector calls,
## minimum, passage and maximum greens, gap reduction, pedestrian timing, coordination by time of
## day, preemption, manual control, start-up and flash. It knows nothing of the scene; what it wants
## lit goes out through `out`, and the cabinet decides what really happens.
##
## `prog` is the database a technician edits at the front panel.

const TICK := 0.1
const RING: Array[int] = [0, 0, 0, 0, 0, 1, 1, 1, 1]
const GROUP: Array[int] = [0, 0, 0, 1, 1, 0, 0, 1, 1]
const SEQ := [[1, 2, 3, 4], [5, 6, 7, 8]]
const PEDS: Array[int] = [2, 4, 6, 8]

enum { IDLE, GREEN, YELLOW, RED_CLR, REVERT }
enum { DONT_WALK, WALK, CLEAR }
enum { BOOT, START_FLASH, START_RED, RUN, FLASHING }
## Lamp bits of an output channel. A pedestrian channel uses R for the hand and G for the walk.
const R := 1
const Y := 2
const G := 4
const WHY := ["", "GAP", "MAX", "FORCE", "PREMPT", "MANUAL", "REST", "BUS"]
const COORD := ["FREE", "IN STEP", "ADD", "SUBTRACT"]

## Programmed values by phase; index 0 is unused.
enum { NO_TRAIN, CLEAR_TRACK, TRAIN_DWELL }
const TSP_HOLD := 10.0               # the most green a late bus is given beyond what the phase was due, s
const TSP_REST := 90.0              # and how long the signal then runs as it always does
const EVP_MAX := 120.0              # an emergency call longer than this is a fault, and is let go
const PHASE_KEYS := {
	"min_green": 7.0, "bike_min": 0.0, "passage": 2.5, "max1": 30.0, "max2": 40.0, "yellow": 4.0, "red": 2.0, "red_revert": 2.0,
	"added_init": 0.0, "max_init": 0.0, "tbr": 0.0, "ttr": 0.0, "min_gap": 2.0, "walk": 0.0, "ped_clear": 0.0, "adv_walk": 0.0,
}
const FLAG_KEYS := ["in_use", "no_backup", "ped_use", "recall", "max_recall", "soft_recall", "ped_recall", "lock", "dual_entry", "simult_gap", "rest_walk", "omit"]

var prog := {}
## Output channels 1-16: 1-8 vehicle phases, 9-12 pedestrian 2 4 6 8, 13-16 flashing yellow arrows, and on one of
## them that no arrow uses the bicycle face, `bike_ch`: an overlap, green while any of the phases in `bike` is.
var out := PackedInt32Array()
var state := BOOT
var state_t := 0.0
var start_yellow := 0.0
var cvm := false                    # the health line the monitor watches
var log: Array = []                 # [seconds of the day, text], newest last
var alarms: Array = []

# --- inputs
var clock := 0.0                    # true time of day, seconds
var clock_error := 0.0              # what this unit's own clock is off by
var detectors: Array[Dictionary] = []   # {phase, delay, extend, mode, on, failed, t_on, t_off}
var ped_button := PackedByteArray()
var stop_time := false
var manual := false
var advance_press := false
var preempt := 0                    # a test call from the front panel: the through phase it is for, or 0
var evp_in := 0                     # the through phase an emergency vehicle wants, or 0
var tsp_in := 0                     # the through phase a late bus asks a little help for, or 0
var rail_in := false                # the railroad says a train is coming
var rail_test := 0.0                # seconds left of a test call on the same input
var flash_input := false

# --- running state
var pre := 0                        # the through phase preemption holds now, or 0
var tsp := 0                        # the through phase that has priority now, or 0: see _priority
var tsp_held := 0.0                 # green it has been given beyond its due
var rail_st := NO_TRAIN             # what the railroad preempt is doing
var rail_t := 0.0                   # green given to clear the track, so far
var phase := PackedInt32Array([0, 0])
var iv := PackedInt32Array([IDLE, IDLE])
var t := PackedFloat32Array([0, 0])
var green_t := PackedFloat32Array([0, 0])
var gap_t := PackedFloat32Array([0, 0])
var max_t := PackedFloat32Array([0, 0])
var red_t := PackedFloat32Array([0, 0])
var lead_t := PackedFloat32Array([0, 0])     # left of the walk's head start, while the cars beside it still have red
var next := PackedInt32Array([0, 0])
var ended := PackedInt32Array([0, 0])
var prev := PackedInt32Array([0, 0])
var at_barrier: Array[bool] = [false, false]
var gapped: Array[bool] = [false, false]
var ped := PackedInt32Array()
var ped_t := PackedFloat32Array()
var call := PackedByteArray()
var ped_call := PackedByteArray()
var extending := PackedByteArray()
var bike_call := PackedByteArray()  # a rider has been seen waiting: this phase owes the bicycle minimum
var bike_show := R                  # what the bicycle overlap shows
var bike_t := 99.0
var arrivals := PackedInt32Array()
var group := 0
var pending := -1
var pattern := 0
var coord := 0                      # an index into COORD
var lc := 0.0                       # local cycle second, 0 at the coordinated yield
var fo := PackedFloat32Array()
var cycle := 0.0
var offset := 0.0
var _coord_ok := false
var _roomy := false                 # whether the plan's cycle may be run a sixth shorter
var _plan_key := 0
var _flash_t := 0.0
var _pre_t := 0.0
var _pre_late := false              # an emergency call has gone on too long to be true
var _pre_was := 0
var _tsp_rest := 0.0
var beat := 0
var hy := 0                          # where a hybrid beacon is in its round: see Hybrid, which runs it
var hy_t := 0.0
var mate: Controller                 # the signal next door that runs in step with others, if a hybrid beacon has one
var hy_n := 0                        # and how many it has begun


static func blank() -> Dictionary:
	var p := {"name": "", "plan": 1, "start_flash": 8.0, "start_red": 6.0, "fya": [0, 0, 0, 0, 0, 0, 0, 0, 0], "coordinated": [2, 6], "mode": "TOD", "manual_pattern": 0,
		"patterns": [], "day_plan": [], "flash_color": [0, 1, 2, 1, 1, 1, 2, 1, 1], "pin": "", "crossing_ft": [0, 0, 0, 0, 0, 0, 0, 0, 0], "speed": [0, 0, 0, 0, 0, 0, 0, 0, 0], "width_ft": [0, 0, 0, 0, 0, 0, 0, 0, 0], "program_flash": false, "hybrid": {}, "rail_phase": 0, "rail_green": 0.0, "rail_need": 0.0, "rail_omit": [], "bike_ch": 0, "bike": [], "bike_need": [0, 0, 0, 0, 0, 0, 0, 0, 0]}
	for k: String in PHASE_KEYS:
		var a := []
		a.resize(9)
		a.fill(PHASE_KEYS[k])
		p[k] = a
	for k: String in FLAG_KEYS:
		var a := []
		a.resize(9)
		a.fill(false)
		p[k] = a
	p.simult_gap = [false, true, true, true, true, true, true, true, true]
	for q in [2, 4, 6, 8]:
		p.dual_entry[q] = true
	return p


## Whether it holds a program made for a signal. A unit off the shelf does not.
func loaded() -> bool:
	return str(prog.name) != ""


func _init() -> void:
	prog = blank()
	out.resize(17)
	for a: PackedByteArray in [ped_button, call, ped_call, extending]:
		a.resize(9)
	ped_button.resize(9)
	bike_call.resize(9)
	call.resize(9)
	ped_call.resize(9)
	extending.resize(9)
	ped.resize(9)
	ped_t.resize(9)
	arrivals.resize(9)
	fo.resize(9)


# ---------------------------------------------------------------- power

func power_up() -> void:
	ped_button.fill(0)               # nobody remembers what was pressed without power
	state = BOOT
	state_t = 0.0
	cvm = false
	_note("POWER UP")


func power_down() -> void:
	state = BOOT
	state_t = 0.0
	cvm = false
	out.fill(0)


## Straight into normal running, as a signal the player has just come near would be.
func warm_start(at: float) -> void:
	clock = at
	state = RUN
	cvm = true
	_begin()
	_choose_pattern()
	if pattern > 0:
		lc = fposmod(_master() - offset, cycle)
	for i in 1200:
		tick()


## From flash to normal: steady yellow for whoever had a flashing yellow, then all red.
func leave_flash() -> void:
	state = START_RED
	state_t = 0.0
	start_yellow = 0.0
	if prog.hybrid.is_empty():
		hy = 0
	else:
		Hybrid.rest(self)
	for p in range(1, 9) if prog.hybrid.is_empty() else []:
		if prog.in_use[p] and int(prog.flash_color[p]) == 2:
			start_yellow = maxf(start_yellow, float(prog.yellow[p]))
	# The outputs change with the state, or greens timed out of sight would show for a moment.
	_start_out()


## All red, but out of yellow-red flash the main street clears through a steady yellow first.
func _start_out() -> void:
	if not prog.hybrid.is_empty():
		Hybrid.output(self)              # out of a flash it goes dark
		return
	_all_red()
	if state_t < start_yellow:
		for p in range(1, 9):
			if prog.in_use[p] and int(prog.flash_color[p]) == 2:
				out[p] = Y


func _begin() -> void:
	if not prog.hybrid.is_empty():
		Hybrid.rest(self)
		return
	group = 0
	pending = -1
	# A train or an engine that is there already is dealt with from the beginning.
	rail_st = NO_TRAIN
	pre = 0
	_pre_was = 0
	for r in 2:
		iv[r] = IDLE
		phase[r] = 0
		next[r] = 0
		prev[r] = 0
		lead_t[r] = 0.0
		at_barrier[r] = false
	ped.fill(DONT_WALK)
	bike_show = R
	bike_t = 99.0
	for p in range(1, 9):
		if prog.in_use[p]:
			call[p] = 1
			if prog.ped_use[p]:
				ped_call[p] = 1
	for p: int in [2, 6]:
		if prog.in_use[p]:
			_start(RING[p], p)


# ---------------------------------------------------------------- the clock

func now() -> float:
	return fposmod(clock + clock_error, 86400.0)


func _master() -> float:
	return fposmod(now(), maxf(cycle, 1.0))


func tick() -> void:
	beat += 1
	clock = fposmod(clock + TICK, 86400.0)
	state_t += TICK
	_flash_t = fposmod(_flash_t + TICK, 1.0)
	match state:
		BOOT:
			out.fill(0)
			cvm = false
			if state_t >= 2.0:
				state = START_FLASH
				state_t = 0.0
			return
		START_FLASH:
			out.fill(0)
			if state_t >= float(prog.start_flash):
				state = START_RED
				state_t = 0.0
				cvm = true
			return
		START_RED:
			_start_out()
			if stop_time:
				state_t -= TICK
			elif state_t >= float(prog.start_red) + start_yellow:
				state = RUN
				state_t = 0.0
				start_yellow = 0.0
				_note("START UP DONE")
				_begin()
			return
		FLASHING:
			_flash_out()
			if not _wants_flash():
				leave_flash()
			return
	_detect()
	if beat % 10 == 0:
		_choose_pattern()
	if stop_time:
		if prog.hybrid.is_empty():
			_output()
		else:
			Hybrid.output(self)
		return
	if not prog.hybrid.is_empty():
		Hybrid.step(self)
		Hybrid.output(self)
		if _wants_flash() and hy == Hybrid.DARK:
			state = FLASHING
			_note("PROGRAM FLASH")
		return
	_bikes()
	_preempt()
	_coordinate()
	_priority()
	for r in 2:
		_time(r)
	_resolve()
	advance_press = false
	_output()
	if _wants_flash() and iv[0] != GREEN and iv[0] != YELLOW and iv[1] != GREEN and iv[1] != YELLOW:
		state = FLASHING
		_note("PROGRAM FLASH")


func _wants_flash() -> bool:
	return flash_input or pattern == 255


# ---------------------------------------------------------------- calls

func _detect() -> void:
	extending.fill(0)
	for d in detectors:
		var p: int = d.phase
		var failed: bool = d.get("failed", false)
		var raw: bool = d.on and not failed
		var t_on := float(d.t_on) + TICK if raw else 0.0
		d.t_on = t_on
		d.t_off = 0.0 if raw else float(d.t_off) + TICK
		var delay: float = d.delay
		var mode: String = d.mode
		var green := _is_green(p)
		if green:
			# Its extension carries a car on from the detector to the stop line.
			var off: float = d.t_off
			var extend: float = d.extend
			if raw or extend > 0.0 and off <= extend and not failed:
				extending[p] = 1
		elif raw and t_on >= delay:
			if not call[p] or mode == "pulse":
				if t_on < delay + TICK * 1.5:
					arrivals[p] += 1
			call[p] = 1
			d.holding = true
		if d.get("holding", false) and not raw:
			# A call that is not locked goes when the car does.
			d.holding = false
			if not green and not bool(prog.lock[p]) and mode != "pulse" and not _held(p, d):
				call[p] = 0
	var in_use: Array = prog.in_use
	var recall: Array = prog.recall
	var max_recall: Array = prog.max_recall
	var ped_recall: Array = prog.ped_recall
	for p in range(1, 9):
		var used: bool = in_use[p]
		if not used:
			call[p] = 0
			ped_call[p] = 0
			continue
		if ped_button[p] and prog.ped_use[p]:
			if ped[p] != WALK:
				ped_call[p] = 1
			ped_button[p] = 0
		if not _is_green(p):
			if recall[p] or max_recall[p]:
				call[p] = 1
		if ped_recall[p] and prog.ped_use[p] and ped[p] == DONT_WALK and not _is_green(p):
			ped_call[p] = 1
	var soft_recall: Array = prog.soft_recall
	for p in range(1, 9):
		if soft_recall[p] and not _is_green(p) and in_use[p]:
			var other := false
			for q in range(1, 9):
				other = other or (q != p and (call[q] or ped_call[q]) and not _is_green(q))
			if not other:
				call[p] = 1


func _held(p: int, but: Dictionary) -> bool:
	for d in detectors:
		if int(d.phase) == p and d != but and d.on and float(d.t_on) >= float(d.delay):
			return true
	return false


func place_call(p: int, walk := false) -> void:
	if walk:
		ped_call[p] = 1
	else:
		call[p] = 1


# ---------------------------------------------------------------- small questions

func _is_green(p: int) -> bool:
	var r: int = RING[p]
	return phase[r] == p and iv[r] == GREEN


func compatible(p: int, q: int) -> bool:
	return p == q or (RING[p] != RING[q] and GROUP[p] == GROUP[q])


func _serviceable(p: int) -> bool:
	# The calls first: mostly there is none, and they are the quickest to ask.
	if not (call[p] or ped_call[p]) or prog.omit[p]:
		return false
	var used: bool = prog.in_use[p]
	if not used:
		return false
	if pre > 0:
		return p == pre or p == _left_beside(pre)
	if rail_st == TRAIN_DWELL:
		# Only what does not cross the track.
		return _serviceable_side(p)
	return _free() or _permitted(p)


## Not running a pattern: every phase in its own time.
func _free() -> bool:
	return pattern == 0 or not _coord_ok or rail_st != NO_TRAIN


## The left turn that runs from the same approach as a through phase.
static func _left_beside(p: int) -> int:
	return [0, 0, 5, 0, 7, 0, 1, 0, 3][p]


func _conflicting_call(p: int) -> bool:
	for q in range(1, 9):
		if (call[q] or ped_call[q]) and q != p and not compatible(p, q) and _serviceable(q):
			return true
	return false


func _left_waits(p: int) -> bool:
	# A call in the same group that runs with neither ring's present phase needs p to end.
	return _conflicting_call(p)


func _initial(p: int) -> float:
	var g: float = prog.min_green[p]
	if float(prog.added_init[p]) > 0.0:
		g = maxf(g, minf(maxf(float(prog.max_init[p]), g), arrivals[p] * float(prog.added_init[p])))
	# A rider needs longer to get going and across than a car does.
	if bike_call[p] or p in (prog.bike as Array):
		g = maxf(g, float(prog.bike_min[p]))
	return maxf(g, 2.0)


## The least green a plan has to leave room for.
func _least(p: int) -> float:
	return maxf(_initial(p), float(prog.bike_min[p])) + maxf(_head_start(p), _head_start(across(p)) if _paired(p) else 0.0)


## The bicycle overlap: green with any of its phases, and once it starts to clear it clears all the way.
func _bikes() -> void:
	for p in range(1, 9):
		if bike_call[p] and _is_yellow(p):
			bike_call[p] = 0
	if int(prog.bike_ch) == 0:
		return
	bike_t += TICK
	match bike_show:
		Y:
			if bike_t >= _of_bike("yellow"):
				bike_show = R
				bike_t = 0.0
		R:
			if bike_t >= _of_bike("red") and _bike_goes():
				bike_show = G
				bike_t = 0.0


func _of_bike(key: String) -> float:
	return prog.bike.reduce(func(v: float, p: int) -> float: return maxf(v, prog[key][p]), 3.0 if key == "yellow" else 0.0)


func _bike_goes() -> bool:
	return prog.bike.any(func(p: int) -> bool: return _is_green(p) and lead_t[RING[p]] <= 0.0)


func _is_yellow(p: int) -> bool:
	var r: int = RING[p]
	return phase[r] == p and iv[r] == YELLOW


func _max(p: int) -> float:
	return maxf(float(prog.max2[p]) if int(prog.plan) == 2 else float(prog.max1[p]), float(prog.min_green[p]))


func _clear_time(p: int) -> float:
	return float(prog.yellow[p]) + float(prog.red[p])


# ---------------------------------------------------------------- coordination

## The pattern the day plan asks for now.
func _choose_pattern() -> void:
	var want := 0
	if str(prog.mode) == "MANUAL":
		want = prog.manual_pattern
	elif str(prog.mode) == "TOD":
		var m := now() / 60.0
		var plan: Array = prog.day_plan
		if not plan.is_empty():
			want = plan[-1][1]
			for e: Array in plan:
				if m >= float(e[0]):
					want = e[1]
	if manual:
		want = 0
	if want != pattern:
		pattern = want
		_note("PATTERN %s" % ("FREE" if want == 0 else ("FLASH" if want == 255 else str(want))))
	var key := hash([pattern, prog.patterns])
	if beat % 50 == 0 or key != _plan_key:
		_plan_key = key
		_lay_out()


func plan_of(n: int) -> Dictionary:
	var list: Array = prog.patterns
	return list[n - 1] if n > 0 and n <= list.size() else {}


## Why a pattern cannot run, or nothing if it can.
func check_plan(n: int) -> String:
	var pl := plan_of(n)
	if pl.is_empty():
		return "NOT PROGRAMMED"
	var c: float = pl.cycle
	if c < 30.0 or c > 255.0:
		return "CYCLE 30-255"
	var total := 0.0
	for g in 2:
		var sums := _group_sums(pl, g)
		if sums[0] > 0.0 and sums[1] > 0.0 and absf(sums[0] - sums[1]) > 0.5:
			return "BARRIER %d UNEVEN" % (g + 1)
		total += maxf(sums[0], sums[1])
	for p in range(1, 9):
		if prog.in_use[p] and float(pl.splits[p]) < _least(p) + _clear_time(p):
			return "SPLIT %d UNDER MINIMUM" % p
	if absf(total - c) > 0.5:
		return "SPLITS ADD TO %d" % roundi(total)
	return ""


## What a plan's splits come to on one side of the barrier, by ring.
func _group_sums(pl: Dictionary, g: int) -> Array[float]:
	var sums: Array[float] = [0.0, 0.0]
	for p in range(1, 9):
		if prog.in_use[p] and GROUP[p] == g:
			sums[RING[p]] += float(pl.splits[p])
	return sums


func _lay_out() -> void:
	if not prog.hybrid.is_empty():
		Hybrid.lay_out(self)
		return
	_coord_ok = false
	if pattern == 0 or pattern == 255:
		coord = 0
		return
	var why := check_plan(pattern)
	if why != "":
		coord = 0
		_alarm("PATTERN %d FAILED: %s" % [pattern, why])
		return
	var pl := plan_of(pattern)
	cycle = pl.cycle
	offset = pl.offset
	var end := PackedFloat32Array()
	end.resize(9)
	var ref := 1.0e9
	for r in 2:
		var x := 0.0
		for p: int in SEQ[r]:
			if GROUP[p] == 1:
				x = maxf(x, _group_sums(pl, 0).max())
			if prog.in_use[p]:
				end[p] = x + float(pl.splits[p]) - _clear_time(p)
				x += float(pl.splits[p])
				if p in (prog.coordinated as Array):
					ref = minf(ref, end[p])
	for p in range(1, 9):
		fo[p] = fposmod(end[p] - ref, cycle)
	_roomy = true
	for p in range(1, 9):
		if prog.in_use[p]:
			var ped_: float = prog.walk[p] + prog.ped_clear[p] if prog.ped_use[p] else 0.0
			_roomy = _roomy and pl.splits[p] / 1.17 >= maxf(_least(p), ped_) + _clear_time(p) + 0.2
	_coord_ok = true


func _permitted(p: int) -> bool:
	if p in (prog.coordinated as Array):
		return true
	var need := _needs(p)
	var lead := 0.0
	for r in 2:
		if phase[r] > 0 and iv[r] == GREEN and not compatible(phase[r], p):
			lead = maxf(lead, _clear_time(phase[r]))
	return lc <= fo[p] - need - lead


func _coordinate() -> void:
	if _free() or manual or pre > 0:
		coord = 0
		return
	var err := fposmod(_master() - offset - lc + cycle * 0.5, cycle) - cycle * 0.5
	# Out of step: run cycles up to a sixth shorter or longer until it is right again. Shorter only where every phase
	# still has time for what it must have, or a left turn planned for its least would lose its turn each cycle.
	if err > 1.0 and not _roomy:
		err -= cycle
	var rate := 1.0
	coord = 1
	if absf(err) > 0.25:
		rate += clampf(err / TICK, -0.17, 0.17)
		coord = 3 if err > 0.0 else 2
	lc = fposmod(lc + TICK * rate, cycle)


func _forced(p: int) -> bool:
	if p in (prog.coordinated as Array):
		return true     # it yields as soon as a permitted call wants it to
	return fposmod(lc - fo[p], cycle) < cycle * 0.4


# ---------------------------------------------------------------- timing a ring

func _time(r: int) -> void:
	var p := phase[r]
	if lead_t[r] > 0.0:
		if pre == 0 and rail_st == NO_TRAIN:
			# The walk is on and the cars wait: none of their green has been used yet.
			_time_ped(r, p)
			lead_t[r] = maxf(0.0, lead_t[r] - TICK)
			return
		lead_t[r] = 0.0          # an engine or a train does not wait for it
	t[r] += TICK
	match iv[r]:
		GREEN:
			green_t[r] += TICK
			_time_ped(r, p)
			if extending[p]:
				gap_t[r] = 0.0
			else:
				gap_t[r] += TICK
			if _conflicting_call(p) or prog.max_recall[p]:
				max_t[r] += TICK
				if max_t[r] >= float(prog.tbr[p]) and float(prog.tbr[p]) > 0.0:
					red_t[r] += TICK
			var limit: float = prog.passage[p]
			if float(prog.ttr[p]) > 0.0 and float(prog.tbr[p]) > 0.0:
				limit = lerpf(limit, minf(float(prog.min_gap[p]), limit), clampf(red_t[r] / float(prog.ttr[p]), 0.0, 1.0))
			if gap_t[r] >= limit - 0.01 and not bool(prog.max_recall[p]):
				gapped[r] = true
			elif prog.simult_gap[p]:
				gapped[r] = false
		YELLOW:
			if t[r] >= float(prog.yellow[p]) - 0.01:
				iv[r] = RED_CLR
				t[r] = 0.0
		RED_CLR:
			# The same side again, for a left turn or an engine: its red has to be long enough to be seen.
			var again: bool = next[r] == 0 and (pending == group or pre > 0 and GROUP[pre] == group)
			if t[r] >= maxf(float(prog.red[p]), float(prog.red_revert[p]) if again else 0.0) - 0.01:
				if next[r] > 0:
					_start(r, next[r])
				elif not at_barrier[r]:
					at_barrier[r] = true


func _time_ped(r: int, p: int) -> void:
	if ped[p] == DONT_WALK:
		# Someone pressed the button while this green was already on.
		if ped_call[p] and prog.ped_use[p] and pre == 0:
			var need: float = float(prog.walk[p]) + float(prog.ped_clear[p])
			var free_ok := _free() and not _conflicting_call(p)
			var coord_ok: bool = not _free() and p in (prog.coordinated as Array) and cycle - lc > need + 1.0 and not _conflicting_call(p)
			if free_ok or coord_ok:
				_walk(p)
		return
	ped_t[p] += TICK
	if ped[p] == WALK and ped_t[p] >= float(prog.walk[p]) - 0.01:
		var rest: bool = prog.rest_walk[p] and not _conflicting_call(p) and not manual and not _left_owed()
		# In step with its neighbours, the walk has to be over and cleared by the time the side street may go.
		if not _free() and p in (prog.coordinated as Array) and cycle - lc <= float(prog.ped_clear[p]) + 0.5:
			rest = false
		if not rest and not (manual and not advance_press):
			ped[p] = CLEAR
			ped_t[p] = 0.0
	elif ped[p] == CLEAR and ped_t[p] >= float(prog.ped_clear[p]) - 0.01:
		ped[p] = DONT_WALK


func _walk(p: int) -> void:
	ped[p] = WALK
	ped_t[p] = 0.0
	ped_call[p] = 0


## How long the walk comes on ahead of the green beside it: never longer than the walk itself.
func _head_start(p: int) -> float:
	if not bool(prog.ped_use[p]):
		return 0.0
	var ahead: float = prog.adv_walk[p]
	var walk: float = prog.walk[p]
	return clampf(ahead, 0.0, walk)


## The phase that comes the other way on the same street. Its left turns go over the crosswalk beside this one.
static func across(p: int) -> int:
	return {2: 6, 6: 2, 4: 8, 8: 4}.get(p, 0)


## Whether the head start of either holds the other as well: where both have one, they wait together.
func _paired(p: int) -> bool:
	var o := across(p)
	return o > 0 and prog.in_use[o] and float(prog.adv_walk[p]) > 0.0 and float(prog.adv_walk[o]) > 0.0


## The least a phase takes before its yellow, with somebody waiting to cross or without.
func _needs(p: int) -> float:
	if not ped_call[p]:
		return _initial(p) + (_head_start(across(p)) if _paired(p) and ped_call[across(p)] else 0.0)
	var walk: float = prog.walk[p]
	var clear: float = prog.ped_clear[p]
	return maxf(_initial(p) + maxf(_head_start(p), _head_start(across(p)) if _paired(p) and ped_call[across(p)] else 0.0), walk + clear)


## Why the phase in a ring may end now, or 0 if it may not.
func _ready(r: int) -> int:
	if iv[r] == IDLE:
		return 6
	var p := phase[r]
	if iv[r] != GREEN:
		return 0
	if pre > 0:
		if p == pre and _left_missed():
			return 4
		if p == pre or p == _left_beside(pre):
			return 0
		return 4 if green_t[r] >= 2.0 and ped[p] != CLEAR else 0
	if rail_st == TRAIN_DWELL and not _serviceable_side(p):
		return 4
	if green_t[r] < _initial(p) - 0.01 or ped[p] != DONT_WALK:
		return 0
	if manual:
		return 5 if advance_press else 0
	if not _conflicting_call(p):
		return 0
	var why := _due(r, p)
	if tsp > 0:
		if p == tsp and why > 0 and tsp_held < TSP_HOLD and not _lapses(p):
			return 0
		# What stands in its way ends as soon as it has had its least green, with nobody left in the road.
		if why == 0 and not compatible(p, tsp) and _serviceable(tsp) and not _is_green(tsp) and not bool(prog.max_recall[p]):
			return 7
	return why


## Why a green that others wait for is over by its own timing, or 0.
func _due(r: int, p: int) -> int:
	if not _free():
		if _forced(p):
			return 3
		return 1 if gapped[r] else 0
	if max_t[r] >= _max(p) - 0.01:
		return 2
	return 1 if gapped[r] else 0


## Whether a phase that waits for `p` to end would lose its turn this cycle if it had to wait any longer.
func _lapses(p: int) -> bool:
	if _free():
		return false
	for q in range(1, 9):
		if q != p and not compatible(p, q) and q not in (prog.coordinated as Array) and _serviceable(q):
			var need := _needs(q)
			if lc + 0.5 > fo[q] - need - _clear_time(p):
				return true
	return false


## Whether the left turn off the track has been passed by, with the other direction gone first. It cannot be
## gone back to safely while this green lasts, so everything is cleared and both start again together.
func _left_missed() -> bool:
	if rail_st != CLEAR_TRACK:
		return false
	var q := _left_beside(pre)
	return prog.in_use[q] and prog.no_backup[q] and phase[RING[q]] != q and iv[RING[q]] in [GREEN, IDLE]


# ---------------------------------------------------------------- choosing what follows

func _later(r: int) -> int:
	var seq: Array = SEQ[r]
	for i in range(seq.find(phase[r]) + 1, seq.size()):
		if GROUP[seq[i]] == group and _serviceable(seq[i]):
			return seq[i]
	return 0


func _earlier(r: int) -> int:
	var seq: Array = SEQ[r]
	for i in range(0, seq.find(phase[r])):
		if GROUP[seq[i]] == group and _serviceable(seq[i]):
			return seq[i]
	return 0


func _other_group() -> int:
	var g := 1 - group
	for p in range(1, 9):
		if GROUP[p] == g and _serviceable(p):
			return g
	return -1


## Why a ring may be cleared together with the other one, for a left turn that is not gone back to by itself, or 0. The green
## that could go on beside that turn has nobody waiting against it, and still has to end, or the turn would wait for ever.
func _may_clear(r: int) -> int:
	var why := _ready(r)
	if why > 0 or iv[r] != GREEN or manual or pre > 0 or rail_st != NO_TRAIN:
		return why
	var p := phase[r]
	if green_t[r] < _initial(p) - 0.01 or ped[p] != DONT_WALK or _conflicting_call(p):
		return 0
	why = _due(r, p)
	return why if why > 0 else (2 if green_t[r] >= _max(p) - 0.01 else 0)


## Whether a left turn waits on this side that both directions have to be cleared for.
func _left_owed() -> bool:
	for r in 2:
		if iv[r] == GREEN:
			var b := _earlier(r)
			if b > 0 and prog.no_backup[b]:
				return true
	return false


func _resolve() -> void:
	var cross := _other_group()
	# The officer's button steps through the streets, but never to the one a train has closed.
	if manual and advance_press and cross < 0 and pre == 0 and rail_st == NO_TRAIN:
		cross = 1 - group
	var moving := false
	for r in 2:
		if iv[r] == GREEN:
			var q := _later(r)
			var why := _ready(r)
			if q > 0:
				moving = true
				if why > 0:
					_end(r, q, why)
			elif cross < 0 and why > 0:
				var b := _earlier(r)
				if b > 0 and prog.no_backup[b]:
					# Going back to a left turn while the other direction keeps its green would trap a driver
					# turning on yellow: clear everything, then start this side of the barrier again.
					var all_ready := true
					for x in 2:
						all_ready = all_ready and _may_clear(x) > 0
					if all_ready:
						pending = group
						for x in 2:
							if iv[x] == GREEN:
								_end(x, 0, _may_clear(x))
							elif iv[x] == IDLE:
								at_barrier[x] = true
				elif b > 0:
					_end(r, b, why)
		elif iv[r] == IDLE and pending < 0:
			var q := _later(r) if phase[r] > 0 else _first(r, group)
			if q == 0:
				q = _earlier(r)
				if q > 0 and prog.no_backup[q]:
					q = 0
					if pre > 0 and _left_missed() and _ready(1 - r) > 0 and iv[1 - r] == GREEN:
						pending = group
						at_barrier[r] = true
						_end(1 - r, 0, 4)
						return
			if q > 0:
				_start(r, q)
				moving = true
		elif iv[r] != IDLE and not at_barrier[r] and pending < 0:
			moving = true
	# Both rings cross the barrier together.
	if cross >= 0 and not moving and pending < 0:
		var ok := true
		for r in 2:
			ok = ok and (_ready(r) > 0 or at_barrier[r])
		if ok:
			pending = cross
			for r in 2:
				if iv[r] == GREEN:
					_end(r, 0, _ready(r))
				elif iv[r] == IDLE:
					at_barrier[r] = true
	if pending >= 0 and at_barrier[0] and at_barrier[1]:
		# Everything is red. An engine or a train that came meanwhile has its side next, not after a green for the other.
		group = GROUP[pre] if pre > 0 else pending
		pending = -1
		for r in 2:
			at_barrier[r] = false
			var q := _first(r, group)
			if q == 0:
				for p: int in SEQ[r]:
					if GROUP[p] == group and prog.dual_entry[p] and prog.in_use[p] and not bool(prog.omit[p]) and _open(p):
						q = p
			if q == 0 and manual:
				for p: int in SEQ[r]:
					if GROUP[p] == group and prog.in_use[p] and _open(p):
						q = p
			if q > 0:
				_start(r, q)
			else:
				iv[r] = IDLE
				phase[r] = 0


func _first(r: int, g: int) -> int:
	for p: int in SEQ[r]:
		if GROUP[p] == g and _serviceable(p):
			return p
	return 0


func _end(r: int, following: int, why: int) -> void:
	var p := phase[r]
	next[r] = following
	prev[r] = p
	ended[r] = why
	at_barrier[r] = false
	if why in [2, 3] and extending[p]:
		call[p] = 1    # someone was still coming
	# A train may cut the crossing time short: then the hand stops flashing too, and the count goes.
	ped[p] = DONT_WALK
	arrivals[p] = 0
	iv[r] = YELLOW
	t[r] = 0.0
	_note("PH %d %s" % [p, WHY[why]])


func _start(r: int, p: int) -> void:
	phase[r] = p
	iv[r] = GREEN
	t[r] = 0.0
	green_t[r] = 0.0
	gap_t[r] = 0.0
	max_t[r] = 0.0
	red_t[r] = 0.0
	gapped[r] = false
	at_barrier[r] = false
	next[r] = 0
	lead_t[r] = 0.0
	call[p] = 0
	ped[p] = DONT_WALK
	if prog.ped_use[p] and (ped_call[p] or prog.ped_recall[p]) and pre == 0:
		_walk(p)
		lead_t[r] = _head_start(p)
	# The other direction starts at the same moment, and turns left over this crosswalk.
	var o := 1 - r
	if pre == 0 and _paired(p) and phase[o] == across(p) and iv[o] == GREEN and green_t[o] == 0.0 and (ped[phase[o]] != WALK or ped_t[phase[o]] <= TICK):
		lead_t[r] = maxf(lead_t[r], lead_t[o])
		lead_t[o] = lead_t[r]


# ---------------------------------------------------------------- priority

## Priority for a late bus: a green that is on may stay a few seconds more, and one that is not may come once the
## others have had their least. It is not preemption. It leaves out no phase, touches no walk, yellow or red, stops
## for a fire engine or a train, and is given once and then not again for a while.
func _priority() -> void:
	_tsp_rest = maxf(0.0, _tsp_rest - TICK)
	var want := tsp_in if pre == 0 and rail_st == NO_TRAIN and not manual and tsp_in > 0 and prog.in_use[tsp_in] and not bool(prog.omit[tsp_in]) else 0
	if tsp > 0 and (want != tsp or tsp_held >= TSP_HOLD):
		_note("PRIORITY %d OFF" % tsp)
		tsp = 0
		_tsp_rest = TSP_REST
	if tsp == 0:
		if want == 0 or _tsp_rest > 0.0:
			return
		tsp = want
		tsp_held = 0.0
		_note("PRIORITY %d ON" % tsp)
	if not _is_green(tsp):
		call[tsp] = 1
	elif green_t[RING[tsp]] >= _initial(tsp) and _conflicting_call(tsp) and _due(RING[tsp], tsp) > 0:
		tsp_held += TICK


# ---------------------------------------------------------------- preemption

func _preempt() -> void:
	_rail()
	# A test call from the front panel that nobody ended: the technician has driven off.
	if preempt > 0 and pre == preempt and _pre_t > EVP_MAX:
		_note("PREEMPT %d TEST ENDED" % preempt)
		preempt = 0
	var want := preempt if preempt > 0 else evp_in
	if want > 0 and not bool(prog.in_use[want]):
		want = 0
	if want == 0:
		_pre_late = false
	elif _pre_t > EVP_MAX and pre == want and preempt == 0 and not _pre_late:
		_pre_late = true
		_note("PREEMPT %d MAX PRESENCE" % want)
	if _pre_late:
		want = 0
	# A train comes before everybody.
	if rail_st != NO_TRAIN:
		want = int(prog.rail_phase) if rail_st == CLEAR_TRACK else 0
	pre = want
	if pre != _pre_was:
		if rail_st == NO_TRAIN:
			_note("PREEMPT %d ON" % pre if pre > 0 else "PREEMPT OFF")
		if pre == 0 and rail_st == NO_TRAIN:
			_all_call()
		_pre_was = pre
		_pre_t = 0.0
	_pre_t += TICK
	if pre == 0:
		return
	for p: int in [pre, _left_beside(pre)]:
		if prog.in_use[p] and not _is_green(p):
			call[p] = 1
	for r in 2:
		var p := phase[r]
		if p == 0 or p in [pre, _left_beside(pre)] or iv[r] != GREEN:
			continue
		if rail_st == CLEAR_TRACK:
			# For a train, and for nothing else, the crossing time may be cut short.
			ped[p] = DONT_WALK
		elif ped[p] == WALK:
			# The walk may be cut for a fire engine. The time to finish crossing may not.
			ped[p] = CLEAR
			ped_t[p] = 0.0


func _all_call() -> void:
	for p in range(1, 9):
		if prog.in_use[p]:
			call[p] = 1


## A train is coming: first a green to get the queue off the track, then only what does not cross it,
## and when it has gone, the street that waited.
func _rail() -> void:
	rail_test = maxf(0.0, rail_test - TICK)
	var on: bool = (rail_in or rail_test > 0.0) and int(prog.rail_phase) > 0
	if not on:
		if rail_st != NO_TRAIN:
			rail_st = NO_TRAIN
			_note("RAIL PREEMPT OFF")
			_all_call()
		return
	match rail_st:
		NO_TRAIN:
			rail_st = CLEAR_TRACK
			rail_t = 0.0
			_note("RAIL PREEMPT ON")
		CLEAR_TRACK:
			if _is_green(int(prog.rail_phase)):
				rail_t += TICK
				if rail_t >= float(prog.rail_green):
					rail_st = TRAIN_DWELL
					_note("TRACK CLEAR %d S" % roundi(rail_t))
					for p in range(1, 9):
						if prog.in_use[p] and _serviceable_side(p):
							call[p] = 1
			else:
				rail_t = 0.0


## Whether a train leaves this phase its green.
func _open(p: int) -> bool:
	return rail_st != TRAIN_DWELL or _serviceable_side(p)


func _serviceable_side(p: int) -> bool:
	return GROUP[p] != GROUP[int(prog.rail_phase)] and p not in (prog.rail_omit as Array)


# ---------------------------------------------------------------- what goes to the load switches

func _all_red() -> void:
	for p in range(1, 9):
		out[p] = R if prog.in_use[p] else 0
	for i in 4:
		out[9 + i] = R if prog.ped_use[PEDS[i]] else 0
	for i in range(13, 17):
		out[i] = R if prog.fya[(i - 13) * 2 + 1] or i == int(prog.bike_ch) else 0


func _output() -> void:
	_all_red()
	for r in 2:
		var p := phase[r]
		if p == 0:
			continue
		if iv[r] == GREEN:
			out[p] = G if lead_t[r] <= 0.0 else R
		elif iv[r] == YELLOW:
			out[p] = Y
	for i in 4:
		var p: int = PEDS[i]
		if prog.ped_use[p]:
			if ped[p] == WALK:
				out[9 + i] = G
			elif ped[p] == CLEAR:
				out[9 + i] = R if _flash_t < 0.5 else 0
	# A flashing-arrow head hangs on the overlap channel: its red and yellow arrows, and the flashing
	# arrow on the green output. It flashes with the green that opposes the left turn, and clears with
	# that green's yellow or with the left's own. The green arrow is the left phase's own output.
	var slot := 13
	for l: int in [1, 3, 5, 7]:
		if prog.fya[l]:
			var opp: int = l + 1
			var r: int = RING[opp]
			out[slot] = R
			if out[l] == G:
				out[slot] = 0 if phase[r] != opp else R
			elif out[l] == Y:
				out[slot] = Y
			elif phase[r] == opp and green_t[r] > 1.5:
				if iv[r] == GREEN:
					out[slot] = G if _flash_t < 0.5 else 0
				elif iv[r] == YELLOW:
					out[slot] = Y
		slot += 1
	if int(prog.bike_ch) > 0:
		if bike_show == G and not _bike_goes():
			bike_show = Y
			bike_t = 0.0
		out[int(prog.bike_ch)] = bike_show


func _flash_out() -> void:
	if not prog.hybrid.is_empty():
		out.fill(0)
		out[Hybrid.LEFT] = Y if _flash_t < 0.5 else 0
		return
	for p in range(1, 9):
		out[p] = 0
		if prog.in_use[p] and _flash_t < 0.5:
			out[p] = int(prog.flash_color[p])
	for i in range(9, 17):
		out[i] = 0
	for l: int in [1, 3, 5, 7]:
		if prog.fya[l] and _flash_t < 0.5:
			out[13 + l / 2] = R
	if int(prog.bike_ch) > 0 and _flash_t < 0.5:
		out[int(prog.bike_ch)] = int(prog.flash_color[2])


# ---------------------------------------------------------------- for the front panel

## Seconds until a ring's present interval ends as things stand, for the display.
func left_of(r: int) -> float:
	if not prog.hybrid.is_empty():
		return Hybrid.left(self) if r == 0 else 0.0
	var p := phase[r]
	if p == 0:
		return 0.0
	match iv[r]:
		YELLOW: return maxf(0.0, float(prog.yellow[p]) - t[r])
		RED_CLR: return maxf(0.0, float(prog.red[p]) - t[r])
		GREEN:
			if lead_t[r] > 0.0: return lead_t[r]
			if ped[p] == WALK: return maxf(0.0, float(prog.walk[p]) - ped_t[p])
			if ped[p] == CLEAR: return maxf(0.0, float(prog.ped_clear[p]) - ped_t[p])
			if green_t[r] < _initial(p): return _initial(p) - green_t[r]
			return maxf(0.0, float(prog.passage[p]) - gap_t[r])
	return 0.0


func interval_name(r: int) -> String:
	if not prog.hybrid.is_empty():
		return Hybrid.NAMES[hy] if r == 0 else ""
	var p := phase[r]
	if p == 0:
		return "RED RST"
	match iv[r]:
		YELLOW: return "YELLOW"
		RED_CLR: return "RED CLR"
		GREEN:
			if lead_t[r] > 0.0: return "ADV WLK"
			if ped[p] == WALK: return "WALK"
			if ped[p] == CLEAR: return "PED CLR"
			if green_t[r] < _initial(p): return "MIN GRN"
			if gap_t[r] < float(prog.passage[p]): return "PASSGE"
			return "REST" if not _conflicting_call(p) else "GREEN"
	return "RED RST"


## Seconds a countdown should show for a pedestrian phase, or -1. It gets to zero before the hand stops flashing.
func countdown(p: int) -> int:
	return maxi(0, roundi(float(prog.ped_clear[p]) - ped_t[p])) if ped[p] == CLEAR else -1


func coordinated() -> bool:
	return pattern > 0 and _coord_ok


func _note(text: String) -> void:
	log.append([now(), text])
	if log.size() > 240:
		log.remove_at(0)


func _alarm(text: String) -> void:
	for a: Array in alarms:
		var said: String = a[1]
		if said == text:
			return
	alarms.append([now(), text])
	_note(text)


# ---------------------------------------------------------------- what the timing should be

## Yellow from the 85th percentile approach speed: 1 s reaction, 10 ft/s2.
static func ite_yellow(mph: float) -> float:
	return clampf(ceilf((1.0 + 1.467 * mph / 20.0) * 10.0 - 0.001) / 10.0, 3.0, 6.0)


## Red from the width to cross, less the second a driver on the next street takes to start.
static func ite_red(mph: float, width_ft: float) -> float:
	return clampf(ceilf((width_ft + 20.0) / (1.467 * mph) * 10.0 - 10.0 - 0.001) / 10.0, 1.0, 6.0)


## Problems with the timing a careful engineer would not sign: [phase, what, value, needed].
func audit() -> Array:
	var bad := []
	for p in range(1, 9):
		if not prog.in_use[p]:
			continue
		var y := ite_yellow(prog.speed[p]) if prog.speed[p] > 0 else 3.0
		if prog.yellow[p] < y - 0.05:
			bad.append([p, "yellow", prog.yellow[p], y])
		if prog.width_ft[p] > 0 and prog.red[p] < ite_red(prog.speed[p], prog.width_ft[p]) - 0.05:
			bad.append([p, "red", prog.red[p], ite_red(prog.speed[p], prog.width_ft[p])])
		if prog.ped_use[p]:
			var need := ceilf(prog.crossing_ft[p] / 3.5)
			if prog.ped_clear[p] < need:
				bad.append([p, "ped_clear", prog.ped_clear[p], need])
			if prog.walk[p] < 7.0:
				bad.append([p, "walk", prog.walk[p], 7.0])
		if prog.bike_need[p] > 0.0 and maxf(prog.bike_min[p], prog.min_green[p]) < prog.bike_need[p] - 0.25:
			bad.append([p, "bike_min", prog.bike_min[p], prog.bike_need[p]])
	if prog.rail_phase > 0 and prog.rail_green < prog.rail_need - 0.5:
		bad.append([prog.rail_phase, "track_grn", prog.rail_green, prog.rail_need])
	return bad


## What preemption is doing, for the screen.
func preempt_name() -> String:
	if rail_st == CLEAR_TRACK:
		return "TRACK CLEAR"
	if rail_st == TRAIN_DWELL:
		return "TRAIN"
	return "PHASE %d" % pre if pre > 0 else "NONE"
