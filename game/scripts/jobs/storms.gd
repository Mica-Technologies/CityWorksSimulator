class_name Storms
extends Node
## A storm: lightning takes feeders down, and every signal on them goes dark at once. There are more
## signals than hands. Some have batteries that carry them a while; for the rest the truck has eight
## portable stop signs and one generator, and the player decides who gets them. What counts is how many
## drivers came to a signal that told them nothing.

signal changed
signal finished(result: Dictionary)

const SIGNS := 8
const GENERATORS := 1
const PAY := 1200.0                # about what a night of it brings
const REACH := 70.0               # how near the truck has to be to carry something from it
## What share of drivers is in danger at a signal in each state.
const RISK := {"dark": 1.0, "signs": 0.3, "flash": 0.25, "normal": 0.0}
const WORD := {"dark": "Dark", "signs": "Dark, stop signs out", "flash": "In flash", "normal": "Running"}

var _off := {}                       # signals the grid took down: true while it is down, false while they charge
var _grid_t := 0.0
var game: Game
var active := {}                  # empty when all is quiet
var _rng := RandomNumberGenerator.new()
var _gens := {}                   # site id -> the generator standing there
var _slow := 0.0
var _since := 0.0               # seconds not reckoned yet: batteries and drivers need no finer step


func setup(g: Game) -> void:
	game = g
	Dice.shake(_rng, "storms")


static func signs_out(s: SignalSite) -> int:
	return s.approaches.filter(func(a: Dictionary) -> bool: return a.get("signed", false)).size()


func signs_left() -> int:
	var n := SIGNS
	for s in game.signals.sites:
		n -= signs_out(s)
	return n


func generators_left() -> int:
	return GENERATORS - game.signals.sites.filter(func(s: SignalSite) -> bool: return s.cab.generator).size()


static func cars_a_day(net: Dictionary, s: SignalSite) -> float:
	return s.approaches.reduce(func(v: float, a: Dictionary) -> float: return v + s.street(net, a).vol * 0.5, 0.0)


## Cars an hour through a signal now.
func volume(s: SignalSite) -> float:
	var v := cars_a_day(game.main.world.net, s)
	var h := game.signals.clock / 3600.0
	return v * (0.075 if h > 6.5 and h < 19.0 else (0.045 if h > 5.5 and h < 22.0 else 0.012))


static func state(s: SignalSite) -> String:
	var c := s.cab
	if c.line_v() < 80.0 or not c.breaker.main or not c.breaker.signal or not c.sw.police_signals:
		var n := signs_out(s)
		return "signs" if n > 0 and n >= s.approaches.size() else "dark"
	if c.weak_battery() or s.awake and c.mode == Cabinet.FLASH:
		return "flash"
	return "normal"


# ---------------------------------------------------------------- the storm

func start(near: Vector3) -> bool:
	if not active.is_empty() or Party.on and not Party.host:
		return false
	active = {"areas": [], "sites": [], "t": 0.0, "bad": 0.0, "nothing": 0.0, "notes": {}, "second": _rng.randf_range(300.0, 540.0), "damage": _rng.randf_range(120.0, 260.0), "burnt": false}
	game.main.sky.weather = SkyDome.STORM
	game._weather_t = 5400.0
	var a := _feeder(near, _rng.randf_range(300.0, 1100.0), 5, _rng.randf_range(2700.0, 3900.0))
	if a.is_empty():
		active = {}
		return false
	say("Storm: the power company lost a feeder. %d signals have no power. %s for the list." % [a.sites.size(), Keys.title("tablet")], "danger")
	changed.emit()
	return true


