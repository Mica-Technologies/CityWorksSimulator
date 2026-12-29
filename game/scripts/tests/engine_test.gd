extends Node
## Tests of the controller, cabinet and monitor with no scene:
##   godot --headless --path game res://scenes/engine_test.tscn -- --test rules

var fails := 0
var checks := 0


func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		print("FAIL  ", what)


func unit(phases: Array, peds := [], recall := [2, 6]) -> Controller:
	var c := Controller.new()
	for p: int in phases:
		c.prog.in_use[p] = true
		c.prog.recall[p] = p in recall
	for p: int in peds:
		c.prog.ped_use[p] = true
		c.prog.walk[p] = 7.0
		c.prog.ped_clear[p] = 15.0
	c.state = Controller.RUN
	c._begin()
	c.call.fill(0)
	c.ped_call.fill(0)
	c.ped.fill(0)
	return c


func det(c: Controller, p: int) -> Dictionary:
	var d := {"phase": p, "delay": 0.0, "extend": 0.0, "mode": "presence", "on": false, "failed": false, "t_on": 0.0, "t_off": 9.0, "holding": false}
	c.detectors.append(d)
	return d


func run(c: Controller, s: float) -> void:
	for i in roundi(s * 10.0):
		c.tick()


## Conflicting channels on at once?
func clash(c: Controller) -> bool:
	if c.prog.bike_ch > 0 and c.out[c.prog.bike_ch] & 6:
		for a in [3, 4, 7, 8, 10, 12, 14, 16]:
			if a != c.prog.bike_ch and c.out[a] & 6:
				print("   bicycles with ", a)
				return true
	for a in range(1, 17):
		if a == c.prog.bike_ch or (c.out[a] & 6) == 0:
			continue
		for b in range(a + 1, 17):
			if b != c.prog.bike_ch and (c.out[b] & 6) != 0 and not Cabinet.may_run(a, b):
				print("   ", a, " with ", b, "  phases ", c.phase, " iv ", c.iv)
				return true
	return false


func _ready() -> void:
	# Parts run on their own, side by side: rules, fuzz0-2, map.
	var said := Array(OS.get_cmdline_user_args()).filter(func(a: String) -> bool: return not a.begins_with("--"))
	var part: String = "" if said.is_empty() else said[0]
	if part in ["", "rules"]:
		_rules()
		_cabinet()
	for style in 3:
		if part in ["", "fuzz%d" % style]:
			_fuzz(style)
	if part in ["", "map"]:
		_map()
	print("%s %d checks, %d failed" % [part, checks, fails])
	get_tree().quit(1 if fails else 0)


func _rules() -> void:
	var c := unit([2, 4, 6, 8])
	run(c, 600.0)
	check(c.out[2] == 4 and c.out[6] == 4, "1 rests in green with no other call")

	c = unit([2, 4, 6, 8])
	var d2 := det(c, 2)
	var d6 := det(c, 6)
	var d4 := det(c, 4)
	run(c, 20.0)
	d6.on = true
	d4.on = true
	run(c, 10.0)
	check(c.iv[0] == 1 and c.iv[1] == 1, "2 a gapped ring waits for the other at the barrier")
	d6.on = false
	run(c, 3.0)
	check(c.iv[0] == 2 and c.iv[1] == 2, "2 both rings end together")

	c = unit([2, 4, 6, 8])
	d2 = det(c, 2)
	d4 = det(c, 4)
	d2.on = true
	run(c, 50.0)
	d4.on = true
	var n := 0
	while c.iv[0] == 1 and n < 2000:
		c.tick()
		n += 1
	check(absf(n / 10.0 - c.prog.max1[2]) < 0.35, "3 max green times from the conflicting call: %.1f" % (n / 10.0))

	c = unit([1, 2, 5, 6, 4, 8])
	run(c, 20.0)
	c.call[1] = 1
	run(c, 2.0)
	check(c.iv[0] == 2 and c.iv[1] == 1, "4 a left ends only its own ring")
	run(c, 8.0)
	check(c.out[1] == 4 and c.out[6] == 4, "4 the left runs beside its through")

	c = unit([2, 4, 6, 8], [4])
	run(c, 20.0)
	c.ped_button[4] = 1
	n = 0
	var walked := false
	for i in 900:
		c.tick()
		if c.out[4] == 4:
			n += 1
		walked = walked or c.out[10] == 4
	check(walked and n >= 219, "5 green covers walk and clearance: %.1f" % (n / 10.0))

	# The countdown: only while the hand flashes, from the whole time down to zero, a second at a time.
	c = unit([2, 4, 6, 8], [4])
	run(c, 20.0)
	c.ped_button[4] = 1
	var counted := []
	for i in 900:
		c.tick()
		var left := c.countdown(4)
		check((left >= 0) == (c.ped[4] == Controller.CLEAR), "5 a number of %d beside state %d" % [left, c.ped[4]])
		if left >= 0 and (counted.is_empty() or counted[-1] != left):
			counted.append(left)
	check(counted == range(15, -1, -1), "5 the countdown runs from 15 to 0: %s" % [counted])

	# A rider who has been seen gets the longer green, once; a car alone does not.
	for rider: bool in [false, true]:
		c = unit([2, 4, 6, 8])
		d2 = det(c, 2)
		d4 = det(c, 4)
		c.prog.bike_min[4] = 13.0
		c.prog.bike_need[4] = 13.0
		run(c, 20.0)
		d4.on = true
		c.bike_call[4] = 1 if rider else 0
		n = 0
		for i in 500:
			d4.on = c.out[4] == 1 and n == 0
			d2.on = true
			c.tick()
			n += 1 if c.out[4] == 4 else 0
		check(absf(n / 10.0 - (13.0 if rider else 7.0)) < 0.35 and not c.bike_call[4], "bicycle minimum, %s: %.1f" % ["a rider" if rider else "a car", n / 10.0])
		check(c.audit().is_empty(), "the bicycle minimum passes the check")
	c.prog.bike_min[4] = 0.0
	check(c.audit().any(func(e: Array) -> bool: return e[0] == 4 and e[1] == "bike_min"), "and a short one does not")

	# An engine comes on the main street while the signal is clearing for the side street.
	c = unit([2, 4, 6, 8])
	run(c, 20.0)
	c.call[4] = 1
	while c.iv[0] != 2:
		c.tick()
	c.evp_in = 2
	var wrong := 0
	for i in 150:
		c.tick()
		wrong += 1 if c.out[4] == Controller.G else 0
	check(wrong == 0 and c.out[2] == Controller.G, "an engine is not kept waiting for a green on the other street: %.1f s" % (wrong / 10.0))

	# Back to the green it has just left: never before the red revert time is up.
	c = unit([2, 4, 6, 8])
	c.prog.red.fill(1.0)
	c.prog.red_revert.fill(3.5)
	run(c, 20.0)
	c.call[4] = 1
	while c.iv[0] != 2:
		c.tick()
	c.evp_in = 2
	n = 0
	for i in 150:
		c.tick()
		n += 1 if c.out[2] == Controller.R else 0
	check(absf(n / 10.0 - 3.5) < 0.25, "red revert holds the red when a green comes back: %.1f" % (n / 10.0))

	_extend()
	_head_start()
	_left_testing()
	_priority()
	_stop()
	_trains()


