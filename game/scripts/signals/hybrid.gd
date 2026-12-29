class_name Hybrid
extends RefCounted
## A pedestrian hybrid beacon (MUTCD, 11th Edition, Chapter 4J): a small signal in the middle of a block that is dark until somebody
## presses the button. Then drivers see a flashing yellow, a steady yellow, two steady reds while the people have their
## walk, and the two reds in turn while their time runs out. Then it is dark again.
##
## It is a SignalSite like any other, in a cabinet like any other, and only what its controller does and what its monitor
## looks for are different: those are here. Phase 2 is the street, with the left red and the yellow on channel 2 and the right red
## on channel 6. Phase 4 has the people, on channel 10. In `prog.hybrid` is what other signals don't have:
## {flash: s of flashing yellow, dark: the least s of dark between two rounds, buffer: s of red in turn after the hand, lead: s after the
## end of the main green next door at which its yellow is to begin}.

enum { DARK, FLASH_YELLOW, YELLOW, RED, WALK, CLEAR, BUFFER }
const NAMES := ["DARK", "FL YEL", "YELLOW", "RED", "WALK", "PED CLR", "BUFFER"]
const STREET := 2
const PEOPLE := 4
const LEFT := 2                  # channels
const RIGHT := 6
const WALKS := 10
const CHANNELS := [LEFT, RIGHT, WALKS]
const TYPE := "hybrid"
## The jobs of a signal that can come up at one.
const KINDS: Array[String] = []
const AFTER := 15.0              # and s after the cars of the signal next door have gone by
const ROOM := 4.0                # s of the plan's cycle in which a round may begin


static func is_one(d: Dictionary) -> bool:
	return d.has("hybrid")


# ---------------------------------------------------------------- what its controller does

## Takes the place of rings and barriers.
static func step(c: Controller) -> void:
	c.hy_t += Controller.TICK
	var p := c.prog
	match c.hy:
		DARK:
			if c.ped_call[PEOPLE] and c.hy_t >= float(p.hybrid.dark) and _may_begin(c):
				_go(c, FLASH_YELLOW)
		FLASH_YELLOW:
			if c.hy_t >= float(p.hybrid.flash) - 0.01:
				_go(c, YELLOW)
		YELLOW:
			if c.hy_t >= float(p.yellow[STREET]) - 0.01:
				_go(c, RED)
		RED:
			if c.hy_t >= float(p.red[STREET]) - 0.01:
				c.ped_call[PEOPLE] = 0
				c.ped[PEOPLE] = Controller.WALK
				c.ped_t[PEOPLE] = 0.0
				_go(c, WALK)
		WALK:
			c.ped_t[PEOPLE] = c.hy_t
			if c.hy_t >= float(p.walk[PEOPLE]) - 0.01:
				c.ped[PEOPLE] = Controller.CLEAR
				c.ped_t[PEOPLE] = 0.0
				_go(c, CLEAR)
		CLEAR:
			c.ped_t[PEOPLE] = c.hy_t
			if c.hy_t >= float(p.ped_clear[PEOPLE]) - 0.01:
				c.ped[PEOPLE] = Controller.DONT_WALK
				_go(c, BUFFER if float(p.hybrid.buffer) > 0.0 else DARK)
		BUFFER:
			if c.hy_t >= float(p.hybrid.buffer) - 0.01:
				_go(c, DARK)


static func _go(c: Controller, to: int) -> void:
	c.hy = to
	c.hy_t = 0.0
	c.hy_n += int(to == FLASH_YELLOW)
	# Each flash begins with its light on.
	if to in [FLASH_YELLOW, CLEAR]:
		c._flash_t = 0.0
	c._note(NAMES[to])


## Dark, from wherever it was.
static func rest(c: Controller) -> void:
	c.hy = DARK
	c.hy_t = 0.0
	c.ped.fill(Controller.DONT_WALK)
	c.ped_call.fill(0)


## Beside signals that run in step it waits until the cars that they let go together have passed.
static func _may_begin(c: Controller) -> bool:
	if c.mate != null and c.mate.coordinated():
		var m := c.mate
		return fposmod(m._master() - m.offset - float(c.prog.hybrid.lead) + float(c.prog.hybrid.flash), m.cycle) < AFTER
	if not c.coordinated():
		return true
	var at := fposmod(c._master() - c.offset - float(c.prog.hybrid.lead) + float(c.prog.hybrid.flash), c.cycle)
	return at < ROOM


## The plan of its neighbors: from there it takes how long the cycle is and where it begins.
static func lay_out(c: Controller) -> void:
	c._coord_ok = false
	c.coord = 0
	var pl := c.plan_of(c.pattern)
	if pl.is_empty():
		return
	c.cycle = pl.cycle
	c.offset = pl.offset
	c._coord_ok = true
	c.coord = 1


