class_name ConesPlay
extends RefCounted
## The bucket truck with its cones out, at a real signal with the city round it: beside the curb, in the lane, in the middle of the
## junction and past it, and with the bucket up at a signal head over the road. Each from above and from the seat of somebody who drives up to it. The setting out is what the player
## does, and after it the cars drive on for a little.
##   --auto=cones            --at=<name of a corner> for another signal

const CORNER := {"merrimack": "Union Street at North River Road", "mesaquieta": "Acequia Road at Pedernal Avenue"}

var t: Node
var game: Game
var cam := Camera3D.new()


func _init(test: Node) -> void:
	t = test
	game = t.game


func call_() -> void:
	var name_: String = GameState.args.get("at", CORNER.get(GameState.map_id, ""))
	var found := game.signals.sites.filter(func(q: SignalSite) -> bool: return str(q.d.name) == name_)
	t.ok(not found.is_empty(), "there is a signal at %s" % name_)
	if found.is_empty():
		return
	var s: SignalSite = found[0]
	var a: Dictionary = s.approaches[0]
	var h := Vector3(a.heading[0], 0, a.heading[1]).normalized()
	var r := Vector3(-h.z, 0, h.x)
	var line := Vector3(a.stop[0], a.stop[1], a.stop[2])
	var hi: float = a.lanes.map(func(l: Dictionary) -> float: return l.o).max()
	var node: Array = game.main.world.net.nodes[int(s.d.node)].p
	var mid := Vector3(node[0], node[1], node[2])
	await game._travel("the signal", line, false, func() -> Array: return [line + r * (hi + 1.4) - h * 13.0, h])
	await t.frames(30)
	game.crashes.by_chance = false
	game.main.add_child(cam)
	game.hud.visible = false
	game.signals.clock = 13.0 * 3600.0
	var on := (mid - line).dot(h)
	var v := game.truck
	var up := _over_the_road(s, h)
	for q: Array in [["curb", line + r * (hi + 1.4) - h * 13.0], ["lane", line + r * hi - h * 11.0], ["middle", mid + r * 0.8], ["past", line + r * (hi + 1.4) + h * (on * 2.0 + 14.0)]] + ([] if up.is_empty() else [["up", up[0], up[2]]]):
		v.set_cones(false)
		v.put(q[1], q[2] if q.size() > 2 else h)
		game.player.global_position = v.to_global(Vector3(3.4, 0.4, 3.0))
		await t.frames(20)
		var t0 := Time.get_ticks_usec()
		v.set_cones(true)
		if q[0] == "up":
			t0 = Time.get_ticks_usec()
			v.raise(up[1], -h, s)
		var took := (Time.get_ticks_usec() - t0) / 1000.0
		var z := v._cones as BucketZone
		# The last ones wait until nobody has to drive over the place, and somebody may stand there at a red light.
		for i in 12:
			await t.get_tree().create_timer(10.0).timeout
			if z._waiting.is_empty() and i > 0:
				break
		t.ok(z != null and not z.cones.is_empty() and z._waiting.size() == 0, "%s: the cones are out, %d of them, laid in %.0f ms, as \"%s\"" % [q[0], z.cones.size(), took, " ".join(z.how.keys())])
		print("  %s: %d cones, laid in %.0f ms, %s" % [q[0], z.cones.size(), took, " ".join(z.how.keys())])
		if q[0] == "up":
			t.ok(z.keeps_clear(game.player.perch.at) and not z._below, "nobody drives under the bucket")
		cam.current = true
		cam.fov = 50.0
		cam.look_at_from_position(v.global_position + Vector3(0, 52, 0) - h * 8.0, v.global_position - h * 4.0, h)
		await t.pic("cones_%s_above" % q[0])
		cam.fov = 62.0
		for far: float in [55.0, 24.0]:
			var id := int(a.lanes[-1].id)
			var l: Traffic.Lane = game.main.traffic.lane(id)
			var at: Array = Traffic.along(l.pts, l.cum, clampf(FlagZone.along(l, v.global_position) - far, 0.0, l.length)) if q[0] not in ["past", "up"] else [line + r * hi, h]
			var f := Vector3(at[1].x, 0, at[1].z).normalized()
			cam.look_at_from_position(at[0] + Vector3(0, 1.25, 0) + Vector3(f.z, 0, -f.x) * 0.35, at[0] + f * 30.0 + Vector3(0, 0.6, 0))
			await t.pic("cones_%s_seat_%d" % [q[0], far])
		if q[0] == "up":
			v.lower()
	v.set_cones(false)
	var tr: Traffic = game.main.traffic
	t.ok(tr.laid.is_empty() and tr.closed.is_empty() and tr.walks.is_empty(), "picked up, the streets are as they were")
	game.hud.visible = true
	cam.queue_free()
	game.player.cam.current = true


## A head on an arm over the road for those who drive the way `h`, and the curb past it from where the boom reaches it:
## [the place, the head, the way the truck stands].
func _over_the_road(s: SignalSite, h: Vector3) -> Array:
	var tr: Traffic = game.main.traffic
	var best := 12.0
	var out := []
	for q: Dictionary in s.d.heads:
		if q.mount in ["span", "post"] or not q.has("u") or Vector3(q.h[0], 0, q.h[1]).dot(h) < 0.7:
			continue
		var p: Dictionary = s.d.poles[int(q.pole)]
		var a: Dictionary = p.arms[int(q.arm)]
		var at := Vector3(p.p[0], p.p[1] + a.y, p.p[2]) + Vector3(a.dir[0], 0, a.dir[1]) * float(q.u) - h * 0.3
		for k: Array in tr._near:
			var l := tr.lane(k[0])
			if l.right >= 0 or tr.net.lanes[l.id].turn:
				continue
			for i in range(6, int(l.length) - 6, 2):
				var on: Array = Traffic.along(l.pts, l.cum, i)
				var f := Vector3(on[1].x, 0, on[1].z).normalized()
				var spot: Vector3 = on[0] + Vector3(-f.z, 0, f.x) * 1.4
				var far := Vector2(spot.x - at.x, spot.z - at.z).length()
				if far < best and absf(spot.y - p.p[1]) < 4.0:
					best = far
					out = [spot, at, f]
	return out
