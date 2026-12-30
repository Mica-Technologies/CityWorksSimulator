class_name Signals
extends Node3D
## Every signal on the map. Those near the player run ten times a second and are drawn; the rest
## wait, and are run forward out of sight when the player comes back.

const WAKE := 480.0
const SLEEP := 620.0
const DRAW := 700.0
## Farther than this a site is put up over several frames.
const SOON := 250.0

var sites: Array[SignalSite] = []
var by_node := {}
var views := {}             # site id -> SiteView
var corners: Array[SignalSite] = []   # those where streets meet: all but the hybrid beacons, which stand between corners
var cabs := {}              # site id -> Cabinet3D
var awake: Array[SignalSite] = []
var clock := 0.0
var focus := Vector3.ZERO
var foci := Foci.new()               # others: the signals near them run as well, and are not drawn
var voices := ButtonVoices.new()     # the push buttons within earshot
var _acc := 0.0
var _look := 0.0
var _pending: Array[SignalSite] = []
var _rising: SiteView                # the one going up a pole at a time
var _round: Array[SignalSite] = []   # those that have their turn in this tenth of a second
var _turn := 0                       # and how many of them have had it

## Running one forward is spread out too: no more microseconds than this in a frame.
var ahead := 1000


func setup(net: Dictionary, now: float) -> void:
	clock = now
	add_child(voices)
	if net.get("rail"):
		for i in net.rail.crossings.size():
			_tie(net, i)
	for d: Dictionary in net.signals:
		var s := SignalSite.new(d, now)
		sites.append(s)
		if not Hybrid.is_one(d):
			corners.append(s)
			by_node[int(d.node)] = s
		Boot.breathe()
	for s in sites:
		if Hybrid.is_one(s.d) and int(s.d.hybrid.get("near", -1)) >= 0:
			s.ctl.mate = site(int(s.d.hybrid.near)).ctl


## Ties a level crossing to the signal beside it, if there is one close enough for its queue to reach the track.
static func _tie(net: Dictionary, i: int) -> void:
	var x: Dictionary = net.rail.crossings[i]
	for d: Dictionary in net.signals:
		var to := Vector2(d.p[0] - x.p[0], d.p[2] - x.p[2])
		if to.length() > 70.0:
			continue
		for a: Dictionary in d.approaches:
			var h := Vector2(a.heading[0], a.heading[1])
			if h.dot(to.normalized()) < 0.9:
				continue
			var room := Vector2(a.stop[0] - x.p[0], a.stop[2] - x.p[2]).dot(h)
			var omit := []
			for b: Dictionary in d.approaches:
				if int(b.leftPhase) > 0 and Vector2(b.heading[1], -b.heading[0]).dot(-h) > 0.9:
					omit.append(int(b.leftPhase))
			# Two seconds to start, then the queue from the stop line back over the track, and the last car clear of it.
			d.rail = {"x": i, "phase": int(a.phase), "omit": omit, "room": room, "green": ceilf(4.0 + (room + 9.0) / 2.6)}


func site(id: int) -> SignalSite:
	for s in sites:
		if s.id == id:
			return s
	return null


## The corner with a signal that is nearest to a place.
func nearest(p: Vector3) -> SignalSite:
	var best: SignalSite = null
	for s in corners:
		if best == null or s.at.distance_squared_to(p) < best.at.distance_squared_to(p):
			best = s
	return best


func _process(delta: float) -> void:
	_look -= delta
	if _look <= 0.0:
		_look = 0.5
		refresh()
		voices.look(views, focus)
	elif is_instance_valid(_rising) and _rising.more():
		_rising = null
		_look = minf(_look, 0.1)
	if not _pending.is_empty():
		# The nearest first: on a slow computer the ones behind the player must not keep the one ahead of them dark.
		var s := _pending[0]
		var least := _gap(s)
		for q in _pending:
			var gap := _gap(q)
			if gap < least:
				least = gap
				s = q
		var from := Time.get_ticks_usec()
		while s.catch_up > 0:
			run_ahead(s, 5)
			if Dice.spent(from, ahead):
				break
		if s.catch_up <= 0:
			_pending.erase(s)
	_acc = minf(_acc + delta, 0.5)
	while _acc >= 0.1:
		_acc -= 0.1
		_take_turns(_round.size())
		for s in awake:
			if not _round.has(s):
				_run(s)              # woken since the round began
		clock = fposmod(clock + 0.1, 86400.0)
		if not voices.on.is_empty():
			voices.follow()
		_round.assign(awake)
		_turn = 0
	_take_turns(int(_round.size() * _acc / 0.1))


## Each signal runs ten times a second, but not all in the same frame: forty at once is a frame that takes longer
## than those around it, ten times a second.
func _take_turns(upto: int) -> void:
	while _turn < upto:
		var s := _round[_turn]
		_turn += 1
		if s.awake:
			_run(s)


## How long ago the last tenth of a second began, for whoever wants the time finer than that.
func since() -> float:
	return _acc


## One tenth of a second for everything awake, at once.
func step() -> void:
	clock = fposmod(clock + 0.1, 86400.0)
	for s in awake:
		_run(s)


