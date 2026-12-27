class_name ParkingLook
extends RefCounted
## Pictures of the parking signs, stalls and markings in the city by day: one place of each kind, from as near as an officer
## reads it and from as far as a driver does, and a block downtown with cars along both curbs.
##   --auto=parking_look
##   --only=meter,clean      some: access, meter, station, limit, clean, load, bus, corner, none, block

const KINDS := ["access", "meter", "station", "limit", "clean", "load", "bus", "corner", "none"]

var t: Node
var game: Game
var cam := Camera3D.new()
var data: Dictionary


func _init(test: Node) -> void:
	t = test
	game = t.game


func call_() -> void:
	var file: String = str(game.main.map.dir).path_join("parking.json")
	t.ok(FileAccess.file_exists(file), "the map has parking signs: build it again if not")
	if not FileAccess.file_exists(file):
		return
	data = JSON.parse_string(FileAccess.get_file_as_string(file))
	game.crashes.by_chance = false
	game.signals.clock = 13.0 * 3600.0
	game.main.add_child(cam)
	cam.fov = 48.0
	game.hud.visible = false
	for kind: String in KINDS:
		if CabsPlay._wanted(kind):
			await _kind(kind)
	if CabsPlay._wanted("block"):
		await _block()
	game.hud.visible = true
	cam.queue_free()
	game.player.cam.current = true


## The first zone of a kind that has a sign.
func _post(kind: String) -> Dictionary:
	if kind == "station":
		# The sign at the machine itself, with the hand and the coin.
		for q: Dictionary in data.posts:
			if q.hung.any(func(h: Array) -> bool: return data.faces[int(h[0])].code == "R7-20"):
				return q
		return {}
	for b: Dictionary in data.blocks:
		for z: Dictionary in b.zones:
			for r: float in z.regs:
				var q: Dictionary = data.regs[int(r)]
				if not z.posts.is_empty() and q.kind == kind and q.get("by", "post") == "post":
					return data.posts[int(z.posts[0])]
	return {}


func _there(at: Vector3) -> void:
	await game._travel("the sign", at, false, func() -> Array: return game.kerbside(at))
	await t.frames(20)
	# The truck would stand in the picture.
	game.truck.global_position += Vector3(0, -40, 0)
	game.truck.set_physics_process(false)


func _shot(name_: String, from: Vector3, to: Vector3) -> void:
	cam.look_at_from_position(from, to)
	cam.current = true
	await t.frames(20)
	await t.pic("parking_" + name_)


func _kind(kind: String) -> void:
	var q := _post(kind)
	t.ok(not q.is_empty(), "there is a sign of the kind \"%s\"" % kind)
	if q.is_empty():
		return
	var at := Vector3(q.p[0], q.p[1], q.p[2])
	var f := Vector3(q.f[0], 0, q.f[1])
	await _there(at)
	t.ok(absf(game.main.world.ground(at, -99.0) - at.y) < 0.4, "%s: the sidewalk is there under its post" % kind)
	await _shot(kind + "_near", at + f * 2.6 + Vector3.UP * 1.7, at + Vector3.UP * 2.4)
	await _shot(kind + "_far", at + f * 11.0 + Vector3.UP * 2.2, at + Vector3.UP * 1.2)


## Where the most cars stand along one street downtown, from above it and from the sidewalk.
func _block() -> void:
	var cars := {}
	for b: Dictionary in data.blocks:
		if game.main.world.net.edges[int(b.e)].d == "downtown":
			cars[int(b.e)] = cars.get(int(b.e), 0) + b.stalls.filter(func(q: Dictionary) -> bool: return q.has("car")).size()
	var best: int = cars.keys().reduce(func(p: int, q: int) -> int: return q if cars[q] > cars[p] else p)
	var e: Dictionary = game.main.world.net.edges[best]
	var p: Array = TrashRoute.on(e, float(e.len) * 0.2)
	var far: Array = TrashRoute.on(e, float(e.len) * 0.8)
	var at := Vector3(p[0].x, 0, p[0].y)
	await _there(at)
	at.y = game.main.world.ground(at)
	var to := Vector3(far[0].x, 0, far[0].y)
	to.y = game.main.world.ground(to, at.y)
	print("block: %s, %d cars at its curbs" % [e.name, cars[best]])
	await _shot("block_above", at + Vector3.UP * 9.0, to)
	await _shot("block_street", at + Vector3.UP * 1.7, to + Vector3.UP * 1.5)
	# What it costs to look down it: to be held against the same place on a map without the signs.
	var from := Time.get_ticks_usec()
	await t.frames(120)
	print("block: %.2f ms a frame, %d draws, %d primitives" % [(Time.get_ticks_usec() - from) / 120000.0, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
