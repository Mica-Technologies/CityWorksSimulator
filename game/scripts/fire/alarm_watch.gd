class_name AlarmWatch
extends Node
## The monitoring station, and what it does about an alarm: it telephones the fire department, unless the
## building's account has been put on test. The engine then comes through the streets. It is there whatever
## trade the player works in.

signal received(p: Premises.Place, on_test: bool)
signal sent(p: Premises.Place)
signal arrived(p: Premises.Place, burning: bool)

const TO_STATION := 3.0             # seconds before the signal is in
const TO_CALL := 25.0               # the operator reads it, and dials
const LONGEST := 240.0              # an engine that is stuck somewhere gets there on foot

var game: Game
var held := Callable()               # whether a dispatcher decides about this building
var minutes := 0.0
var wiring := {}                    # place id: FireWiring
var log := []                       # [time of day in seconds, text], the newest first
var _until := {}                    # place id: on test until this minute
var _calls := {}                    # place id: {st, t, engine}
var _t := 0.0


func setup(g: Game) -> void:
	game = g
	game.main.premises.opened.connect(_opened)


func _opened(p: Premises.Place) -> void:
	wiring[p.id] = FireWiring.new(p)
	p.fire.city_sends = true
	_calls.erase(p.id)


func on_test(id: String) -> bool:
	return _until.get(id, -1.0) > minutes


func until(id: String) -> float:
	return fposmod(game.signals.clock + (_until.get(id, 0.0) - minutes) * 60.0, 86400.0)


func test(p: Premises.Place, for_minutes: float) -> void:
	_until[p.id] = minutes + for_minutes
	_note("%s on test until %s." % [p.d.name, Hud.clock(until(p.id))])


func restore(p: Premises.Place) -> void:
	_until.erase(p.id)
	_note("%s back in service. Any signal now goes to the fire department." % p.d.name)


## The alarm that sounds now has been dealt with: nobody is called for it.
func excuse(p: Premises.Place) -> void:
	_calls[p.id] = {"st": "known", "t": 0.0}


## Tells the operator it is a false alarm, while they still have the telephone in their hand.
func cancel(p: Premises.Place) -> bool:
	if _calls.get(p.id, {}).get("st", "") != "calling":
		return false
	_calls[p.id].st = "known"
	_note("False alarm at %s. Nobody was sent." % p.d.name)
	return true


func state(id: String) -> String:
	return _calls.get(id, {}).get("st", "")


func pass_(m: float) -> void:
	minutes += m


func _note(text: String) -> void:
	log.push_front([game.signals.clock, text])
	if log.size() > 20:
		log.pop_back()


func _process(delta: float) -> void:
	minutes += delta / 60.0
	_t += delta
	if _t < 0.2:
		return
	var dt := _t
	_t = 0.0
	for id: String in _until.keys():
		if _until[id] <= minutes:
			_until.erase(id)
			_note("The test time is over. The account is back in service.")
			GameState.toast.emit("Monitoring station: the test time is over. Any signal now goes to the fire department.", "warn")
	for p in game.main.premises.places:
		if p.ready and wiring.has(p.id):
			wiring[p.id].step(dt)
			_watch(p, dt)


func _watch(p: Premises.Place, dt: float) -> void:
	var s := p.system
	var alarm := s.in_alarm and not s.drill and not s.storm
	var c: Dictionary = _calls.get(p.id, {})
	if c.is_empty():
		if alarm:
			_calls[p.id] = {"st": "new", "t": 0.0}
		elif p.fire.needs_help():
			if held.is_valid() and held.call(p):
				_calls[p.id] = {"st": "asked", "t": 0.0}
			else:
				_send(p)
		return
	c.t += dt
	match c.st:
		"new":
			if not alarm:
				_calls.erase(p.id)
			elif c.t >= TO_STATION:
				var yes := on_test(p.id)
				c.st = "known" if yes else "calling"
				c.t = 0.0
				_note("Fire alarm from %s.%s" % [p.d.name, " On test: logged, nobody called." if yes else ""])
				GameState.toast.emit("Monitoring station: alarm received from %s. %s" % [p.d.name, "You are on test, so nobody is called." if yes else "Calling the fire department."], "good" if yes else "danger")
				received.emit(p, yes)
		"known":
			if not alarm:
				_calls.erase(p.id)
		"calling":
			if c.t >= TO_CALL:
				if held.is_valid() and held.call(p):
					c.st = "asked"
				else:
					_send(p)
		"asked":
			if not alarm and not p.fire.sim.burning():
				_calls.erase(p.id)
		"coming":
			var there := game.fire.at_door()
			if there or c.t > LONGEST or (not c.engine and c.t > 60.0):
				c.st = "there"
				c.t = 0.0
				var hot: bool = p.fire.sim.burning() or not p.fire.incident.is_empty() and not p.fire.incident.restored
				p.fire.fd_arrive()
				arrived.emit(p, hot)
				if not hot:
					_note("The engine is at %s." % p.d.name)
					GameState.toast.emit("The engine is at the door. There is no fire. The captain wants a word with whoever set it off.", "danger")
		"there":
			if not p.fire.fd_on_site:
				game.fire.leave()
				c.st = "known"


func _send(p: Premises.Place) -> void:
	_note("Fire department sent to %s." % p.d.address)
	if GameState.radio == 0 or GameState.captions == 0 or GameState.automated:
		GameState.toast.emit("Dispatch: fire alarm, %s." % p.d.address, "danger")
	var far: float = p.gap(game.main.premises.focus)
	_calls[p.id] = {"st": "coming", "t": 0.0, "engine": far < 220.0 and game.fire.to_address(p.at(p.d.size[0] / 2.0, 0.0, p.d.size[1] + 3.0))}
	game.fire.answer(p.at(p.d.size[0] / 2.0, 0.0, p.d.size[1] + 3.0))
	sent.emit(p)
