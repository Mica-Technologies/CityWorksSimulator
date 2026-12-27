class_name Corridor
extends RefCounted
## A street with signals that work together: which signals, how far apart, which phase serves which way,
## and the arithmetic of its timing plans. "Up" is the way the list of signals runs, "down" is back.

const PERIODS := [["Morning peak", 1, 420.0], ["Midday", 2, 720.0], ["Evening peak", 3, 990.0]]
const MPS := 0.44704

var street := ""
var sites: Array[SignalSite] = []
var at := PackedFloat32Array()        # metres along the street, by signal
var speed := PackedFloat32Array()     # metres a second from each signal to the next
var up := PackedInt32Array()          # the phase that serves each way at each signal
var down := PackedInt32Array()
var path := PackedVector3Array()      # the street itself, for a drive along it
var _nodes: Array
var _edges: Array


## Every street with three signals or more in step, in lengths of up to five signals.
static func find(net: Dictionary, signals: Signals) -> Array[Corridor]:
	var legs := {}
	for i in net.edges.size():
		for n: int in [int(net.edges[i].a), int(net.edges[i].b)]:
			if not legs.has(n):
				legs[n] = []
			legs[n].append(i)
	var links := {}       # street -> node -> [[node, metres, points, speed]]
	for s in signals.sites:
		if not s.d.coordinated:
			continue
		for i: int in legs.get(int(s.d.node), []):
			var name_: String = net.edges[i].name
			var from := int(s.d.node)
			var q := _follow(net, legs, signals, from, i)
			if q.is_empty() or not _serves(s, name_) or not _serves(signals.by_node[q[0]], name_):
				continue
			if not links.has(name_):
				links[name_] = {}
			if not links[name_].has(from):
				links[name_][from] = []
			links[name_][from].append(q)
	var out: Array[Corridor] = []
	for name_: String in links:
		var by: Dictionary = links[name_]
		var done := {}
		for start: int in by:
			if done.has(start) or by[start].size() != 1:
				continue
			var chain := [[start]]
			done[start] = true
			while true:
				var on := []
				for q: Array in by.get(chain[-1][0], []):
					if not done.has(q[0]):
						on = q
						break
				if on.is_empty():
					break
				done[on[0]] = true
				chain.append(on)
			# Long streets are timed in lengths; a leftover of one or two joins the length before it.
			var n := chain.size()
			var parts := maxi(1, roundi(n / 4.5))
			for k in parts:
				var a := k * n / parts
				var b := (k + 1) * n / parts
				if b - a >= 3:
					out.append(Corridor.new(name_, chain.slice(a, b), signals, net))
	return out


static func _serves(s: SignalSite, name_: String) -> bool:
	var ways := s.approaches.filter(func(a: Dictionary) -> bool: return a.street == name_ and int(a.phase) in [2, 6])
	return s.d.coordinated and ways.size() == 2 and int(ways[0].phase) != int(ways[1].phase)


## Along a street from one signal to the next: [node, metres, points, metres a second], or nothing.
static func _follow(net: Dictionary, legs: Dictionary, signals: Signals, n: int, i: int) -> Array:
	var far := 0.0
	var secs := 0.0
	var pts := PackedVector3Array()
	var name_: String = net.edges[i].name
	for k in 24:
		var e: Dictionary = net.edges[i]
		var m: int = e.pts.size() / 2
		for j in m:
			var q := j if int(e.a) == n else m - 1 - j
			pts.append(Vector3(e.pts[q * 2], 0, e.pts[q * 2 + 1]))
		far += e.len
		secs += e.len / (e.mph * MPS)
		n = int(e.b) if int(e.a) == n else int(e.a)
		if far > 900.0:
			return []
		if signals.by_node.has(n):
			return [n, far, pts, far / secs]
		var on: Array = legs[n].filter(func(x: int) -> bool: return x != i and net.edges[x].name == name_)
		if on.size() != 1:
			return []
		i = on[0]
	return []


