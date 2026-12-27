class_name Whereabouts
extends RefCounted
## Where somebody is, the way they would tell it on the phone: a junction, the address of the nearest house, or the street
## and the one that crosses it. It asks only what is in memory already, and thinks again once they have moved a few steps.

const CORNER := 32.0                 # metres from the middle of a junction at which they are at it
const HOUSE := 45.0                  # and from a house at which its address will do
const BESIDE := 60.0                 # farther from the street than this they are off it
const REACH := 260.0                 # the streets that are looked at one by one,
const STEP := 120.0                  # until they have come this far
const MOVED := 5.0
const LATER := 3.0                   # seconds after which it is asked again anyhow: houses load as they come near

var game: Game
var text := ""
var _near: Array[int] = []
var _middle := Vector2.INF
var _at := Vector2.INF
var _age := 0.0


func _init(g: Game) -> void:
	game = g


func tick(at: Vector3, seconds: float) -> void:
	var me := Vector2(at.x, at.z)
	_age += seconds
	if me.distance_to(_at) < MOVED and _age < LATER:
		return
	_at = me
	_age = 0.0
	text = say(me)


func say(me: Vector2) -> String:
	var net: Dictionary = game.main.world.net
	if me.distance_to(_middle) > STEP:
		_middle = me
		_near.clear()
		for i: int in net.edges.size():
			var e: Dictionary = net.edges[i]
			if e.cls != "ramp" and str(e.name) != "" and me.distance_to(Vector2(e.pts[0], e.pts[1])) < REACH + float(e.len):
				_near.append(i)
	var mine := _street(net, me)
	if mine.is_empty():
		return ""
	var e: Dictionary = net.edges[mine[0]]
	var off := absf(mine[2])
	if off < BESIDE:
		for n: int in [int(e.a), int(e.b)]:
			if _node(net, n).distance_to(me) < CORNER:
				var other := _crosses(net, n, e.name)
				if other != "":
					return "%s at %s" % [e.name, other]
	var house := _house(net, me)
	if house != "":
		return "Near " + house
	var cross := _next(net, mine[0], me)
	return ("%s" if off < BESIDE else "Off %s") % e.name + (", near " + cross if cross != "" else "")


## The nearest of the streets close by: [edge, metres along it, how far beside it], or [].
func _street(net: Dictionary, p: Vector2) -> Array:
	var best := []
	var least := INF
	for i in _near:
		var e: Dictionary = net.edges[i]
		if p.distance_to(Vector2(e.pts[0], e.pts[1])) - float(e.len) - 5.0 > least:
			continue
		var q := TrashRoute.beside(e, p)
		if absf(q[1]) < least:
			least = absf(q[1])
			best = [i, q[0], q[1]]
	return best


static func _node(net: Dictionary, n: int) -> Vector2:
	var p: Array = net.nodes[n].p
	return Vector2(p[0], p[2])


## Another street that meets at a junction, or "".
func _crosses(net: Dictionary, n: int, street: String) -> String:
	for i in _near:
		var e: Dictionary = net.edges[i]
		if (int(e.a) == n or int(e.b) == n) and e.name != street:
			return e.name
	return ""


## The nearest street that crosses this one, along it either way.
func _next(net: Dictionary, edge: int, me: Vector2) -> String:
	var street: String = net.edges[edge].name
	var best := ""
	var least := INF
	for i in _near:
		var e: Dictionary = net.edges[i]
		if e.name != street:
			continue
		for n: int in [int(e.a), int(e.b)]:
			var d := _node(net, n).distance_to(me)
			if d < least:
				var other := _crosses(net, n, street)
				if other != "":
					least = d
					best = other
	return best


## The address of the building or house nearest to a place, or "".
func _house(net: Dictionary, me: Vector2) -> String:
	var at := Vector3(me.x, 0.0, me.y)
	var least := HOUSE
	var out := ""
	for p: Premises.Place in game.main.premises.places:
		var d := p.gap(at)
		if d < least:
			least = d
			out = p.d.address
	var world := game.main.world as World
	var there := Vector2.INF
	for key: Vector2i in _squares(world, at):
		var root: Variant = world._near.get(key)
		if not root is Node3D:
			continue
		for p: Vector2 in root.get_meta("homes", PackedVector2Array()):
			if p.distance_to(me) < least:
				least = p.distance_to(me)
				there = p
	if there == Vector2.INF:
		return out
	var s := _street(net, there)
	return TrashRoute.address(net.edges[s[0]].name, s[0], s[1], s[2]) if absf(s[2]) < 34.0 else out


static func _squares(world: World, at: Vector3) -> Dictionary:
	var out := {}
	for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		out[world.key_at(at + Vector3(q.x, 0.0, q.y) * HOUSE)] = true
	return out
