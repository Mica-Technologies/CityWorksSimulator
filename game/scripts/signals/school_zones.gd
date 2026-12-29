class_name SchoolZones
extends Node3D
## The school zones of a map, as world.json has them (tools/world/schools.mjs): which stretches of which streets are slower
## while children come and go, and the beacon at each end that says when. A map without any has nothing here.
##
## The beacons go by `SchoolDays`. Traffic goes by the beacons, by what drivers see of them: `on` of each way says it.

## One way through a zone, from the post where it begins.
class Way:
	var zone: Dictionary
	var dir := 0                      # its place in the zone's `ways`
	var post: SolarPost
	var speed := 9.0                  # meters a second, while it flashes
	var run: Array                    # the streets it takes: {e, dir, s: [from, to]}
	var on := false

var signals: Signals
var zones: Array = []
var ways: Array[Way] = []
var day := 0                          # from the first Monday on: the game says it
var on := 0                           # how many ways are slow now
var _net: Dictionary
var _second := -1
var _was := -1.0


func setup(net: Dictionary, s: Signals) -> void:
	signals = s
	_net = net
	zones = net.get("schools", [])
	for z: Dictionary in zones:
		for k: int in z.ways.size():
			var w := Way.new()
			w.zone = z
			w.dir = k
			w.run = z.ways[k].run
			w.speed = float(z.mph) * 0.44704
			w.post = _beacon(z, k)
			ways.append(w)
			Boot.breathe()
	set_process(not ways.is_empty())
	refresh()


func _beacon(z: Dictionary, k: int) -> SolarPost:
	var b: Dictionary = z.ways[k].beacon
	var post := SolarPost.new()
	post.transform = Transform3D(Basis.looking_at(Vector3(b.f[0], 0, b.f[1]), Vector3.UP), Vector3(b.p[0], b.p[1], b.p[2]))
	add_child(post)
	var heads := []
	for h: Array in b.heads:
		heads.append(Vector2(h[0], h[1]))
	# Yellow housings where the zone goes by the beacons, black over the set of signs of the west.
	post.setup({"heads": heads, "south": post.basis.inverse() * Vector3(0, 0, 1), "body": "yellow" if z.kind == "flash" else "black", "lamps": hash(z.id)})
	return post


## For the traffic, before it lays out its lanes: {edge * 2 + which way: [[from, to along the street, Way], …]}.
func stretches() -> Dictionary:
	var out := {}
	for w in ways:
		for q: Dictionary in w.run:
			var k := int(q.e) * 2 + int(q.dir)
			if not out.has(k):
				out[k] = []
			out[k].append([float(q.s[0]), float(q.s[1]), w])
	return out


func _process(_delta: float) -> void:
	var c := signals.clock
	if c == _was:
		return
	_was = c
	if int(c) != _second:
		refresh()
	elif on > 0:
		for w in ways:
			if w.on:
				w.post.show_(c)


## Looks at the clock and the day at once.
func refresh() -> void:
	var c := signals.clock
	_second = int(c)
	on = 0
	for w in ways:
		w.post.wanted = SchoolDays.rush(w.zone.id, day, c / 60.0) != 0
		w.post.show_(c)
		w.on = w.post.flashing
		if w.on:
			on += 1


## A school near here to which children go now, or from which they come: [zone, 1 to school or -1 home]. Empty: none.
func rush(at: Vector3, far: float) -> Array:
	for z: Dictionary in zones:
		if not z.has("node"):
			continue
		var p: Array = _node(z).p
		if absf(p[0] - at.x) > far or absf(p[-1] - at.z) > far:
			continue
		var way := SchoolDays.rush(z.id, day, signals.clock / 60.0)
		if way != 0:
			return [z, way]
	return []


func _node(z: Dictionary) -> Dictionary:
	return _net.nodes[int(z.node)]