static func output(c: Controller) -> void:
	c.out.fill(0)
	var on := c._flash_t < 0.5
	c.out[WALKS] = Controller.R
	match c.hy:
		FLASH_YELLOW:
			c.out[LEFT] = Controller.Y if on else 0
		YELLOW:
			c.out[LEFT] = Controller.Y
		RED, WALK:
			c.out[LEFT] = Controller.R
			c.out[RIGHT] = Controller.R
			if c.hy == WALK:
				c.out[WALKS] = Controller.G
		CLEAR, BUFFER:
			c.out[LEFT if on else RIGHT] = Controller.R
			if c.hy == CLEAR and not on:
				c.out[WALKS] = 0


## Seconds until this part of the round is over, or 0 in the dark.
static func left(c: Controller) -> float:
	var p := c.prog
	return maxf(0.0, [0.0, float(p.hybrid.flash), float(p.yellow[STREET]), float(p.red[STREET]), float(p.walk[PEOPLE]), float(p.ped_clear[PEOPLE]), float(p.hybrid.buffer)][c.hy] - c.hy_t)


## Seconds from now until drivers have their red, or -1 if nobody has pressed. For who waits at the curb.
static func round_length(c: Controller) -> float:
	var p := c.prog
	return float(p.hybrid.flash) + float(p.yellow[STREET]) + float(p.red[STREET]) + float(p.walk[PEOPLE]) + float(p.ped_clear[PEOPLE]) + float(p.hybrid.buffer)


# ---------------------------------------------------------------- what its monitor looks for

## Dark is right here, so the monitor can't trip on it. What it knows is what must be lit beside the walk: both reds, and nothing yellow.
## `volts` are what goes out to the street. The rest of its watch, on power and controller, is that of any monitor.
static func watch(cab: Cabinet) -> void:
	var red := [cab.volts[LEFT * 3] > 60.0, cab.volts[RIGHT * 3] > 60.0]
	var yellow := cab.volts[LEFT * 3 + 1] > 20.0
	var walk := cab.volts[WALKS * 3 + 2] > 20.0
	var hand := cab.volts[WALKS * 3] > 60.0
	var missing := []
	if walk:
		for i in 2:
			if not red[i]:
				missing.append([LEFT, RIGHT][i])
	cab._held("CONFLICT", walk and yellow, [LEFT, WALKS])
	cab._held("RED FAIL", not missing.is_empty(), missing)
	cab._held("DUAL IND", yellow and (red[0] or red[1]) or walk and hand, [LEFT] if yellow else [WALKS])
	if cab.m_state != Cabinet.M_MONITOR:
		return
	# The yellow before the red has to last. While it flashes it never does, and no red follows a flash.
	if yellow:
		cab._yellow[LEFT] += Cabinet.DT
	elif red[0]:
		if cab._was_green[LEFT] and cab._yellow[LEFT] < 2.65:
			cab._min_yellow = cab._yellow[LEFT]
			cab._trip("SHORT YELLOW", [LEFT])
		cab._was_green[LEFT] = 0
	else:
		cab._yellow[LEFT] = 0.0
	if yellow:
		cab._was_green[LEFT] = 1


static func channel_name(ch: int) -> String:
	return {LEFT: "Left red, and the yellow", RIGHT: "Right red", WALKS: "Walk"}.get(ch, "Not used")


# ---------------------------------------------------------------- what drivers and walkers see

## What a driver sees: "" for dark, which means drive on, "FYB" a flashing yellow, "Y", "R" both reds, "FR" the reds in turn. A red
## that is burned out leaves the other one: that is still a red.
static func aspect(s: SignalSite) -> String:
	if s.cab.mode == Cabinet.DARK:
		return ""
	if s.cab.mode == Cabinet.FLASH:
		return "FYB" if s.cab.flashes(LEFT) and s._any_lamp_ok(LEFT * 3 + 1) else ""
	var reds := [LEFT * 3, RIGHT * 3].filter(func(i: int) -> bool: return s.cab.t - s.cab.last_lit[i] < 0.7 and s._any_lamp_ok(i))
	var now := reds.filter(func(i: int) -> bool: return s.cab.lamp[i] == 1)
	if s.ctl.hy in [RED, WALK]:
		return "R" if not now.is_empty() else ""
	if s.ctl.hy in [CLEAR, BUFFER]:
		return "FR" if not reds.is_empty() else ""
	if s._any_lamp(LEFT * 3 + 1) and s.ctl.hy == YELLOW:
		return "Y"
	return "FYB" if s.ctl.hy == FLASH_YELLOW and s.cab.t - s.cab.last_lit[LEFT * 3 + 1] < 0.7 and s._any_lamp_ok(LEFT * 3 + 1) else ""