## A signal tied to a level crossing: phases 4 and 8 cross the track, and 3 turns onto it.
func _trains() -> void:
	# A train that comes while people are crossing beside the track phase.
	var c := by_track()
	c.ped_call[4] = 1
	c.call[4] = 1
	var n := 0
	while c.ped[4] != Controller.CLEAR and n < 1200:
		c.tick()
		n += 1
	c.prog.rail_green = 3.0
	c.rail_in = true
	run(c, 20.0)
	check(c.rail_st == Controller.TRAIN_DWELL and c.out[4] == Controller.R and c.ped[4] == Controller.DONT_WALK and c.countdown(4) == -1, "no hand flashes on beside a red light while a train passes: ped %d, count %d" % [c.ped[4], c.countdown(4)])

	# An officer at the hand button while the train goes by.
	c = by_track()
	c.rail_in = true
	run(c, 60.0)
	c.manual = true
	var over := 0
	for i in 1200:
		c.advance_press = i % 50 == 0
		c.tick()
		for p: int in [3, 4, 5, 8]:
			over += 1 if c.out[p] == Controller.G else 0
	check(c.rail_st == Controller.TRAIN_DWELL and over == 0, "the hand button gives no green to the track under a train: %d ticks" % over)

	# The signal starts again out of flash with the train still there.
	c = by_track()
	c.rail_in = true
	run(c, 60.0)
	c.leave_flash()
	run(c, 12.0)
	check(c.state == Controller.RUN and c.rail_st == Controller.CLEAR_TRACK, "after a restart under a train the track is cleared first, not state %d" % c.rail_st)
	n = 0
	while c.rail_st == Controller.CLEAR_TRACK and n < 900:
		c.tick()
		n += 1
	check(c.rail_st == Controller.TRAIN_DWELL and c.rail_t >= c.prog.rail_green - 0.05, "and has its whole green")


func by_track() -> Controller:
	var c := unit([1, 2, 3, 4, 5, 6, 8], [4])
	c.prog.rail_phase = 4
	c.prog.rail_green = 10.0
	c.prog.rail_omit = [5]
	run(c, 20.0)
	return c


