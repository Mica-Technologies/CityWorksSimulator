extends Node3D
## The jackhammer and the impact wrench: how they start and stop, that what is broken stays broken, that the others see it, and
## what is told about them is looked over first.
##   godot --headless --path game res://scenes/power_tool_test.tscn -- --test
## With a window it makes pictures of both, in .tmp/a as tool_<name>.jpg.

var fails := 0
var checks := 0
var p: Player


func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		print("  FAIL ", what)


func _ready() -> void:
	Mats.setup()
	_studio()
	p = Player.new()
	add_child(p)
	p.set_physics_process(false)
	p.set_process(false)
	await get_tree().process_frame
	await _jackhammer()
	await _impact()
	_told()
	await _others()
	print("power_tool %s: %d checks, %d failed" % ["FAILED" if fails else "ok", checks, fails])
	get_tree().quit(1 if fails else 0)


func _studio() -> void:
	if DisplayServer.get_name() == "headless":
		return
	get_window().size = Vector2i(1280, 720)
	var sky := SkyDome.new()
	add_child(sky)
	sky.hour = 15.0
	sky.settle()
	var g := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(80, 80)
	g.mesh = pm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.16, 0.16, 0.165)
	m.roughness = 0.93
	g.material_override = m
	add_child(g)


func _use(at: Vector3, size: Vector3, hold: float) -> Usable:
	var u := Usable.make(self, at, size, "Work")
	u.hold = hold
	u.second_hint = "Work"
	return u


## Some steps with the key down or up, as the player's own loop does them.
func _run(u: Usable, seconds: float, down: bool) -> void:
	p.target = u
	for i in int(seconds * 60.0):
		PowerTool.take(p)
		p.power.set_process(false)       # step by step here
		p.power._new = p.power._new and i == 0
		if down:
			if p.held <= 0.0 and u.info.has("done"):
				p.held = float(u.info.done) * u.hold
			p.held += 1.0 / 60.0
		else:
			p.held = 0.0
		p.cam.position = Vector3(0, Player.EYE, 0)
		p.power._process(1.0 / 60.0)
		if i % 6 == 0:
			await get_tree().process_frame


