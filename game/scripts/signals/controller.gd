class_name Controller
extends RefCounted
## An actuated eight-phase, dual-ring controller, stepped ten times a second: detector calls,
## minimum, passage and maximum greens, gap reduction, pedestrian timing, coordination by time of
## day, preemption, manual control, start-up and flash. It knows nothing of the scene; what it wants
## lit goes out through `out`, and the cabinet decides what really happens.
##
## `prog` is the database a technician edits at the front panel. Behaviour follows
## docs/research/01-controller-and-timing.md.

const TICK := 0.1
const RING := [0, 0, 0, 0, 0, 1, 1, 1, 1]
const GROUP := [0, 0, 0, 1, 1, 0, 0, 1, 1]
const SEQ := [[1, 2, 3, 4], [5, 6, 7, 8]]
const PEDS := [2, 4, 6, 8]

enum { IDLE, GREEN, YELLOW, RED_CLR, REVERT }
enum { DONT_WALK, WALK, CLEAR }
enum { BOOT, START_FLASH, START_RED, RUN, FLASHING }
## Lamp bits of an output channel. A pedestrian channel uses R for the hand and G for the walk.
const R := 1
const Y := 2
const G := 4
const WHY := ["", "GAP", "MAX", "FORCE", "PREMPT", "MANUAL", "REST"]
const COORD := ["FREE", "IN STEP", "ADD", "SUBTRACT"]

## Programmed values by phase; index 0 is unused.
const PHASE_KEYS := {
	"min_green": 7.0, "bike_min": 0.0, "passage": 2.5, "max1": 30.0, "max2": 40.0, "yellow": 4.0, "red": 2.0, "red_revert": 2.0,
	"added_init": 0.0, "max_init": 0.0, "tbr": 0.0, "ttr": 0.0, "min_gap": 2.0, "walk": 0.0, "ped_clear": 0.0, "adv_walk": 0.0,
}
const FLAG_KEYS := ["in_use", "no_backup", "ped_use", "recall", "max_recall", "soft_recall", "ped_recall", "lock", "dual_entry", "simult_gap", "rest_walk", "omit"]

var prog := {}
## Output channels 1-16: 1-8 vehicle phases, 9-12 pedestrian 2 4 6 8, 13-16 flashing yellow arrows.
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
var preempt := 0                    # the through phase an emergency vehicle wants, or 0
var flash_input := false

# --- running state
var phase := PackedInt32Array([0, 0])
var iv := PackedInt32Array([IDLE, IDLE])
var t := PackedFloat32Array([0, 0])
var green_t := PackedFloat32Array([0, 0])
var gap_t := PackedFloat32Array([0, 0])
var max_t := PackedFloat32Array([0, 0])
var red_t := PackedFloat32Array([0, 0])
var next := PackedInt32Array([0, 0])
var ended := PackedInt32Array([0, 0])
var prev := PackedInt32Array([0, 0])
var at_barrier := [false, false]
var gapped := [false, false]
var ped := PackedInt32Array()
var ped_t := PackedFloat32Array()
var call := PackedByteArray()
var ped_call := PackedByteArray()
var extending := PackedByteArray()
var since_red := PackedFloat32Array()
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
var _plan_key := ""
var _flash_t := 0.0
var _pre_t := 0.0
var _pre_was := 0
var beat := 0


static func blank() -> Dictionary:
	var p := {"name": "", "plan": 1, "start_flash": 8.0, "start_red": 6.0, "fya": [0, 0, 0, 0, 0, 0, 0, 0, 0], "coordinated": [2, 6], "mode": "TOD", "manual_pattern": 0,
		"patterns": [], "day_plan": [], "flash_color": [0, 1, 2, 1, 1, 1, 2, 1, 1], "pin": "", "crossing_ft": [0, 0, 0, 0, 0, 0, 0, 0, 0], "speed": [0, 0, 0, 0, 0, 0, 0, 0, 0], "width_ft": [0, 0, 0, 0, 0, 0, 0, 0, 0], "program_flash": false}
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
	return prog.name != ""