## A late bus gets a few seconds and no more, and nobody else loses their turn or their walk for it.
func _priority() -> void:
	# Its green stays up to ten seconds past its due, once.
	var greens := []
	for bus: bool in [false, true]:
		var c := unit([2, 4, 6, 8])
		var d2 := det(c, 2)
		var d4 := det(c, 4)
		run(c, 20.0)
		d2.on = true
		d4.on = true
		c.tsp_in = 2 if bus else 0
		var n := 0
		while c.iv[0] == 1 and n < 2000:
			c.tick()
			n += 1
		greens.append(n / 10.0)
		if bus:
			run(c, c.prog.yellow[2] + c.prog.red[2] + 1.0)
			check(c.out[4] == 4, "priority: the side street goes next")
			var least := 0
			while c.out[4] == 4 and least < 900:
				c.tick()
				least += 1
			check(least > 200, "priority: not twice running, the side street has its whole green: %.1f" % (least / 10.0))
	check(absf(greens[1] - greens[0] - Controller.TSP_HOLD) < 0.35, "priority: green held %.1f s more" % (greens[1] - greens[0]))
	# An early green: the side street has its least, and somebody on foot has all of theirs.
	for walks: bool in [false, true]:
		var c := unit([2, 4, 6, 8], [4])
		var d2 := det(c, 2)
		var d4 := det(c, 4)
		run(c, 20.0)
		d4.on = true
		if walks:
			c.ped_button[4] = 1
		while c.out[4] != 4:
			c.tick()
		d2.on = true
		c.tsp_in = 2
		var n := 0
		var hand := 0
		while c.out[4] == 4 and n < 2000:
			c.tick()
			n += 1
			hand = c.ped[4]
		check(hand == 0 and absf(n / 10.0 - (22.0 if walks else 7.0)) < 0.45, "priority: early green after %.1f s, %s" % [n / 10.0, "with a walk" if walks else "nobody walking"])
		check(c.ended[0] == 7, "priority: the log says why")
	# A fire engine and a train both come before it.
	var c := unit([2, 4, 6, 8])
	det(c, 2).on = true
	run(c, 20.0)
	c.tsp_in = 2
	run(c, 1.0)
	c.evp_in = 4
	run(c, 14.0)
	check(c.tsp == 0 and c.pre == 4 and c.out[4] == 4, "priority: gives way to a fire engine")
	# By plan it leaves no phase out.
	var by := []
	for bus: bool in [false, true]:
		c = unit([1, 2, 3, 4, 5, 6, 7, 8], [2, 4, 6, 8])
		c.prog.patterns = [{"cycle": 120.0, "splits": [0, 20.0, 40.0, 20.0, 40.0, 20.0, 40.0, 20.0, 40.0], "offset": 17.0}]
		c.prog.day_plan = [[0, 1]]
		for p in range(1, 9):
			det(c, p).on = true
		var count := PackedInt32Array()
		count.resize(9)
		var was := PackedInt32Array()
		was.resize(9)
		for i in 36000:
			c.tsp_in = 2 if bus and i % 1500 < 400 else 0
			c.tick()
			for p in range(1, 9):
				count[p] += 1 if c.out[p] == 4 and was[p] != 4 else 0
				was[p] = c.out[p]
		by.append(count)
	for p in range(1, 9):
		check(by[1][p] >= by[0][p] - 1, "priority: phase %d is served as often: %d and %d" % [p, by[0][p], by[1][p]])