## Takes the signals round some place off the line.
func _feeder(near: Vector3, away: float, count: int, secs: float) -> Dictionary:
	var free := game.signals.corners.filter(func(s: SignalSite) -> bool:
		return s.cab.utility and game.jobs.active.get("site") != s and (s.cab.healthy() or not s.visited) and s.fallen.is_empty() and not game.jobs.open.any(func(j: Dictionary) -> bool: return j.site == s))
	if free.size() < count:
		return {}
	free.sort_custom(func(p: SignalSite, q: SignalSite) -> bool: return absf(p.at.distance_to(near) - away) < absf(q.at.distance_to(near) - away))
	var mid: SignalSite = free[_rng.randi() % mini(5, free.size())]
	free.sort_custom(func(p: SignalSite, q: SignalSite) -> bool: return p.at.distance_squared_to(mid.at) < q.at.distance_squared_to(mid.at))
	var a := {"at": mid.at, "r": 0.0, "left": secs, "slip": secs * _rng.randf_range(-0.15, 0.25), "sites": free.slice(0, count), "on": false}
	for s: SignalSite in a.sites:
		a.r = maxf(a.r, Vector2(s.at.x - mid.at.x, s.at.z - mid.at.z).length() + 90.0)
		s.cab.utility = false
		active.sites.append({"site": s, "area": a, "ghost": s.cab.battery.get("left", 0.0), "late": 0.0, "bad": 0.0, "was": state(s)})
	# A hybrid beacon there goes dark as well. That is how it rests, so it needs no STOP signs and nobody has to see to it.
	a.rest = game.signals.sites.filter(func(s: SignalSite) -> bool:
		return Hybrid.is_one(s.d) and s.cab.utility and game.jobs.active.get("site") != s and Vector2(s.at.x - mid.at.x, s.at.z - mid.at.z).length() < a.r)
	for s: SignalSite in a.rest:
		s.cab.utility = false
	active.areas.append(a)
	_blackout()
	if game.main.sky._boom <= 0.0:
		game.main.sky._next = 0.1
	return a


## Time goes on, in seconds: every frame, and at once when the player skips some.
func pass_(secs: float) -> void:
	while secs > 0.0 and not active.is_empty():
		var d := minf(secs, 5.0)
		secs -= d
		_step(d)


func _step(d: float) -> void:
	active.t += d
	for r: Dictionary in active.sites:
		var s: SignalSite = r.site
		s.cab.run_battery(d)
		var v := volume(s) / 3600.0 * d
		if not r.area.on:
			# What it would have been with nobody there.
			var b: Dictionary = s.cab.battery
			r.ghost = maxf(0.0, r.ghost - d)
			active.nothing += v * (RISK.dark if r.ghost <= 0.0 else (RISK.flash if r.ghost < b.cap * Cabinet.WEAK else 0.0))
		var now := state(s)
		# A signal that is dark with the utility back is a call of its own.
		if not r.area.on or now in ["dark", "signs"]:
			r.bad += v * RISK[now]
			active.bad += v * RISK[now]
		if r.area.on and now == "normal" and signs_out(s) > 0:
			r.late += d
		if now != r.was:
			if r.was in ["normal", "flash"] and now == "dark" and not r.area.on:
				say("%s went dark. Its battery ran out." % s.d.name, "danger")
			elif r.was == "normal" and now == "flash" and s.cab.source() == "battery":
				say("%s is in flash to save its battery." % s.d.name, "warn")
			r.was = now
			changed.emit()
	for a: Dictionary in active.areas:
		for s: SignalSite in a.get("rest", []):
			s.cab.run_battery(d)
		if a.on:
			continue
		a.left -= d
		if a.left <= 0.0:
			_restore(a)
	if active.second > 0.0:
		active.second -= d
		if active.second <= 0.0:
			var b := _feeder(game.player.global_position, _rng.randf_range(700.0, 1700.0), 3, _rng.randf_range(1500.0, 2400.0))
			if not b.is_empty():
				say("Another feeder is down near %s. %d more signals are out." % [b.sites[0].d.name, b.sites.size()], "danger")
			changed.emit()
	if active.damage > 0.0:
		active.damage -= d
		if active.damage <= 0.0:
			_damage(["turned", "head", "controller_dead", "splice"][_rng.randi() % 4], "")