func _init(name_: String, chain: Array, signals: Signals, net: Dictionary) -> void:
	street = name_
	_nodes = net.nodes
	_edges = net.edges
	var x := 0.0
	for i in chain.size():
		var s: SignalSite = signals.by_node[chain[i][0]]
		if i > 0:
			x += chain[i][1]
			speed.append(chain[i][3])
			path.append_array(chain[i][2])
		sites.append(s)
		at.append(x)
	speed.append(speed[-1])
	for i in sites.size():
		var a := sites[maxi(0, i - 1)].at
		var b := sites[mini(sites.size() - 1, i + 1)].at
		for q: Dictionary in sites[i].approaches:
			if q.street == street:
				if (b.x - a.x) * q.heading[0] + (b.z - a.z) * q.heading[1] > 0.0:
					up.append(int(q.phase))
				else:
					down.append(int(q.phase))


func title() -> String:
	return "%s, %s to %s" % [street, _cross(0), _cross(sites.size() - 1)]


## The other street at a signal.
func _cross(i: int) -> String:
	for p: String in sites[i].d.name.split(" at "):
		if p != street:
			return p
	return street


func length() -> float:
	return at[-1]


## How far along the street a place is, or -1 when it is not on it.
func along(p: Vector3) -> float:
	var x := 0.0
	var best := 14.0
	var out := -1.0
	for i in path.size() - 1:
		var a := path[i]
		var b := path[i + 1]
		var c := Geometry3D.get_closest_point_to_segment(Vector3(p.x, 0, p.z), a, b)
		var d := Vector2(c.x - p.x, c.z - p.z).length()
		if d < best:
			best = d
			out = x + a.distance_to(c)
		x += a.distance_to(b)
	return out * length() / maxf(x, 1.0) if out >= 0.0 else -1.0


# ---------------------------------------------------------------- demand

## Vehicles an hour that want each phase, in one period. `known` gives last year's figures instead of today's.
func demand(i: int, period: int, known := false) -> Dictionary:
	var s := sites[i]
	var out := {}
	var rng := RandomNumberGenerator.new()
	rng.seed = s.id * 31 + period * 7 + (1 if known else 0)
	for a: Dictionary in s.approaches:
		var e: Dictionary = _edges[int(_nodes[int(s.d.node)].legs[int(a.leg)].e)]
		var share := 0.5
		if period != 1:
			# Into town in the morning, out in the evening.
			var into: float = -(s.at.x * a.heading[0] + s.at.z * a.heading[1])
			share = 0.6 if (into > 0.0) == (period == 0) else 0.4
		var v: float = e.vol * [0.085, 0.062, 0.092][period] * share
		var left: float = v * (0.12 if "L" in a.moves else 0.0)
		var old := rng.randf_range(0.68, 1.12) if known else 1.0
		var lp := int(a.leftPhase)
		if lp > 0 and a.left != "none":
			out[lp] = out.get(lp, 0.0) + left * old * (rng.randf_range(0.6, 1.3) if known else 1.0)
			v -= left
		out[int(a.phase)] = maxf(out.get(int(a.phase), 0.0), v * old)
	return out


func lanes(i: int, phase: int) -> int:
	var n := 0
	for a: Dictionary in sites[i].approaches:
		var has := 0
		for l: Dictionary in a.lanes:
			if int(l.phase) == phase:
				has += 1
		n = maxi(n, has)
	return maxi(1, n)


# ---------------------------------------------------------------- plans

## The plan as it stands in each signal: [{cycle, splits, offset}].
func current(period: int) -> Array:
	var out := []
	for s in sites:
		var p: Array = s.ctl.prog.patterns
		out.append(p[PERIODS[period][1] - 1].duplicate(true) if p.size() >= PERIODS[period][1] else {"cycle": 0.0, "splits": [0, 0, 0, 0, 0, 0, 0, 0, 0], "offset": 0.0})
	return out