## Random calls for a simulated six hours, free and by plan, watching for conflict and short yellow.
func _fuzz(style: int) -> void:
	var c: Controller
	if true:
		c = unit([1, 2, 3, 4, 5, 6, 7, 8], [2, 4, 6, 8])
		if style > 0:
			c.prog.fya = [0, 1, 0, 1, 0, 1, 0, 1, 0]
		else:
			c.prog.bike_ch = 16
			c.prog.bike = [2, 6]
			c.prog.bike_min = [0, 0, 9.0, 0, 0, 0, 9.0, 0, 0]
		if style == 2:
			c.prog.patterns = [{"cycle": 120.0, "splits": [0, 20.0, 40.0, 20.0, 40.0, 20.0, 40.0, 20.0, 40.0], "offset": 17.0}]
			c.prog.day_plan = [[0, 1], [720, 0], [900, 1]]
			check(c.check_plan(1) == "", "plan valid: " + c.check_plan(1))
		if style > 0:
			c.prog.adv_walk = [0, 0, 4.0, 0, 5.0, 0, 0, 0, 3.0]     # on some, so that the rings start apart
		var ds := []
		for p in range(1, 9):
			ds.append(det(c, p))
		var rng := RandomNumberGenerator.new()
		rng.seed = 5 + style
		var clashes := 0
		var short := 0
		var fast_red := 0
		var y := PackedInt32Array()
		y.resize(9)
		var served := PackedInt32Array()
		served.resize(9)
		var red := PackedInt32Array()
		red.resize(9)
		red.fill(99)
		var worst := 0
		var wait := PackedInt32Array()
		wait.resize(9)
		var in_step := 0
		var bike := {"y": 0, "r": 99, "bad": 0, "n": 0}
		var t0 := Time.get_ticks_msec()
		var ticks := 216000
		for i in ticks:
			if i % 5 == 0:
				var k := rng.randi() % 8
				ds[k].on = rng.randf() < 0.42
				if rng.randf() < 0.01:
					c.ped_button[Controller.PEDS[rng.randi() % 4]] = 1
				if rng.randf() < 0.0006:
					c.preempt = [0, 2, 4, 6, 8][rng.randi() % 5] if c.preempt == 0 else 0
				elif c.preempt > 0 and rng.randf() < 0.02:
					c.preempt = 0
				if c.prog.rail_phase == 0 and c.prog.in_use[6]:
					c.prog.rail_phase = 6
					c.prog.rail_green = 14.0
					c.prog.rail_omit = [3]
				if rng.randf() < (0.0004 if not c.rail_in else 0.0015):
					c.rail_in = not c.rail_in
				if style != 2 and i % 1000 == 0:
					c.tsp_in = [0, 2, 4, 6, 8][(i / 1000 * 7 + style) % 5]
				if rng.randf() < 0.0004:
					c.evp_in = [0, 2, 4, 6, 8][rng.randi() % 5]
			c.tick()
			if style == 2 and c.pattern > 0 and c.coord == 1:
				in_step += 1
			if clash(c):
				clashes += 1
				if clashes > 3:
					break
			if c.prog.bike_ch > 0:
				# Its own yellow and red are whole, every time, whatever a train or an engine does.
				match c.out[c.prog.bike_ch]:
					2: bike.y += 1
					1:
						bike.bad += 1 if bike.y > 0 and absf(bike.y / 10.0 - 4.0) > 0.11 else 0
						bike.r = 1 if bike.y > 0 else bike.r + 1
						bike.y = 0
					4:
						bike.bad += 1 if bike.y > 0 or bike.r > 0 and bike.r < 19 else 0
						bike.n += 1 if bike.r > 0 else 0
						bike.r = 0
			for p in range(1, 9):
				var o := c.out[p]
				if o == 2:
					y[p] += 1
				elif o == 1:
					if y[p] > 0 and absf(y[p] / 10.0 - c.prog.yellow[p]) > 0.11:
						short += 1
					y[p] = 0
					red[p] += 1
				elif o == 4:
					if red[p] > 0 and red[p] < 15:
						fast_red += 1
					served[p] += 1 if red[p] > 0 else 0
					red[p] = 0
				wait[p] = wait[p] + 1 if o == 1 and c.call[p] and not c.rail_in and c.pre == 0 else 0
				worst = maxi(worst, wait[p])
		print("fuzz %d: %.1f us a tick, served %s, longest wait %.0f s, in step %d%%" % [style, (Time.get_ticks_msec() - t0) * 1000.0 / ticks, served, worst / 10.0, in_step * 100 / ticks])
		check(c.prog.bike_ch == 0 or bike.bad == 0 and bike.n > 100, "the bicycle face clears properly: %s" % bike)
		check(clashes == 0, "7 no conflicting greens (style %d): %d" % [style, clashes])
		check(short == 0, "8 every yellow is as programmed (style %d): %d" % [style, short])
		check(fast_red == 0, "6 red never flashes by (style %d): %d" % [style, fast_red])
		check(served[1] > 50 and served[4] > 50, "every phase is served (style %d)" % style)
		check(worst < 4000, "nobody waits for ever (style %d)" % style)
		if style == 2:
			check(in_step > ticks / 2, "stays in step with the plan")


## A detector's extension holds the green for a car between the loop and the stop line, and brings no green by itself.
func _extend() -> void:
	var greens := []
	for more: float in [0.0, 3.0]:
		var c := unit([2, 4, 6, 8])
		var d := det(c, 4)
		d.extend = more
		run(c, 20.0)
		d.on = true
		while c.out[4] != 4:
			c.tick()
		c.call[2] = 1
		run(c, 9.0)
		d.on = false
		var n := 0
		while c.out[4] == 4 and n < 600:
			c.tick()
			n += 1
		greens.append(n / 10.0)
		run(c, 60.0)
		check(c.out[4] == 1, "nobody is called back by an extension")
	check(absf(greens[1] - greens[0] - 3.0) < 0.25, "EXTEND holds the green that much longer: %s" % [greens])


## The walk ahead of the green: people are on the road before the cars turn, and the green is as long as ever.
func _head_start() -> void:
	for plan: bool in [false, true]:
		var c := unit([2, 4, 6, 8], [4])
		c.prog.adv_walk[4] = 4.0
		if plan:
			c.prog.patterns = [{"cycle": 90.0, "offset": 0.0, "splits": [0, 0, 50.0, 0, 40.0, 0, 50.0, 0, 40.0]}]
			c.prog.mode = "MANUAL"
			c.prog.manual_pattern = 1
		run(c, 40.0)
		c.ped_button[4] = 1
		var lead := 0
		var green := 0
		var bad := 0
		for i in 1500:
			c.tick()
			lead += 1 if c.out[10] == 4 and c.out[4] == 1 else 0
			green += 1 if c.out[4] == 4 else 0
			bad += 1 if c.out[4] & 6 and c.out[2] & 6 else 0
		check(absf(lead / 10.0 - 4.0) < 0.15 and bad == 0, "ADV WALK gives the walk its head start: %.1f" % (lead / 10.0))
		check(green / 10.0 >= 17.9, "and the green still lasts until they are across: %.1f" % (green / 10.0))
	# With nobody at the button the green comes at once, and an engine never waits for a head start.
	var c := unit([2, 4, 6, 8], [4])
	c.prog.adv_walk[4] = 9.0
	run(c, 40.0)
	c.call[4] = 1
	var held := 0
	for i in 300:
		c.tick()
		held += 1 if c.phase[0] == 4 and c.iv[0] == Controller.GREEN and c.out[4] == 1 else 0
	check(held == 0, "no head start with nobody crossing")
	run(c, 40.0)
	c.ped_button[4] = 1
	while c.out[10] != 4:
		c.tick()
	c.evp_in = 4
	run(c, 0.3)
	check(c.out[4] == 4, "an engine on that street has its green at once")


