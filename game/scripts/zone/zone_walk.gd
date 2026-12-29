class_name ZoneWalk
extends RefCounted
## Where a sidewalk that is to be closed really lies, and where the sign at each of its corners can stand. The class of a
## street says how wide it is in the middle of a block, but near a signal it swings out for a turn lane. The map's own curb
## counts, and the sign keeps clear of the ramps, of what is walked on, and of whatever stands there already.

const LAST := 5.5                    # how far from the corner the sign may go for a free place; `ZonePlan.CORNER` is the most


## Whether a street has a sidewalk on this side: a street of houses out of town has one on its right only.
static func there(e: Dictionary, side: float) -> bool:
	return e.d != "rural" and not (e.cls == "local" and e.d == "suburb" and side < 0.0)


## Whether the map says where the curb of this street is. One of houses is the same all along.
static func known(rules: CurbRules, i: int, e: Dictionary) -> bool:
	return e.cls == "local" or rules.curbs.has(Vector2i(i, 0)) and rules.curbs.has(Vector2i(i, 1))


static func kerb(rules: CurbRules, i: int, e: Dictionary, side: float, s: float) -> float:
	var k := Vector2i(i, 0 if side > 0.0 else 1)
	return rules.curb(k, clampf(s, 0.0, float(e.len))).x if rules.curbs.has(k) else ZonePlan.kerb_of(e.cls, false)


## Gives a closure the curb as it is here: `gates_x` is the middle of the walk at each end of the work, `kerbs` the curb at
## each corner, and `corners` where the signs go, [u, x]; it is
## `tight` where one of them finds no free place. `things` is called with a place and gives what stands about it, as
## [[where, half its width]].
static func fit(g: Dictionary, net: Dictionary, rules: CurbRules, i: int, side: float, s: float, ends: Array, things := Callable()) -> Dictionary:
	var e: Dictionary = net.edges[i]
	var off := float(g.walk) - float(g.kerb)
	g.gates_x = [0.0, float(g.long)].map(func(u: float) -> float: return kerb(rules, i, e, side, s + side * u) + off)
	g.kerbs = []
	g.corners = []
	g.tight = false
	for k in 2:
		var way := 1.0 if k == 0 else -1.0
		var best := []
		var least := INF
		var d := ZonePlan.RAMP + ZonePlan.FOOT.y + 0.4
		while d <= LAST:
			var u: float = ends[k] + way * d
			# The wider of its two sides, where the curb is on its way back in.
			var x := maxf(kerb(rules, i, e, side, s + side * (u - 0.4)), kerb(rules, i, e, side, s + side * (u + 0.4)))
			var at := ZonePlan.beside(g, x)
			var hit := _in_the_way(e, side, s + side * u, side * at, things)
			if hit < least:
				least = hit
				best = [u, at, x]
			if hit <= 0.0:
				break
			d += 0.25
		g.tight = g.tight or least > 0.0
		g.corners.append([best[0], best[1]])
		g.kerbs.append(best[2])
	return g


## How far into something the feet of a sign would reach here, in metres; 0 where it is free.
static func _in_the_way(e: Dictionary, side: float, s: float, x: float, things: Callable) -> float:
	var out := 0.0
	var l: Array = e.get("drives", [])
	for q in l.size() / 3:
		if float(l[q * 3]) == side:
			out = maxf(out, float(l[q * 3 + 2]) + 1.1 + ZonePlan.FOOT.y - absf(float(l[q * 3 + 1]) - s))
	if things.is_valid():
		var p: Array = TrashRoute.on(e, s)
		var r := Vector2(-(p[1] as Vector2).y, (p[1] as Vector2).x)
		var at: Vector2 = p[0] + r * x
		for t: Array in things.call(at):
			var d: Vector2 = t[0] - at
			var clear := Vector2(maxf(0.0, absf(d.dot(r)) - ZonePlan.FOOT.x), maxf(0.0, absf(d.dot(p[1])) - ZonePlan.FOOT.y)).length()
			out = maxf(out, float(t[1]) - clear)
	return out


## What stands around a place: poles, signs, trees and the like, and the poles of a signal.
static func standing(at: Vector2, world: Node3D) -> Array:
	var out := TrashRoute.standing(world, at, 3.0)
	for n: Dictionary in world.net.signals:
		if absf(float(n.p[0]) - at.x) < 45.0 and absf(float(n.p[2]) - at.y) < 45.0:
			for q: Dictionary in n.poles:
				out.append([Vector2(q.p[0], q.p[2]), 0.25])
	return out
