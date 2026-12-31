class_name MedicCalls
extends RefCounted
## Ambulances that other trades ask for while another player is the medic: that player gets the call on their list, and
## whoever asked hears when they are coming and when they are there. When nobody takes it, or it takes them too long,
## one of the city's own ambulances goes instead. Towing works the same way, see TowService.request_car.

const ANSWER := 45.0                 # seconds a medic has to take the call before another ambulance goes
const PATIENCE := 240.0              # and to get there once they have
const STATES := ["coming", "there", "done", "no"]

var trade: MedicTrade
var calls := {}                      # number -> a call this player has made: {nr, at, nature, place, scene, to, state, t}
var _nr := Dice.city.randi() % 1000000 * 1000  # what somebody still has from another evening is not taken for one of these


## Hands the call to another player, if one is a medic. {} when none is.
func ask(at: Vector3, nature: String, place: String, scene: bool) -> Dictionary:
	var to := Party.first("medic", true) if Party.ready_() else 0
	if to in [0, Party.me()]:
		return {}
	_nr += 1
	var c := {"nr": _nr, "at": at, "nature": nature, "place": place.left(60), "scene": scene, "to": to, "state": "called", "t": 0.0}
	calls[_nr] = c
	Party._tell(to, "ems", ["call", _nr, told(c)])
	return c


static func told(c: Dictionary) -> Dictionary:
	return {"at": c.at, "nature": c.nature, "place": c.place, "scene": c.scene}


func near(at: Vector3) -> Dictionary:
	for c: Dictionary in calls.values():
		if c.at.distance_to(at) < 60.0:
			return c
	return {}


## Whether whoever asked still has to wait for another player's ambulance.
static func waited_for(c: Dictionary) -> bool:
	return c.get("state", "") in ["called", "coming"]


func wait(delta: float) -> void:
	for c: Dictionary in calls.values():
		c.t += delta
		if not (Party.ready_() and Party.who.has(c.to)):
			_ours(c)
		elif c.state == "called" and c.t > ANSWER or c.state == "coming" and c.t > PATIENCE:
			Party._tell(c.to, "ems", ["off", c.nr])
			_ours(c)


## Nobody comes from there: one of the city's own goes.
func _ours(c: Dictionary) -> void:
	calls.erase(c.nr)
	if waited_for(c):
		c.state = "city"
		trade.ems.ask(c.at)


func _news(from: int, nr: int, state: String) -> void:
	var c: Dictionary = calls.get(nr, {})
	if c.is_empty():
		return
	if c.to != from:
		# Two medics share their list, and it need not be the one who was asked that takes the call.
		if not (state == "coming" and c.state == "called" and Party.who.get(from, {}).get("trade", "") == "medic"):
			return
		c.to = from
	match state:
		"coming":
			if c.state == "called":
				c.state = state
				c.t = 0.0
				GameState.toast.emit("%s is on the way with the ambulance." % Party._name(from), "info")
		"there":
			if waited_for(c):
				c.state = state
				GameState.toast.emit("%s is here with the ambulance." % Party._name(from), "good")
		"no": _ours(c)
		"done":
			calls.erase(nr)
			c.state = state


## What other players say about ambulances.
func heard(from: int, d: Array) -> void:
	match str(d[0]):
		"call":
			if not trade.mine() or not trade.game.started or trade.practice or not trade.called(d[2], [from, d[1]]):
				say([from, d[1]], "no")
		"off":
			if trade.mine():
				trade.called_off([from, d[1]])
		"say": _news(from, d[1], d[2])


func say(caller: Array, state: String) -> void:
	Party._tell(int(caller[0]), "ems", ["say", int(caller[1]), state])