func _pic(name_: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	# A window behind others may never be drawn unless it is asked for.
	for i in 14:
		await get_tree().process_frame
		if not DisplayServer.window_can_draw():
			RenderingServer.force_draw()
	RenderingServer.force_draw()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://../.tmp/a"))
	get_viewport().get_texture().get_image().save_jpg("res://../.tmp/a/tool_%s.jpg" % name_, 0.92)


func _look(at: Vector3, from: Vector3) -> void:
	p.global_position = from
	var d := at - (from + Vector3(0, Player.EYE, 0))
	p.face(atan2(-d.x, -d.z), atan2(d.y, Vector2(d.x, d.z).length()))


func _jackhammer() -> void:
	for q: Array in [["asphalt", BreakUp.make(Vector2(0.76, 1.06))], ["concrete", BreakUp.make(Vector2(0.55, 0.55), "concrete", true)]]:
		var b: BreakUp = q[1]
		b.position.y = 0.012
		add_child(b)
		var u := _use(Vector3(0, 0.1, 0), Vector3(1.6, 0.35, 2.2), 10.0)
		var kept := []
		PowerTool.give(u, "jackhammer", {"body": b, "when": func() -> bool: return true, "keep": func(k: float) -> void: kept.append(k)})
		_look(Vector3(0, 0, 0.2), Vector3(0, 0, 1.75))
		await _run(u, 0.5, false)
		var t := p.power
		check(t.visible and t.kind == "jackhammer" and not t.on and not t._noise.playing, "%s: it is in hand, and silent" % q[0])
		await _pic(q[0] + "_ready")
		await _run(u, 4.0, true)
		check(t.on and t._noise.playing and t._noise.volume_db > -0.5 and t._chips.emitting, "%s: it runs" % q[0])
		check(absf(b.broken - 0.4) < 0.01, "%s: as much is broken as they held it: %.2f" % [q[0], b.broken])
		check(t.global_position.distance_to(b.place(b.broken)) < 1.3, "%s: the chisel is near what breaks, %.2f m" % [q[0], t.global_position.distance_to(b.place(b.broken))])
		var far := (t.global_position - p.global_position) * Vector3(1, 0, 1)
		check(far.length() > 0.38 and far.length() < 2.3, "%s: an arm's length off: %.2f m" % [q[0], far.length()])
		await _pic(q[0] + "_run")
		await _run(u, 0.3, false)
		check(not t.on and not t._noise.playing and not t._chips.emitting and kept.size() == 1 and absf(kept[0] - 0.4) < 0.01, "%s: it stops with the key, and what is broken is kept: %s" % [q[0], kept])
		await _run(u, 1.0, true)
		check(absf(b.broken - 0.5) < 0.01, "%s: it goes on where it was: %.2f" % [q[0], b.broken])
		await _run(u, 4.6, true)
		await _pic(q[0] + "_done")
		p.target = null
		p.held = 0.0
		t.set_process(true)
		for i in 110:
			t._process(1.0 / 60.0)
		check(not t.visible and not t.is_processing() and not t._noise.playing, "%s: put away, it costs nothing" % q[0])
		b.free()
		u.free()


func _impact() -> void:
	var nuts := [Vector3(0.23, -0.38, 0.23), Vector3(-0.23, -0.38, -0.23), Vector3(0.23, -0.38, -0.23), Vector3(-0.23, -0.38, 0.23)]
	var kit := {}
	Hardware.box(kit, "galv", Transform3D(Basis(), Vector3(0, 0.10, 0)), Vector3(0.31, 0.022, 0.31))
	Hardware.tube(kit, "galv", [Vector3(0, 0.1, 0), Vector3(0, 4, 0)], [0.19, 0.17], 18)
	MastView._bolts(kit, 0.0, false)
	var base := MeshInstance3D.new()
	base.mesh = Hardware.commit(kit)
	add_child(base)
	var u := _use(Vector3(0, 0.55, 0), Vector3(0.95, 1.1, 0.95), 6.0)
	PowerTool.give(u, "impact", {"nuts": nuts, "way": Vector3.UP})
	_look(Vector3(0, 0.25, 0.2), Vector3(0.35, 0, 1.25))
	await _run(u, 0.4, false)
	var t := p.power
	check(t.visible and t.kind == "impact" and not t.on, "the wrench is in hand")
	await _pic("impact_ready")
	var been := {}
	for k in 4:
		await _run(u, 0.6, true)
		for i in 4:
			if t.global_position.distance_to(u.to_global(nuts[i])) < 0.03:
				been[i] = true
		if k == 0:
			check(t._noise.playing, "it hammers")
			await _pic("impact_run")
		await _run(u, 0.9, true)
	check(been.size() == 4, "it goes from nut to nut: %s" % been)
	u.free()
	base.free()
	# On a wheel, sideways.
	u = _use(Vector3(0, 0.34, 0), Vector3(0.18, 0.66, 0.66), 3.5)
	PowerTool.give(u, "impact", {"nuts": [Vector3(0.1, 0.05, 0), Vector3(0.1, -0.05, 0)], "way": Vector3.RIGHT, "when": func() -> bool: return true})
	_look(Vector3(0, 0.34, 0), Vector3(1.3, 0, 0.1))
	await _run(u, 0.8, true)
	check((-t.global_basis.z).dot(Vector3.LEFT) > 0.99, "it looks at the nuts of a wheel")
	await _pic("impact_wheel")
	p.target = null
	u.free()
	for i in 110:
		t._process(1.0 / 60.0)


func _told() -> void:
	check(PowerTool.fits([]) and PowerTool.fits(["impact", Vector3(1, 2, 3), Vector3.UP, true, 0.5]), "what is so is taken")
	for d: Variant in [null, 3, ["impact"], ["axe", Vector3.ZERO, Vector3.UP, true, 0.0], ["impact", Vector3(NAN, 0, 0), Vector3.UP, true, 0.0], ["impact", Vector3.ZERO, Vector3(0, 9, 0), true, 0.0], ["impact", Vector3.ZERO, Vector3.UP, 1, 0.0], ["impact", Vector3.ZERO, Vector3.UP, true, NAN], ["impact", Vector3.ZERO, Vector3.UP, true, 3.0]]:
		check(not PowerTool.fits(d), "%s is not" % [d])
	check(p.power.told().is_empty(), "nothing in hand, nothing to tell")
	for k: String in ["jackhammer", "impact"]:
		var n := PowerTool.shape(k).get_faces().size() / 3
		print("  %s: %d triangles, %d draws" % [k, n, PowerTool.shape(k).get_surface_count()])
		check(n < 14000, "%s is not heavy" % k)


func _others() -> void:
	var b := BreakUp.make(Vector2(0.55, 0.55), "concrete", true)
	add_child(b)
	print("  what breaks: %d triangles" % [b.mesh.get_faces().size() / 3])
	var h := Human.make(4, "technician")
	add_child(h)
	h.position = Vector3(0, 0, 0.9)
	h.rotation.y = 0.0
	var t := PowerTool.new()
	add_child(t)
	p.cam.current = false
	var cam := Camera3D.new()
	add_child(cam)
	cam.current = true
	cam.fov = 45.0
	for q: Array in [["jackhammer", Vector3(0, 0, 0.35), Vector3(0, 0.1, 1).normalized(), Vector3(2.0, 1.5, -1.6)], ["impact", Vector3(0.0, 0.9, 0.38), Vector3(0, 0, 1), Vector3(1.8, 1.5, -1.4)]]:
		cam.look_at_from_position(q[3], Vector3(0, 0.95, 0.6))
		for i in 60:
			h.stand(1.0 / 60.0)
			t.follow([q[0], q[1], q[2], true, 0.5], h, 1.0 / 60.0)
			if i % 6 == 0:
				await get_tree().process_frame
		check(t.visible and t.on and t.kind == q[0], "another player's %s runs" % q[0])
		var there := h.skel.global_transform
		for side in 2:
			var hand: Vector3 = there * h.skel.get_bone_global_pose([Human.FORE_L, Human.FORE_R][side]) * Vector3(0, -0.335, 0)
			var grip: Vector3 = t.global_transform * (PowerTool.GRIPS[q[0]][1 - side] as Vector3)
			check(hand.distance_to(grip) < 0.12, "%s: hand %d is on it, %.2f m" % [q[0], side, hand.distance_to(grip)])
		await _pic("mate_" + q[0])
	check(absf(b.broken - 0.5) < 0.01, "and what they break is seen in pieces: %.2f" % b.broken)
	t.follow([], h, 0.2)
	check(not t.visible and not t.on, "and it is gone when they put it away")