## A preemption test started at the front panel and forgotten.
func _left_testing() -> void:
	var c := unit([2, 4, 6, 8])
	run(c, 20.0)
	c.preempt = 4
	run(c, 60.0)
	check(c.pre == 4 and c.out[4] == 4, "a test call holds its street")
	run(c, 90.0)
	check(c.pre == 0 and c.preempt == 0, "and lets go by itself when nobody ends it")


func _stop() -> void:
	var c := unit([2, 4, 6, 8])
	run(c, 20.0)
	c.call[4] = 1
	run(c, 1.0)
	var left := c.left_of(0)
	c.stop_time = true
	run(c, 30.0)
	check(c.iv[0] == 2 and absf(c.left_of(0) - left) < 0.01, "9 stop time freezes the interval")
	c.stop_time = false
	run(c, 5.0)
	check(c.iv[0] != 2, "9 and lets it go on")


func site(fya := false) -> Cabinet:
	var c := unit([1, 2, 4, 5, 6, 8], [2, 4])
	c.prog.recall = [false, true, true, true, true, true, true, true, true]
	if fya:
		c.prog.fya = [0, 1, 0, 0, 0, 1, 0, 0, 0]
	var b := Cabinet.new(c)
	for ch: int in ([1, 2, 4, 5, 6, 8, 9, 10, 13, 15] if fya else [1, 2, 4, 5, 6, 8, 9, 10]):
		b.used[ch] = 1
		b.flash_prog[ch] = 1 if ch <= 8 else 0
	b.program_card()
	c.power_down()
	return b


func go(b: Cabinet, s: float) -> void:
	for i in roundi(s * 10.0):
		b.tick()


func _cabinet() -> void:
	var b := site()
	go(b, 5.0)
	check(b.mode == Cabinet.FLASH, "powers up in flash")
	go(b, 300.0)
	check(b.healthy(), "then runs: %s" % b.fault)
	b = site(true)
	go(b, 1200.0)
	check(b.healthy() and b.m_log.is_empty(), "flashing arrows do not upset the monitor: %s %s" % [b.fault, b.fault_ch])
	for f: Array in [["ls red open", "RED FAIL"], ["ls green short", "DUAL IND"], ["cable short", "CONFLICT"], ["controller off", "CVM"], ["supply dead", "24V-1"], ["short yellow", "SHORT YELLOW"], ["card out", "PROGRAM CARD"]]:
		b = site()
		go(b, 100.0)
		match f[0]:
			"ls red open": b.ls[4].bad = {"R": "open"}
			"ls green short": b.ls[4].bad = {"G": "short"}
			"cable short": b.shorts = [[4 * 3 + 2, 2 * 3 + 2]]
			"controller off": b.sw.controller = false
			"supply dead": b.supply.bad = {"dead": true}
			"short yellow": b.ctl.prog.yellow[4] = 2.0
			"card out":
				b.mmu.card = false
				b.breaker.main = false
				go(b, 2.0)
				b.breaker.main = true
		go(b, 200.0)
		check((b.fault == f[1] or f[1] == "DUAL IND" and b.fault == "CONFLICT") and b.mode == Cabinet.FLASH, "%s gives %s: %s %s" % [f[0], f[1], b.fault, b.fault_ch])
		b.reset()
		go(b, 100.0)
		check(not b.healthy() and b.mode == Cabinet.FLASH, "%s comes back after a reset alone: %s" % [f[0], b.fault])
		b.ls[4].bad = {}
		b.shorts = []
		b.sw.controller = true
		b.supply.bad = {}
		b.ctl.prog.yellow[4] = 4.0
		b.mmu.card = true
		b.reset()
		go(b, 200.0)
		check(b.healthy(), "%s mended runs again: %s" % [f[0], b.fault])
	b = site(true)
	go(b, 100.0)
	b.ls[13].bad = {"R": "open", "Y": "short"}
	go(b, 100.0)
	check(b.fault == "CONFLICT" and 13 in b.fault_ch, "a yellow arrow stuck on beside a green across it is a conflict: %s %s" % [b.fault, b.fault_ch])
	b = site()
	go(b, 100.0)
	b.contactor.in = false
	go(b, 5.0)
	check(b.fault == "RED FAIL" and b.mode == Cabinet.FLASH, "with the contactor pulled out nothing feeds the signals: %s" % b.fault)
	b = site()
	go(b, 60.0)
	b.grounded[6] = true
	go(b, 100.0)
	check(b.mode == Cabinet.DARK and not b.breaker.signal, "a grounded wire trips the breaker")
	b.lifted[2] = true
	b.breaker.signal = true
	go(b, 100.0)
	check(b.breaker.signal and b.mode == Cabinet.NORMAL, "lifting its wires lets the rest run")
	# Flash goes out over the same wires: a red on ground trips there too, a green only when its turn comes.
	for colour in [0, 2]:
		b = site()
		go(b, 60.0)
		b.sw.flash = true
		b.grounded[4 * 3 + colour] = true
		go(b, 30.0)
		check(b.breaker.signal == (colour == 2), "in flash a grounded %s wire %s" % (["red", "trips the breaker"] if colour == 0 else ["green", "does no harm"]))
		b.sw.flash = false
		go(b, 100.0)
		check(not b.breaker.signal, "and running it trips")