func _run(s: SignalSite) -> void:
	if s.catch_up > 0:
		# Only its clock goes on, so that it comes out on time. It has no more to make up for having waited: with many of
		# them on a slow computer that would grow faster than it is worked off, and they would stay dark.
		s.ctl.clock = fposmod(s.ctl.clock + 0.1, 86400.0)
		return
	s.tick()
	for e: String in s.cab.events:
		if cabs.has(s.id):
			cabs[s.id].play("clunk" if e == "breaker" else "relay")
	s.cab.events.clear()
	if views.has(s.id):
		views[s.id].update()


## Another time of day, here and at every signal that is running. One that is catching up is still that far behind.
func set_clock(to: float) -> void:
	# Those that have had their turn are a tenth of a second ahead, as they were.
	var early := {}
	for i in _turn:
		early[_round[i]] = true
	clock = to
	for s in awake:
		s.ctl.clock = fposmod(to - s.catch_up * 0.1 + (0.1 if early.has(s) else 0.0), 86400.0)


## `luck` where another thread does it: the game's own dice are the main one's.
func run_ahead(s: SignalSite, ticks: int, luck: RandomNumberGenerator = null) -> void:
	for i in mini(ticks, s.catch_up):
		# Cars that nobody sees: a call now and then on each detector.
		if i % 7 == 0:
			for q in s.ctl.detectors:
				q.on = (luck.randf() if luck else Dice.city.randf()) < 0.25
				q.erase("seen")
		s.tick()
		s.catch_up -= 1
	s.cab.events.clear()


## Ready now, for a jump across the map. A signal has nothing in common with the next one, so they run forward side by
## side, and this waits for them.
func finish() -> void:
	refresh(true)
	var tasks: Array[int] = []
	for s in _pending:
		if tasks.size() >= Boot.hands():
			Boot.wait([tasks.pop_front()] as Array[int])
		var luck := RandomNumberGenerator.new()
		luck.seed = Dice.city.randi()
		tasks.append(WorkerThreadPool.add_task(First.of("ahead", run_ahead.bind(s, 5000, luck)), true))
	Boot.wait(tasks)
	for s in _pending:
		if views.has(s.id):
			views[s.id].update()
	_pending.clear()


## How far a signal is from the nearest player.
func _gap(s: SignalSite) -> float:
	return Vector2(s.at.x - focus.x, s.at.z - focus.z).length() if foci.list.is_empty() else foci.gap(s.at, focus)


func refresh(all := false) -> void:
	var busy := false
	var going_up: Array[SiteView] = []
	for s in sites:
		var far := Vector2(s.at.x - focus.x, s.at.z - focus.z).length()
		var gap := _gap(s)
		if not s.awake and gap < WAKE:
			s.awake = true
			awake.append(s)
			s.ctl.clock = clock
			if not s.visited:
				# First time: power up long ago, so that it is running when it comes in sight.
				s.visited = true
				s.ctl.power_up()
				s.catch_up = 900
				s.ctl.clock = fposmod(clock - 90.0, 86400.0)
			else:
				s.catch_up = 300
				s.ctl.clock = fposmod(clock - 30.0, 86400.0)
			_pending.append(s)
		elif s.awake and gap > SLEEP:
			s.awake = false
			awake.erase(s)
			_pending.erase(s)
			s.catch_up = 0
		if far < DRAW and not cabs.has(s.id) and not busy:
			busy = not all
			if not views.has(s.id):
				if is_instance_valid(_rising):
					_rising.complete()
				var slowly := not all and far > SOON
				var v := SiteView.new(s, slowly or all)
				add_child(v)
				views[s.id] = v
				_rising = v if slowly else null
				if all:
					going_up.append(v)
				if slowly:
					continue   # its cabinet comes with the next look
			elif views[s.id] == _rising:
				_rising.complete()
				_rising = null
			var c := Cabinet3D.new(s)
			add_child(c)
			cabs[s.id] = c
			Boot.breathe()
		elif views.has(s.id) and far > DRAW + 120.0:
			views[s.id].queue_free()
			views.erase(s.id)
			if cabs.has(s.id):
				cabs[s.id].queue_free()
				cabs.erase(s.id)
		if views.has(s.id) and not views[s.id].loose.is_empty():
			views[s.id].set_down()
	# Side by side, each drawn on a thread of its own, and none left half done.
	while not going_up.is_empty():
		var before := going_up.size()
		for i in range(before - 1, maxi(-1, before - 1 - Boot.hands()), -1):
			if going_up[i].more():
				going_up.remove_at(i)
				Boot.breathe()
		if going_up.size() == before:
			OS.delay_usec(200)
			Boot.breathe()


var _anew := {}                          # sites to draw again when this frame is done


## Draws a site again after something on it has been changed: once, however much was changed in this frame. The old one is
## gone only at the end of the frame, and hundreds of them at a time are more bodies than the physics has room for.
func rebuild(s: SignalSite) -> void:
	if _anew.is_empty():
		_rebuild.call_deferred()
	_anew[s.id] = s


func _rebuild() -> void:
	var l := _anew.values()
	_anew.clear()
	for s: SignalSite in l:
		if not views.has(s.id):
			continue
		var before: SiteView = views[s.id]
		before.queue_free()
		var v := SiteView.new(s, false, before)
		add_child(v)
		views[s.id] = v
