class_name Signals
extends Node3D
## Every signal on the map. Those near the player run ten times a second and are drawn; the rest
## wait, and are run forward out of sight when the player comes back.

const WAKE := 480.0
const SLEEP := 620.0
const DRAW := 700.0

var sites: Array[SignalSite] = []
var by_node := {}
var views := {}             # site id -> SiteView
var cabs := {}              # site id -> Cabinet3D
var awake: Array[SignalSite] = []
var clock := 0.0
var focus := Vector3.ZERO
var _acc := 0.0
var _look := 0.0
var _pending: Array[SignalSite] = []


func setup(net: Dictionary, now: float) -> void:
	clock = now
	for d: Dictionary in net.signals:
		var s := SignalSite.new(d, now)
		sites.append(s)
		by_node[int(d.node)] = s


func site(id: int) -> SignalSite:
	for s in sites:
		if s.id == id:
			return s
	return null


func nearest(p: Vector3) -> SignalSite:
	var best: SignalSite = null
	for s in sites:
		if best == null or s.at.distance_squared_to(p) < best.at.distance_squared_to(p):
			best = s
	return best


func _process(delta: float) -> void:
	_look -= delta
	if _look <= 0.0:
		_look = 0.5
		refresh()
	if not _pending.is_empty():
		var s := _pending[0]
		run_ahead(s, 60)
		if s.catch_up <= 0:
			_pending.remove_at(0)
	_acc = minf(_acc + delta, 0.5)
	while _acc >= 0.1:
		_acc -= 0.1
		step()


## One tenth of a second for everything awake.
func step() -> void:
	clock = fposmod(clock + 0.1, 86400.0)
	for s in awake:
		if s.catch_up > 0:
			continue
		s.tick()
		for e: String in s.cab.events:
			if cabs.has(s.id):
				cabs[s.id].play("clunk" if e == "breaker" else "relay")
		s.cab.events.clear()
		if views.has(s.id):
			views[s.id].update()


func run_ahead(s: SignalSite, ticks: int) -> void:
	for i in mini(ticks, s.catch_up):
		# Cars that nobody sees: a call now and then on each detector.
		if i % 7 == 0:
			for q in s.ctl.detectors:
				q.on = randf() < 0.25
		s.tick()
		s.catch_up -= 1
	s.cab.events.clear()


## Ready now, for a jump across the map.
func finish() -> void:
	refresh()
	for s in _pending:
		run_ahead(s, 5000)
		if views.has(s.id):
			views[s.id].update()
	_pending.clear()


func refresh() -> void:
	for s in sites:
		var far := Vector2(s.at.x - focus.x, s.at.z - focus.z).length()
		if not s.awake and far < WAKE:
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
		elif s.awake and far > SLEEP:
			s.awake = false
			awake.erase(s)
			_pending.erase(s)
			s.catch_up = 0
		if not views.has(s.id) and far < DRAW:
			var v := SiteView.new(s)
			add_child(v)
			views[s.id] = v
			var c := Cabinet3D.new(s)
			add_child(c)
			cabs[s.id] = c
			break
		elif views.has(s.id) and far > DRAW + 120.0:
			views[s.id].queue_free()
			views.erase(s.id)
			cabs[s.id].queue_free()
			cabs.erase(s.id)


## Draws a site again after something on it has been changed.
func rebuild(s: SignalSite) -> void:
	if views.has(s.id):
		views[s.id].queue_free()
		var v := SiteView.new(s)
		add_child(v)
		views[s.id] = v