func _restore(a: Dictionary) -> void:
	a.on = true
	for s: SignalSite in a.sites + a.get("rest", []):
		s.cab.utility = true
	_blackout()
	say("Power is back near %s. The signals start in flash, then run. Pick up your signs once they do." % a.sites[0].d.name, "good")
	if not active.burnt:
		# The surge as the line comes back finds the weakest one.
		var list: Array = a.sites.filter(func(s: SignalSite) -> bool: return Jobs.suits("surge", s) and s.cab.inlet == "LINE")
		if not list.is_empty():
			active.burnt = true
			var s: SignalSite = list[_rng.randi() % list.size()]
			var j := game.jobs.make("surge", s)
			game.jobs.inject(j)
			game.jobs.happened("surge", s, j.info, j.text)
			say("%s didn't come back with the others." % s.d.name, "warn")
	changed.emit()


## Wind and lightning break something elsewhere.
func _damage(kind: String, _why: String) -> void:
	var p := game.player.global_position
	var list := game.signals.sites.filter(func(s: SignalSite) -> bool: return Jobs.suits(kind, s) and s.cab.utility and not game.jobs._busy(s) and s.at.distance_to(p) > 200.0 and s.at.distance_to(p) < 2500.0)
	if list.is_empty():
		return
	var s: SignalSite = list[_rng.randi() % list.size()]
	var j := game.jobs.make(kind, s)
	game.jobs.inject(j)
	game.jobs.happened(kind, s, j.info, j.text)
	say("The storm did damage at %s. It's on the call list." % s.d.name, "warn")


func say(text: String, kind: String) -> void:
	GameState.toast.emit(text, kind)


## Street lights and windows go out with the feeder.
func _blackout() -> void:
	GameState.outages = active.get("areas", []).filter(func(a: Dictionary) -> bool: return not a.on).map(func(a: Dictionary) -> Vector4: return Vector4(a.at.x, a.at.z, a.r, 1.0))
	dark()


## Puts out what GameState.outages says is out.
func dark() -> void:
	# Where there is a grid the storm takes its transformers off, and what they feed goes dark by itself.
	if game.main.world.grid:
		game.main.world.grid.set_out("storm", [], game.main.world.grid.within(GameState.outages))
	for i in 2:
		RenderingServer.global_shader_parameter_set("outage_%s" % ["a", "b"][i], GameState.outages[i] if i < GameState.outages.size() else Vector4.ZERO)
	for n: Node in get_tree().get_nodes_in_group("street_light"):
		World.black_out(n)


## Signals on a line that a power job took down lose it as well: they run on their batteries, then go dark. The one
## that the player has a job at is left alone.
func _follow_grid(secs: float) -> void:
	var g: PowerGrid = game.main.world.grid
	if not g or g._cut.is_empty() and _off.is_empty():
		return
	for s in game.signals.sites:
		var c := s.cab
		if g.cut_off(s.at):
			if c.utility and game.jobs.active.get("site") != s:
				c.utility = false
				_off[s] = true
		elif _off.get(s, false):
			c.utility = true
			_off[s] = false
		if _off.has(s):
			c.run_battery(secs)
			if not _off[s] and (c.battery.is_empty() or not c.bbs_good() or c.battery.left >= c.battery.cap):
				_off.erase(s)


func _process(delta: float) -> void:
	if not game.started:
		return
	_grid_t += delta
	if _grid_t >= 1.0:
		_follow_grid(_grid_t)
		_grid_t = 0.0
	if active.is_empty():
		return
	_since += delta
	if _since >= 0.25:
		pass_(_since)
		_since = 0.0
	_slow -= delta
	if _slow <= 0.0:
		_slow = 1.0
		if over():
			finish()


## The power is back everywhere and nothing of ours is still out there.
func over() -> bool:
	return not active.is_empty() and active.second <= 0.0 and active.areas.all(func(a: Dictionary) -> bool: return a.on) and signs_left() == SIGNS and active.sites.all(func(r: Dictionary) -> bool: return _clean(r.site) and state(r.site) in ["normal", "flash"])