## Seconds a plan gives the street's side of the barrier.
static func main_of(pl: Dictionary, prog: Dictionary) -> float:
	var best := 0.0
	for r in 2:
		var x := 0.0
		for q: int in Controller.SEQ[r]:
			if Controller.GROUP[q] == 0 and prog.in_use[q]:
				x += pl.splits[q]
		best = maxf(best, x)
	return best


## The least and most the street's side can have in a cycle: [least, most]. Empty when nothing fits.
func room(i: int, cycle: float) -> Array:
	var n := SignalSite.needs(sites[i].ctl.prog)
	return [n[1], cycle - n[2]] if n[1] + n[2] <= cycle else []


## The shortest cycle every signal can run, to the next five seconds.
func least_cycle() -> float:
	var c := 60.0
	for s in sites:
		var n := SignalSite.needs(s.ctl.prog)
		c = maxf(c, ceilf((n[1] + n[2]) / 5.0) * 5.0)
	return c


## One signal's plan for a cycle, with `share` seconds for the street and lefts sized to their traffic.
func make(i: int, cycle: float, share: float, offset: float, want := {}) -> Dictionary:
	return {"cycle": cycle, "splits": SignalSite.lay_out(sites[i].ctl.prog, cycle, share, want), "offset": fposmod(offset, cycle)}


## When a phase is green in a plan: [start, seconds] after the master clock's zero.
func window(i: int, pl: Dictionary, phase: int) -> Array:
	var p: Dictionary = sites[i].ctl.prog
	var end := {}
	var ref := 1.0e9
	var g0 := main_of(pl, p)
	for r in 2:
		var x := 0.0
		for q: int in Controller.SEQ[r]:
			if Controller.GROUP[q] == 1:
				x = maxf(x, g0)
			if p.in_use[q]:
				x += pl.splits[q]
				end[q] = x - p.yellow[q] - p.red[q]
				if q in p.coordinated:
					ref = minf(ref, end[q])
	var green: float = pl.splits[phase] - p.yellow[phase] - p.red[phase]
	return [fposmod(end.get(phase, 0.0) - ref - green + pl.offset, maxf(pl.cycle, 1.0)), maxf(green, 0.0)]


## The band each way: seconds in every cycle in which a driver who keeps to the limit meets only greens, and
## when it starts at the first signal. [seconds up, start, seconds down, start]. Nothing if the cycles differ.
func bands(plans: Array) -> Array:
	var c: float = plans[0].cycle
	for pl: Dictionary in plans:
		if absf(pl.cycle - c) > 0.1 or c < 30.0:
			return [0.0, 0.0, 0.0, 0.0]
	var n := int(c)
	var out := []
	for way in 2:
		var ok := PackedByteArray()
		ok.resize(n)
		ok.fill(1)
		var t := 0.0
		for k in sites.size():
			var i := k if way == 0 else sites.size() - 1 - k
			if k > 0:
				var j := i - 1 if way == 0 else i
				t += absf(at[i] - at[i - 1 if way == 0 else i + 1]) / speed[j]
			var w := window(i, plans[i], up[i] if way == 0 else down[i])
			for s in n:
				if fposmod(s + 0.5 + t - w[0], c) > w[1]:
					ok[s] = 0
		var best := 0
		var from := 0
		var run := 0
		for s in n * 2:
			run = run + 1 if ok[s % n] else 0
			if run > best and run <= n:
				best = run
				from = s - run + 1
		out.append(float(best))
		out.append(float(from % n))
	return out