func _init() -> void:
	prog = blank()
	out.resize(17)
	for a: PackedByteArray in [ped_button, call, ped_call, extending]:
		a.resize(9)
	ped_button.resize(9)
	call.resize(9)
	ped_call.resize(9)
	extending.resize(9)
	ped.resize(9)
	ped_t.resize(9)
	since_red.resize(9)
	since_red.fill(99.0)
	arrivals.resize(9)
	fo.resize(9)


# ---------------------------------------------------------------- power

func power_up() -> void:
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
	for p in range(1, 9):
		if prog.in_use[p] and prog.flash_color[p] == 2:
			start_yellow = maxf(start_yellow, prog.yellow[p])
	# The outputs change with the state, or greens timed out of sight would show for a moment.
	_start_out()


## All red, but out of yellow-red flash the main street clears through a steady yellow first.
func _start_out() -> void:
	_all_red()
	if state_t < start_yellow:
		for p in range(1, 9):
			if prog.in_use[p] and prog.flash_color[p] == 2:
				out[p] = Y


func _begin() -> void:
	group = 0
	pending = -1
	for r in 2:
		iv[r] = IDLE
		phase[r] = 0
		next[r] = 0
		prev[r] = 0
		at_barrier[r] = false
	ped.fill(DONT_WALK)
	since_red.fill(99.0)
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
			if state_t >= prog.start_flash:
				state = START_RED
				state_t = 0.0
				cvm = true
			return
		START_RED:
			_start_out()
			if stop_time:
				state_t -= TICK
			elif state_t >= prog.start_red + start_yellow:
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
		_output()
		return
	_preempt()
	_coordinate()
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
		var raw: bool = d.on and not d.get("failed", false)
		if raw:
			d.t_on += TICK
			d.t_off = 0.0
		else:
			d.t_off += TICK
			d.t_on = 0.0
		var green := _is_green(p)
		if green:
			if raw:
				extending[p] = 1
		elif raw and d.t_on >= d.delay:
			if not call[p] or d.mode == "pulse":
				if d.t_on < d.delay + TICK * 1.5:
					arrivals[p] += 1
			call[p] = 1
			d.holding = true
		if d.get("holding", false) and not raw:
			# A call that is not locked goes when the car does.
			d.holding = false
			if not green and not prog.lock[p] and d.mode != "pulse" and not _held(p, d):
				call[p] = 0
	for p in range(1, 9):
		if not prog.in_use[p]:
			call[p] = 0
			ped_call[p] = 0
			continue
		if ped_button[p] and prog.ped_use[p]:
			if ped[p] != WALK:
				ped_call[p] = 1
			ped_button[p] = 0
		if not _is_green(p):
			if prog.recall[p] or prog.max_recall[p]:
				call[p] = 1
			since_red[p] += TICK
		if prog.ped_recall[p] and prog.ped_use[p] and ped[p] == DONT_WALK and not _is_green(p):
			ped_call[p] = 1
	for p in range(1, 9):
		if prog.soft_recall[p] and not _is_green(p) and prog.in_use[p]:
			var other := false
			for q in range(1, 9):
				other = other or (q != p and (call[q] or ped_call[q]) and not _is_green(q))
			if not other:
				call[p] = 1


func _held(p: int, but: Dictionary) -> bool:
	for d in detectors:
		if d.phase == p and d != but and d.on and d.t_on >= d.delay:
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
	if not prog.in_use[p] or prog.omit[p] or not (call[p] or ped_call[p]):
		return false
	if preempt > 0:
		return p == preempt or p == _left_beside(preempt)
	return pattern == 0 or not _coord_ok or _permitted(p)