static func _clean(s: SignalSite) -> bool:
	return signs_out(s) == 0 and not s.cab.generator and s.cab.inlet == "LINE"


## What to do at a signal, for the list and for the corner of the screen: [text, done].
func steps(r: Dictionary) -> Array:
	var s: SignalSite = r.site
	var n := signs_out(s)
	if not r.area.on:
		if s.cab.generator:
			return [["Generator running", true], ["Transfer switch on GEN", s.cab.inlet == "GEN"]]
		return [["Stop signs, %d of %d approaches" % [n, s.approaches.size()], n >= s.approaches.size()], ["or a generator at the cabinet", false]]
	return [["Signal running again", state(s) == "normal"], ["Stop signs picked up", n == 0], ["Transfer switch back on LINE", s.cab.inlet == "LINE"], ["Generator back on the truck", not s.cab.generator]]


## The one in most need: the most drivers with nothing to go by.
func worst() -> Array:
	var l: Array = active.get("sites", []).duplicate()
	l.sort_custom(func(p: Dictionary, q: Dictionary) -> bool: return RISK[state(p.site)] * volume(p.site) > RISK[state(q.site)] * volume(q.site))
	return l


# ---------------------------------------------------------------- the end

func finish() -> Dictionary:
	if active.is_empty():
		return {}
	var notes := []
	var saved: float = 1.0 - active.bad / maxf(active.nothing, 1.0)
	var safe := clampi(roundi(saved / 0.45 * 60.0), 0, 60)
	notes.append([safe, "%d of %d drivers were spared a dead signal" % [roundi(maxf(0.0, active.nothing - active.bad)), roundi(active.nothing)]])
	var left := 0
	var late := 0
	for r: Dictionary in active.sites:
		if not _clean(r.site) or not r.area.on:
			left += 1
		if r.late > 420.0:
			late += 1
	var tidy := maxi(0, 25 - late * 8 - left * 10)
	if tidy == 25:
		notes.append([25, "Every sign was picked up soon after its signal came back"])
	else:
		if late > 0:
			notes.append([0, "Stop signs left up beside a green light at %d signal%s" % [late, "" if late == 1 else "s"]])
		if left > 0:
			notes.append([0, "%d signal%s left for the morning crew" % [left, "" if left == 1 else "s"]])
		notes.append([tidy, "Cleaning up"])
	var back: int = 15 if left == 0 and active.sites.all(func(r: Dictionary) -> bool: return state(r.site) == "normal") else 5
	notes.append([back, "You saw every signal running again" if back == 15 else "You didn't check that every signal was running again"])
	var total := safe + tidy + back
	var stars := 5 if total >= 90 else (4 if total >= 75 else (3 if total >= 55 else (2 if total >= 35 else 1)))
	var pay := 420.0 + 14.0 * total
	var out := {"total": total, "stars": stars, "notes": notes, "pay": pay, "count": active.sites.size(), "minutes": active.t / 60.0}
	if not game.jobs.practice:
		game.jobs.money += pay
	clear()
	game.jobs.save()
	finished.emit(out)
	return out


## Everything as it was, with no storm.
func clear() -> void:
	for r: Dictionary in active.get("sites", []):
		var s: SignalSite = r.site
		s.cab.utility = true
	for a: Dictionary in active.get("areas", []):
		for s: SignalSite in a.get("rest", []):
			s.cab.utility = true
	for s in game.signals.sites:
		s.cab.generator = false
		s.cab.inlet = "LINE"
		if not s.cab.battery.is_empty():
			s.cab.battery.left = s.cab.battery.cap
		for a: Dictionary in s.approaches:
			a.erase("signed")
	active = {}
	for g: Node3D in _gens.values():
		if is_instance_valid(g):
			g.queue_free()
	_gens.clear()
	_blackout()
	if game.main.sky.weather == SkyDome.STORM:
		game.main.sky.weather = SkyDome.RAIN
		game._weather_t = 600.0
	changed.emit()