## Every signal on every map, a quarter of an hour each at a different time of day.
## Through phase -> the one that opposes it, where lefts turn on a plain green ball.
func _trappable(s: SignalSite) -> Dictionary:
	var out := {}
	for a: Dictionary in s.approaches:
		var p := int(a.phase)
		var o: int = {2: 6, 6: 2, 4: 8, 8: 4}.get(p, 0)
		if o > 0 and "L" in a.moves and a.left not in ["protected", "fya"] and s.ctl.prog.in_use[o]:
			out[p] = o
	return out


## In step with its neighbours and with somebody waiting on every side: each phase is served in every cycle.
func _every_cycle(s: SignalSite) -> void:
	var c := s.ctl
	c.prog.day_plan = [[0, 2]]
	c.warm_start(43000.0)
	var served := {}
	var was := [0, 0]
	var secs: float = c.prog.patterns[1].cycle * 6.0
	for i in int(secs * 10.0):
		for q in c.detectors:
			q.on = true
		c.tick()
		for r in 2:
			if c.phase[r] != was[r]:
				was[r] = c.phase[r]
				served[was[r]] = served.get(was[r], 0) + 1
	for p in [3, 4, 7, 8]:
		if c.prog.in_use[p] and c.detectors.any(func(q: Dictionary) -> bool: return q.phase == p):
			check(served.get(p, 0) >= 5, "%s: phase %d is served in every cycle, not %d of 6" % [s.d.name, p, served.get(p, 0)])

	# And while it finds its way back into step, from 40 s behind: nobody who waits is passed by, cycle after cycle.
	c.lc = fposmod(c.lc - 40.0, c.cycle)
	var last := {}
	var worst := {}
	for i in int(secs * 10.0):
		for q in c.detectors:
			q.on = true
		c.tick()
		for p in [3, 4, 7, 8]:
			if c._is_green(p):
				last[p] = i * 0.1
			worst[p] = maxf(worst.get(p, 0.0), i * 0.1 - last.get(p, 0.0))
	for p in [3, 4, 7, 8]:
		if c.prog.in_use[p] and c.detectors.any(func(q: Dictionary) -> bool: return q.phase == p):
			check(worst[p] < c.cycle * 2.2, "%s: phase %d waits %.0f s of a %.0f s cycle while it gets back into step" % [s.d.name, p, worst[p], c.cycle])