## The left turn that runs from the same approach as a through phase.
static func _left_beside(p: int) -> int:
	return [0, 0, 5, 0, 7, 0, 1, 0, 3][p]


func _conflicting_call(p: int) -> bool:
	for q in range(1, 9):
		if q != p and not compatible(p, q) and _serviceable(q):
			return true
	return false


func _left_waits(p: int) -> bool:
	# A call in the same group that runs with neither ring's present phase needs p to end.
	return _conflicting_call(p)


func _initial(p: int) -> float:
	var g: float = prog.min_green[p]
	if prog.added_init[p] > 0.0:
		g = maxf(g, minf(maxf(prog.max_init[p], g), arrivals[p] * prog.added_init[p]))
	return maxf(g, 2.0)


func _max(p: int) -> float:
	return maxf(prog.max2[p] if prog.plan == 2 else prog.max1[p], prog.min_green[p])


func _clear_time(p: int) -> float:
	return prog.yellow[p] + prog.red[p]


# ---------------------------------------------------------------- coordination

## The pattern the day plan asks for now.
func _choose_pattern() -> void:
	var want := 0
	if prog.mode == "MANUAL":
		want = prog.manual_pattern
	elif prog.mode == "TOD":
		var m := now() / 60.0
		var plan: Array = prog.day_plan
		if not plan.is_empty():
			want = plan[-1][1]
			for e: Array in plan:
				if m >= e[0]:
					want = e[1]
	if manual:
		want = 0
	if want != pattern:
		pattern = want
		_note("PATTERN %s" % ("FREE" if want == 0 else ("FLASH" if want == 255 else str(want))))
	var key := "%d %s" % [pattern, prog.patterns]
	if beat % 50 == 0 or key.length() != _plan_key.length() or key != _plan_key:
		_plan_key = key
		_lay_out()


func plan_of(n: int) -> Dictionary:
	return prog.patterns[n - 1] if n > 0 and n <= prog.patterns.size() else {}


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
		if prog.in_use[p] and pl.splits[p] < _initial(p) + _clear_time(p):
			return "SPLIT %d UNDER MINIMUM" % p
	if absf(total - c) > 0.5:
		return "SPLITS ADD TO %d" % roundi(total)
	return ""


## What a plan's splits come to on one side of the barrier, by ring.
func _group_sums(pl: Dictionary, g: int) -> Array:
	var sums := [0.0, 0.0]
	for p in range(1, 9):
		if prog.in_use[p] and GROUP[p] == g:
			sums[RING[p]] += pl.splits[p]
	return sums


func _lay_out() -> void:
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
				end[p] = x + pl.splits[p] - _clear_time(p)
				x += pl.splits[p]
				if p in prog.coordinated:
					ref = minf(ref, end[p])
	for p in range(1, 9):
		fo[p] = fposmod(end[p] - ref, cycle)
	_coord_ok = true


func _permitted(p: int) -> bool:
	if p in prog.coordinated:
		return true
	var need: float = maxf(_initial(p), prog.walk[p] + prog.ped_clear[p] if ped_call[p] else 0.0)
	var lead := 0.0
	for r in 2:
		if phase[r] > 0 and iv[r] == GREEN and not compatible(phase[r], p):
			lead = maxf(lead, _clear_time(phase[r]))
	return lc <= fo[p] - need - lead


func _coordinate() -> void:
	if pattern == 0 or not _coord_ok or manual or preempt > 0:
		coord = 0
		return
	var err := fposmod(_master() - offset - lc + cycle * 0.5, cycle) - cycle * 0.5
	# Out of step: run cycles up to a sixth shorter or longer until it is right again.
	var rate := 1.0
	coord = 1
	if absf(err) > 0.25:
		rate += clampf(err / TICK, -0.17, 0.17)
		coord = 3 if err > 0.0 else 2
	lc = fposmod(lc + TICK * rate, cycle)