# ---------------------------------------------------------------- hands

func _truck_near(at: Vector3) -> bool:
	if game.truck.global_position.distance_to(at) < REACH:
		return true
	say("It's on the truck. Bring the truck to this signal.", "warn")
	return false


func sign_(s: SignalSite, i: int, at: Vector3) -> void:
	var a: Dictionary = s.approaches[i]
	if a.get("signed", false):
		a.erase("signed")
		GameState.deed.emit("sign_in", s, i)
	else:
		if signs_left() <= 0:
			say("All %d stop signs are in use. Pick some up where the power is back." % SIGNS, "warn")
			return
		if not _truck_near(at):
			return
		a.signed = true
		GameState.deed.emit("sign_out", s, i)
	changed.emit()


func plug(cab: Cabinet3D) -> void:
	var c := cab.site.cab
	if c.generator:
		if c.inlet == "GEN" and c.utility:
			say("Switch the transfer switch back to LINE first.", "warn")
			return
		c.generator = false
		if _gens.has(cab.site.id):
			_gens[cab.site.id].queue_free()
			_gens.erase(cab.site.id)
	else:
		if generators_left() <= 0:
			say("The generator is at another signal. Bring it back to the truck first.", "warn")
			return
		if not _truck_near(cab.global_position):
			return
		c.generator = true
		_gens[cab.site.id] = _generator(cab)
	changed.emit()


func _generator(cab: Cabinet3D) -> Node3D:
	var n := Node3D.new()
	add_child(n)
	var at: Vector3 = cab.global_position - cab.global_basis.x * -(cab._l.w / 2000.0 + 0.95) + cab.global_basis.z * 0.1
	at.y = game.main.world.ground(at, at.y, at.y + 1.0)
	n.global_transform = Transform3D(cab.global_basis, at)
	var kit := {}
	var x := 0.30
	var z := 0.24
	for s: float in [-1.0, 1.0]:
		Hardware.tube(kit, "red", [Vector3(-x, 0.03, s * z), Vector3(-x, 0.52, s * z), Vector3(x, 0.52, s * z), Vector3(x, 0.03, s * z), Vector3(-x, 0.03, s * z)], [0.014, 0.014, 0.014, 0.014, 0.014], 8)
		Hardware.tube(kit, "red", [Vector3(s * x, 0.52, -z), Vector3(s * x, 0.52, z)], [0.014, 0.014], 8)
	Hardware.box(kit, "red", Transform3D(Basis.IDENTITY, Vector3(0, 0.42, 0)), Vector3(0.24, 0.075, 0.19))
	Hardware.box(kit, "charcoal", Transform3D(Basis.IDENTITY, Vector3(-0.05, 0.19, 0)), Vector3(0.19, 0.13, 0.16))
	Hardware.box(kit, "alu", Transform3D(Basis.IDENTITY, Vector3(0.2, 0.2, 0)), Vector3(0.05, 0.1, 0.12))
	Hardware.tube(kit, "dull", [Vector3(0, 0.49, 0), Vector3(0, 0.52, 0)], [0.03, 0.03], 12)
	# The cord to the inlet.
	var plug_at: Vector3 = n.to_local(cab.point("inlet"))
	Hardware.tube(kit, "cable", [Vector3(-0.1, 0.2, -0.17), Vector3(-0.12, 0.02, -0.34), plug_at * Vector3(1, 0, 1) + Vector3(0, 0.03, -0.2), plug_at + Vector3(0, -0.12, -0.12), plug_at], [0.011, 0.011, 0.011, 0.011, 0.016], 8)
	var mi := MeshInstance3D.new()
	mi.mesh = Hardware.commit(kit)
	n.add_child(mi)
	var a := AudioStreamPlayer3D.new()
	a.stream = Sounds.motor()
	a.pitch_scale = 1.7
	a.unit_size = 2.5
	a.max_distance = 60.0
	a.volume_db = -8.0
	n.add_child(a)
	a.play()
	return n