## The signals where the walk comes on before the green: how many there are, that every car waits through it, bicycles and
## lefts too, that nobody turns on red into it, and that each phase still has its turn in time.
func _leads(m: Dictionary, w: Dictionary) -> void:
	var by := {}
	var n := 0
	for d: Dictionary in w.signals:
		var with: Array = d.phases.keys().filter(func(k: String) -> bool: return d.phases[k].has("lead")).map(func(k: String) -> int: return int(k))
		if with.is_empty():
			continue
		n += 1
		by[d.district] = by.get(d.district, 0) + 1
		var s := SignalSite.new(d, 43000.0)
		var c := s.ctl
		var p := c.prog
		check(d.era >= 0.5 and with.all(func(q: int) -> bool: return p.adv_walk[q] >= 3.0 and p.adv_walk[q] <= 7.0 and p.adv_walk[q] <= p.walk[q] or not p.ped_use[q]), "%s: a newer signal, and 3 to 7 seconds" % d.name)
		check(range(d.peds.size()).all(func(i: int) -> bool: return not int(d.peds[i].phase) in with or d.peds[i].button and PushButtons.at(s.id, d, i).kind in PushButtons.SPEAKS), "%s: every button of an early walk speaks" % d.name)
		check(not d.approaches.any(func(a: Dictionary) -> bool: return a.left == "doghouse"), "%s: no five-light head" % d.name)
		var early := {}
		var wrong := []
		var since := {}
		for i in 6000:
			for q in c.detectors:
				q.on = not c._is_green(q.phase) or i % 90 < 60      # who has red stays where they are
			if i % 300 == 0:
				for q: int in Controller.PEDS:
					if p.ped_use[q]:
						c.ped_button[q] = 1
			s.tick()
			for j in 4:
				var q: int = Controller.PEDS[j]
				if not q in with or not p.ped_use[q]:
					continue
				var o := Controller.across(q)
				var walks: bool = c.out[9 + j] == Controller.G
				if walks and c.out[q] == Controller.R:
					since[q] = since.get(q, 0) + 1
					# Nobody who could turn over this crosswalk has a light to go by: the cars beside it, those across, bicycles.
					var turns: bool = d.approaches.any(func(a: Dictionary) -> bool: return int(a.phase) == o and "L" in a.moves and a.left == "permissive")
					if turns and c.out[o] == Controller.G and not c.prog.in_use[o - 1] and not c.prog.in_use[q - 1]:
						wrong.append("lefts from %d" % o)
					if p.fya[q - 1] and c.out[13 + (q - 1) / 2] & 6 and not c.out[q - 1] & 6:
						wrong.append("the flashing arrow beside %d" % q)
					if q in p.bike and p.bike_ch > 0 and c.out[p.bike_ch] == Controller.G and not c._is_green(o):
						wrong.append("bicycles with %d" % q)
				elif since.get(q, 0) > 0:
					early[q] = maxf(early.get(q, 0.0), since[q] / 10.0)
					since[q] = 0
		check(wrong.is_empty(), "%s: nobody goes over the early walk: %s" % [d.name, wrong.slice(0, 3)])
		for q: int in with:
			if p.ped_use[q]:
				check(early.has(q) and early[q] >= p.adv_walk[q] - 0.15 and early[q] <= 7.15, "%s: the walk on %d is %.1f s early, for %.0f" % [d.name, q, early.get(q, 0.0), p.adv_walk[q]])
		var plain := _waits(d, false)
		var with_it := _waits(d, true)
		if d.coordinated:
			# It corrects its clock by 17 seconds in 100, so it takes a cycle / 0.17 at most, a little under six cycles, and no
			# longer for the early walk. From then on nobody waits longer than a cycle less their own least green.
			var cycle: float = c.cycle
			check(with_it.step <= cycle / 0.17 + 15.0 and with_it.step <= plain.step + 1.0, "%s: in step after %.0f s, and after %.0f without the early walk, in a cycle of %.0f" % [d.name, with_it.step, plain.step, cycle])
			for q: int in with_it.waits:
				check(with_it.waits[q] <= cycle - p.min_green[q] + 0.5, "%s: phase %d waits %.0f s in a cycle of %.0f with %.0f s of green at the least" % [d.name, q, with_it.waits[q], cycle, p.min_green[q]])
		else:
			# Running free, the limit is the old wait and the head starts of its own two streets, half a second for rounding.
			var more := 0.0
			for q: int in [2, 4]:
				more += maxf(p.adv_walk[q], p.adv_walk[Controller.across(q)])
			for q: int in plain.waits:
				check(with_it.waits[q] <= plain.waits[q] + more + 0.5, "%s: phase %d waits %.1f s, and %.1f without the early walk of %.0f s in all" % [d.name, q, with_it.waits[q], plain.waits[q], more])
		check(s.cab.healthy(), "%s: and the monitor finds nothing: %s" % [d.name, s.cab.fault])
		for i in p.patterns.size():
			check(p.patterns[i].cycle <= 130.0, "%s: plan %d is no longer than its neighbors': %d s" % [d.name, i + 1, p.patterns[i].cycle])
	print("%s: the walk comes on before the green at %d of %d signals: %s" % [m.name, n, w.signals.size(), by])
	if m.id in ["merrimack", "mesaquieta"]:
		check(n >= w.signals.size() * 0.05 and n <= w.signals.size() * 0.25, "%s: a share of the newer signals has it, %d" % [m.name, n])
		check(by.get("downtown", 0) >= 3, "%s: downtown first: %s" % [m.name, by])


## A busy signal, with the early walk or without: cars at every detector and somebody who wants to cross every half minute.
## {step: seconds until it is in step with its neighbors, waits: the longest each phase waits for its green after that}
func _waits(d: Dictionary, early: bool) -> Dictionary:
	var c := SignalSite.new(d, 43000.0).ctl
	if not early:
		c.prog.adv_walk.fill(0.0)
	for q in c.detectors:
		q.on = true
	var last := {}
	var worst := {}
	var step := -1
	var i := 0
	# Two cycles to be served in once it is in step, and then five that count.
	while i < 12000 and (step < 0 or i < step + 7000):
		if i % 300 == 0:
			for q: int in Controller.PEDS:
				if c.prog.ped_use[q]:
					c.ped_button[q] = 1
		c.tick()
		if step < 0 and i > 0 and (c.coord == 1 or not d.coordinated):
			step = i
		for q in range(1, 9):
			if c.prog.in_use[q]:
				if c.out[q] == Controller.G:
					last[q] = i
				if step >= 0 and i >= step + 2000:
					worst[q] = maxf(worst.get(q, 0.0), (i - last.get(q, 0)) / 10.0)
		i += 1
	return {"step": step / 10.0 if step >= 0 else INF, "waits": worst}