## Offsets that make the widest bands, one signal at a time until none can be bettered. `lean` above one half
## favours the way up.
func best_offsets(plans: Array, lean := 0.5) -> Array:
	var c: float = plans[0].cycle
	var best := plans.duplicate(true)
	var top := -1.0
	for trial in 3:
		var now := plans.duplicate(true)
		for i in range(1, now.size()):
			# A start in step with the way up, the way down, or as it was.
			if trial < 2:
				now[i].offset = roundf(fposmod(now[0].offset + (at[i] / speed[0]) * (1.0 if trial == 0 else -1.0), c))
		var score := _worth(now, lean)
		for pass_ in 5:
			var was := score
			for i in range(1, now.size()):
				var keep: float = now[i].offset
				for o in range(0, int(c), 2):
					now[i].offset = float(o)
					var x := _worth(now, lean)
					if x > score + 0.001:
						score = x
						keep = float(o)
				now[i].offset = keep
			if score <= was:
				break
		if score > top:
			top = score
			best = now
	return best


func _worth(plans: Array, lean: float) -> float:
	var b := bands(plans)
	return b[0] * lean + b[2] * (1.0 - lean) + 0.8 * minf(b[0], b[2])


## The street's seconds when green is shared by how full each side's busiest lanes are.
func fair(i: int, cycle: float, vol: Dictionary) -> float:
	var p: Dictionary = sites[i].ctl.prog
	var load := [0.0, 0.0]
	var lost := [0.0, 0.0]
	for r in 2:
		for g in 2:
			var y := 0.0
			var l := 0.0
			for q: int in Controller.SEQ[r]:
				if Controller.GROUP[q] == g and p.in_use[q]:
					y += vol.get(q, 0.0) / (1750.0 * lanes(i, q)) * (0.6 if p.fya[q] else 1.0)
					l += p.yellow[q] + p.red[q]
			load[g] = maxf(load[g], y)
			lost[g] = maxf(lost[g], l)
	return lost[0] + (cycle - lost[0] - lost[1]) * load[0] / maxf(load[0] + load[1], 0.01)


## Splits by traffic, offsets by band, at a given cycle. What a good engineer would start from.
func suggest(cycle: float, vols: Array, lean := 0.5) -> Array:
	var plans := []
	for i in sites.size():
		var r := room(i, cycle)
		if r.is_empty():
			return []
		var main := roundf(clampf(fair(i, cycle, vols[i]) + cycle * 0.03, r[0], r[1]))
		plans.append(make(i, cycle, main, 0.0, vols[i]))
	return best_offsets(plans, lean)


## Cycles worth a try from a first guess: on some streets a longer one is what lets a band through.
func cycles(first: float) -> Array:
	var out := []
	for more: float in [0.0, 10.0, 20.0]:
		var c := clampf(ceilf((first + more) / 5.0) * 5.0, least_cycle(), maxf(130.0, least_cycle()))
		if c not in out:
			out.append(c)
	return out


## Makes plans worse the way years of neglect do: offsets nobody kept up, one signal left on a cycle of its
## own, and side streets that get what they were given long ago.
func spoil(plans: Array, vols: Array, rng: RandomNumberGenerator) -> void:
	var odd := rng.randi() % plans.size()
	var worst := 1.0e9
	var bad := []
	for i in plans.size():
		var cycle: float = plans[i].cycle
		if i == odd:
			cycle = maxf(cycle + 15.0, least_cycle())
		var r := room(i, cycle)
		if r.is_empty():
			continue
		var share := clampf(roundf(fair(i, cycle, vols[i]) + cycle * (0.13 if rng.randf() < 0.5 else -0.13)), r[0], r[1])
		plans[i] = make(i, cycle, share, 0.0)
	# Of a few ways the offsets could have drifted, the one that helps drivers least.
	for trial in 8:
		var off := plans.map(func(p: Dictionary) -> float: return float(rng.randi() % int(p.cycle)))
		var even := plans.duplicate(true)
		for i in even.size():
			even[i].offset = off[i]
			even[i].cycle = plans[(odd + 1) % plans.size()].cycle
		var w := _worth(even, 0.5)
		if w < worst:
			worst = w
			bad = off
	for i in plans.size():
		plans[i].offset = bad[i]
