class_name WestLook
extends RefCounted
## Pictures of the hardware of the Southwest: --auto=west_look --map=southwest_test.

var t: Node


func _init(test: Node) -> void:
	t = test


func run() -> void:
	var game: Game = t.game
	var list := game.signals.sites.filter(func(q: SignalSite) -> bool: return q.d.cabinet.bbs)
	list.sort_custom(func(a: SignalSite, b: SignalSite) -> bool: return a.d.heads.size() > b.d.heads.size())
	var s: SignalSite = list[0]
	await game.arrive(s, true)
	await t.frames(60)
	var cam := Camera3D.new()
	t.add_child(cam)
	cam.make_current()
	await _street(s, cam, "day")
	var c: Cabinet3D = game.signals.cabs[s.id]
	var f := -c.global_basis.z
	var side := c.global_basis.x
	var foot := c.global_position
	var shot := func(name: String, eye: Vector3, to: Vector3, fov: float) -> void:
		cam.fov = fov
		cam.look_at_from_position(eye, to)
		await t.pic(name)
	await shot.call("west_shut", foot + f * 3.4 + side * 1.0 + Vector3(0, 1.6, 0), foot + Vector3(0, 0.8, 0), 60.0)
	c.set_open(true, true)
	c.open_backup(true, true)
	await t.frames(20)
	await shot.call("west_open", foot + f * 2.4 + Vector3(0, 1.5, 0), foot + Vector3(0, 0.85, 0), 50.0)
	await shot.call("west_upper", foot + f * 1.25 + Vector3(0, 1.35, 0), foot + Vector3(0, 1.2, 0), 52.0)
	await shot.call("west_lower", foot + f * 1.25 + Vector3(0, 0.75, 0), foot + Vector3(0, 0.55, 0), 52.0)
	c.set_open(false, true)
	var b: Vector3 = c.uses.bbs.global_position
	await shot.call("west_battery", b + f * 1.6 + Vector3(0, 0.7, 0), b + Vector3(0, 0.25, 0), 50.0)
	c.open_backup(false, true)
	var m: Vector3 = c.uses.service.global_position
	await shot.call("west_meter", m + f * 2.0 + side * 0.4 + Vector3(0, 0.5, 0), m - Vector3(0, 0.25, 0), 50.0)
	var v: SiteView = game.signals.views[s.id]
	for k: String in v.uses:
		if k.begins_with("button:"):
			var u: Usable = v.uses[k]
			var out := -u.global_basis.z
			await shot.call("west_button", u.global_position + out * 1.3 + Vector3(0, 0.4, 0), u.global_position + Vector3(0, 0.1, 0), 45.0)
			break
	for k: String in v.uses:
		if k.begins_with("handhole:"):
			var u: Usable = v.uses[k]
			await shot.call("west_pull_box", u.global_position + u.global_basis.z * -1.6 + Vector3(0, 1.5, 0), u.global_position, 55.0)
			break
	game.signals.clock = 21.5 * 3600.0
	await t.frames(90)
	cam.make_current()
	await _street(s, cam, "night")
	cam.queue_free()


## From the driver's seat, a good way back and at the line; and the whole of it from above a corner.
func _street(s: SignalSite, cam: Camera3D, when: String) -> void:
	var a: Dictionary = s.approaches[0]
	for q: Dictionary in s.approaches:
		if q.lanes.size() > a.lanes.size():
			a = q
	var h := Vector3(a.heading[0], 0, a.heading[1])
	var r := h.cross(Vector3.UP)
	var stop := Vector3(a.stop[0], a.stop[1], a.stop[2])
	for q: Array in [["far", 45.0, 32.0, 5.6], ["line", 3.0, 58.0, 5.0]]:
		cam.fov = q[2]
		var eye: Vector3 = stop - h * q[1] + r * 5.0 + Vector3(0, 1.45, 0)
		cam.look_at_from_position(eye, Vector3(s.at.x, stop.y + q[3], s.at.z) + h * 18.0 + r * 3.0)
		await t.pic("west_%s_%s" % [q[0], when])
	cam.fov = 60.0
	cam.look_at_from_position(s.at - h * 36.0 + r * 30.0 + Vector3(0, 15.0, 0), s.at + Vector3(0, 3.0, 0))
	await t.pic("west_whole_%s" % when)