## How the left turns with a phase of their own are signaled. One signal has one kind, and in the first city about half of
## them, in every larger district, go on a green arrow only.
func _lefts(m: Dictionary, w: Dictionary) -> void:
	var all := [0, 0]
	var by := {}
	for d: Dictionary in w.signals:
		var kinds := {}
		for a: Dictionary in d.approaches:
			if int(a.leftPhase) > 0:
				kinds[a.left] = true
				var heads: Array = d.heads.filter(func(h: Dictionary) -> bool: return int(h.phase) == int(a.leftPhase))
				var type: String = {"protected": "arrow3", "fya": "fya4", "doghouse": "doghouse"}[a.left]
				check(not heads.is_empty() and heads.all(func(h: Dictionary) -> bool: return h.type == type), "%s: a %s left has heads of its kind" % [d.name, a.left])
				check(d.phases[str(int(a.leftPhase))].mode == a.left, "%s: and its phase is timed as one" % d.name)
		if kinds.is_empty():
			continue
		var row: Array = by.get_or_add(d.district, [0, 0])
		for q: Array in [all, row]:
			q[0] += int(kinds.has("protected") and kinds.size() == 1)
			q[1] += 1
		if m.id == "merrimack":
			check(kinds.size() == 1, "%s: one kind of left turn, not %s" % [d.name, kinds.keys()])
	print("%s: lefts on a green arrow only at %d of %d signals: %s" % [m.name, all[0], all[1], by])
	if m.id != "merrimack":
		return
	check(all[0] >= all[1] * 0.45 and all[0] <= all[1] * 0.55, "%s: about half of the signals have lefts on a green arrow only, not %d of %d" % [m.name, all[0], all[1]])
	for k: String in by:
		check(by[k][1] < 10 or by[k][0] >= by[k][1] * 0.35 and by[k][0] <= by[k][1] * 0.7, "%s, %s: both kinds, not %d of %d" % [m.name, k, by[k][0], by[k][1]])


func _map() -> void:
	for m: Dictionary in Maps.all(true):
		var w: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(m.dir + "/world.json"))
		_lefts(m, w)
		_leads(m, w)
		var bad := 0
		var bikes := 0
		var traps := {}
		var us := 0
		var n := 0
		var k := 0
		for d: Dictionary in w.signals:
			k += 1
			var s := SignalSite.new(d, fposmod(k * 3511.0, 86400.0))
			for i in range(1, s.ctl.prog.patterns.size() + 1):
				check(s.ctl.check_plan(i) == "", "%s plan %d: %s" % [d.name, i, s.ctl.check_plan(i)])
			check(s.ctl.audit().is_empty(), "%s timing: %s" % [d.name, s.ctl.audit()])
			if s.d.coordinated and k % 2 == 0:
				_every_cycle(SignalSite.new(d, 43000.0))
			var b := s.cab.bike_ch
			if b > 0:
				bikes += 1
				var crossing := range(1, 17).filter(func(c: int) -> bool: return s.cab.used[c] and s.cab.permit.has(s.cab.key(b, c)) and Cabinet.phase_of(c) in [3, 4, 7, 8])
				check(b > 12 and not s.ctl.prog.fya[(b - 13) * 2 + 1] and crossing.is_empty(), "%s: the bicycle channel %d is its own, and never runs with %s" % [d.name, b, crossing])
				check(s.d.heads.filter(func(q: Dictionary) -> bool: return SignalSite.is_bike(q)).size() == s.d.bikes.size(), "%s: bicycle faces are heads" % d.name)
			if k % 3 and b == 0:
				continue
			var trap := _trappable(s)
			var was := s.ctl.out.duplicate()
			var t0 := Time.get_ticks_usec()
			for i in 3000:
				if i % 37 == 0:
					for q in s.ctl.detectors:
						q.on = (i / 37 + int(q.phase) * 5) % 4 == 0
				s.tick()
				# A yellow trap: the light goes yellow for a driver waiting to turn left on a plain green,
				# while the traffic coming at them keeps its green.
				for q: int in trap:
					if was[q] == Controller.G and s.ctl.out[q] == Controller.Y and s.ctl.out[trap[q]] == Controller.G:
						traps[d.name] = q
				was = s.ctl.out.duplicate()
			us += Time.get_ticks_usec() - t0
			n += 3000
			if not s.cab.healthy():
				bad += 1
				print("   ", d.name, ": ", s.cab.fault, " ", s.cab.fault_ch)
		# Bicycle signals stand where a path or a protected lane meets a signal. A city with neither has none.
		if not w.edges.any(func(e: Dictionary) -> bool: return e.get("bike") is Dictionary and e.bike.k in ["path", "protected"]):
			check(bikes == 0, "%s: no path or protected lane, and %d bicycle signals" % [m.name, bikes])
		else:
			check(bikes >= 10, "%s: %d bicycle signals" % [m.name, bikes])
		check(traps.is_empty(), "%s: no yellow trap (%d: %s)" % [m.name, traps.size(), traps])
		check(bad == 0, "%s: every signal runs without a fault (%d bad)" % [m.name, bad])
		print("%s: %d signals, %.0f us a tick with cabinet" % [m.name, w.signals.size(), float(us) / n])