func _forced(p: int) -> bool:
	if p in prog.coordinated:
		return true     # it yields as soon as a permitted call wants it to
	return fposmod(lc - fo[p], cycle) < cycle * 0.4


# ---------------------------------------------------------------- timing a ring

func _time(r: int) -> void:
	var p := phase[r]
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
				if max_t[r] >= prog.tbr[p] and prog.tbr[p] > 0.0:
					red_t[r] += TICK
			var limit: float = prog.passage[p]
			if prog.ttr[p] > 0.0 and prog.tbr[p] > 0.0:
				limit = lerpf(limit, minf(prog.min_gap[p], limit), clampf(red_t[r] / prog.ttr[p], 0.0, 1.0))
			if gap_t[r] >= limit - 0.01 and not prog.max_recall[p]:
				gapped[r] = true
			elif prog.simult_gap[p]:
				gapped[r] = false
		YELLOW:
			if t[r] >= prog.yellow[p] - 0.01:
				iv[r] = RED_CLR
				t[r] = 0.0
		RED_CLR:
			since_red[p] = 0.0
			if t[r] >= maxf(prog.red[p], prog.red_revert[p] if next[r] == p else 0.0) - 0.01:
				if next[r] > 0:
					_start(r, next[r])
				elif not at_barrier[r]:
					at_barrier[r] = true


func _time_ped(r: int, p: int) -> void:
	if ped[p] == DONT_WALK:
		# Someone pressed the button while this green was already on.
		if ped_call[p] and prog.ped_use[p] and preempt == 0:
			var need: float = prog.walk[p] + prog.ped_clear[p]
			var free_ok := (pattern == 0 or not _coord_ok) and not _conflicting_call(p)
			var coord_ok: bool = pattern > 0 and _coord_ok and p in prog.coordinated and cycle - lc > need + 1.0 and not _conflicting_call(p)
			if free_ok or coord_ok:
				_walk(p)
		return
	ped_t[p] += TICK
	if ped[p] == WALK and ped_t[p] >= prog.walk[p] - 0.01:
		var rest: bool = prog.rest_walk[p] and not _conflicting_call(p) and not manual
		# In step with its neighbours, the walk has to be over and cleared by the time the side street may go.
		if pattern > 0 and _coord_ok and p in prog.coordinated and cycle - lc <= prog.ped_clear[p] + 0.5:
			rest = false
		if not rest and not (manual and not advance_press):
			ped[p] = CLEAR
			ped_t[p] = 0.0
	elif ped[p] == CLEAR and ped_t[p] >= prog.ped_clear[p] - 0.01:
		ped[p] = DONT_WALK


func _walk(p: int) -> void:
	ped[p] = WALK
	ped_t[p] = 0.0
	ped_call[p] = 0


## Why the phase in a ring may end now, or 0 if it may not.
func _ready(r: int) -> int:
	if iv[r] == IDLE:
		return 6
	var p := phase[r]
	if iv[r] != GREEN:
		return 0
	if preempt > 0:
		if p == preempt or p == _left_beside(preempt):
			return 0
		return 4 if green_t[r] >= 2.0 and ped[p] != CLEAR else 0
	if green_t[r] < _initial(p) - 0.01 or ped[p] != DONT_WALK:
		return 0
	if manual:
		return 5 if advance_press else 0
	if not _conflicting_call(p):
		return 0
	if pattern > 0 and _coord_ok:
		if _forced(p):
			return 3
		return 1 if gapped[r] else 0
	if max_t[r] >= _max(p) - 0.01:
		return 2
	return 1 if gapped[r] else 0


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


