class_name AiBuses
extends Node
## The agency's other buses: a few near the player that keep to a route, pull in at its stops and go on. They are cars
## of the traffic like any others, told which way to go and where to stop.

const MOST := 3
const FROM := 150.0                  # not put on the road nearer than this
const TO := 420.0

var trade: BusTrade
var _t := 2.0
var _rng := RandomNumberGenerator.new()
var called := 0                      # stops they have made
var _mine: Array = []
var _left := {}


func _process(delta: float) -> void:
	_t -= delta
	if _t > 0.0 or not trade.game.started:
		return
	_t = 1.5
	var tr: Traffic = trade.game.main.traffic
	if tr.led:
		_mine.clear()
		return
	_mine = _mine.filter(func(c: Traffic.Car) -> bool: return c in tr.cars)
	for c: Traffic.Car in _mine:
		called += maxi(0, int(_left.get(c.uid, 0)) - c.calls.size())
		_left[c.uid] = c.calls.size()
	if _left.size() > 40:
		_left.clear()
	if _mine.size() < (MOST if GameState.quality > 0 else 1) + tr.foci.list.size() and tr.demand() > 0.3:
		_put(tr)


## The stops and the way of one direction as a car needs them: [[lane, metres along]] by leg, and the turns.
func orders(q: Dictionary, from: int) -> Array:
	var net := trade.net
	var calls := []
	var k := from
	for x: Dictionary in q.stops:
		var s: Dictionary = net.stops[int(x.stop)]
		for i in range(k, q.legs.size()):
			if TransitNet.key(q.legs[i]) == TransitNet.key([s.e, s.dir]):
				var id: int = net.lanes(q.legs[i])[-1]
				calls.append([id, float(net.along(id, s.p)[1])])
				k = i
				break
	return [calls, net.steps(q.legs.slice(from))]


func _put(tr: Traffic) -> void:
	var net := trade.net
	var here := tr.foci.any(tr.focus, tr.facing, _rng.randf())
	for tries in 12:
		var r: Dictionary = net.routes[_rng.randi() % net.routes.size()]
		var q: Dictionary = r.dirs[_rng.randi() % 2]
		var i := _rng.randi_range(0, maxi(0, q.legs.size() - 3))
		var list := net.lanes(q.legs[i])
		if list.is_empty():
			continue
		var l := tr.lane(list[-1])
		var s := _rng.randf_range(0.2, 0.7) * l.length
		if l.length < 50.0 or tr.closed.has(l.id):
			continue
		var at: Vector3 = Traffic.along(l.pts, l.cum, s)[0]
		if Vector2(at.x - here[0].x, at.z - here[0].z).length() > TO or not tr.foci.unseen(at, tr.focus, tr.facing, FROM, 300.0, 0.3):
			continue
		var o := orders(q, i)
		# Those behind it on the first street are not its to serve.
		var calls: Array = o[0].filter(func(c: Array) -> bool: return c[0] != l.id or c[1] > s + 25.0)
		var car := tr.put_bus(l.id, s, o[1], calls)
		if car:
			_mine.append(car)
			return