func _resolve() -> void:
	var cross := _other_group()
	if manual and advance_press and cross < 0:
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
						all_ready = all_ready and _ready(x) > 0
					if all_ready:
						pending = group
						for x in 2:
							if iv[x] == GREEN:
								_end(x, 0, _ready(x))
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
		group = pending
		pending = -1
		for r in 2:
			at_barrier[r] = false
			var q := _first(r, group)
			if q == 0:
				for p: int in SEQ[r]:
					if GROUP[p] == group and prog.dual_entry[p] and prog.in_use[p] and not prog.omit[p]:
						q = p
			if q == 0 and manual:
				for p: int in SEQ[r]:
					if GROUP[p] == group and prog.in_use[p]:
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
	if ped[p] == WALK:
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
	call[p] = 0
	ped[p] = DONT_WALK
	if prog.ped_use[p] and (ped_call[p] or prog.ped_recall[p]) and preempt == 0:
		_walk(p)


# ---------------------------------------------------------------- preemption

func _preempt() -> void:
	if preempt != _pre_was:
		if preempt > 0:
			_note("PREEMPT %d ON" % preempt)
			call[preempt] = 1
			if prog.in_use[_left_beside(preempt)]:
				call[_left_beside(preempt)] = 1
		else:
			_note("PREEMPT OFF")
			for p in range(1, 9):
				if prog.in_use[p]:
					call[p] = 1
		_pre_was = preempt
		_pre_t = 0.0
	_pre_t += TICK


# ---------------------------------------------------------------- what goes to the load switches

func _all_red() -> void:
	for p in range(1, 9):
		out[p] = R if prog.in_use[p] else 0
	for i in 4:
		out[9 + i] = R if prog.ped_use[PEDS[i]] else 0
	for i in range(13, 17):
		out[i] = R if prog.fya[(i - 13) * 2 + 1] else 0


func _output() -> void:
	_all_red()
	for r in 2:
		var p := phase[r]
		if p == 0:
			continue
		if iv[r] == GREEN:
			out[p] = G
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


func _flash_out() -> void:
	for p in range(1, 9):
		out[p] = 0
		if prog.in_use[p] and _flash_t < 0.5:
			out[p] = prog.flash_color[p]
	for i in range(9, 17):
		out[i] = 0
	for l: int in [1, 3, 5, 7]:
		if prog.fya[l] and _flash_t < 0.5:
			out[13 + l / 2] = R


# ---------------------------------------------------------------- for the front panel

## Seconds until a ring's present interval ends as things stand, for the display.
func left_of(r: int) -> float:
	var p := phase[r]
	if p == 0:
		return 0.0
	match iv[r]:
		YELLOW: return maxf(0.0, prog.yellow[p] - t[r])
		RED_CLR: return maxf(0.0, prog.red[p] - t[r])
		GREEN:
			if ped[p] == WALK: return maxf(0.0, prog.walk[p] - ped_t[p])
			if ped[p] == CLEAR: return maxf(0.0, prog.ped_clear[p] - ped_t[p])
			if green_t[r] < _initial(p): return _initial(p) - green_t[r]
			return maxf(0.0, prog.passage[p] - gap_t[r])
	return 0.0


func interval_name(r: int) -> String:
	var p := phase[r]
	if p == 0:
		return "RED RST"
	match iv[r]:
		YELLOW: return "YELLOW"
		RED_CLR: return "RED CLR"
		GREEN:
			if ped[p] == WALK: return "WALK"
			if ped[p] == CLEAR: return "PED CLR"
			if green_t[r] < _initial(p): return "MIN GRN"
			if gap_t[r] < prog.passage[p]: return "PASSGE"
			return "REST" if not _conflicting_call(p) else "GREEN"
	return "RED RST"


## Seconds a countdown should show for a pedestrian phase, or -1.
func countdown(p: int) -> int:
	return ceili(prog.ped_clear[p] - ped_t[p]) if ped[p] == CLEAR else -1


func coordinated() -> bool:
	return pattern > 0 and _coord_ok


func _note(text: String) -> void:
	log.append([now(), text])
	if log.size() > 240:
		log.remove_at(0)


func _alarm(text: String) -> void:
	for a: Array in alarms:
		if a[1] == text:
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
	return bad
