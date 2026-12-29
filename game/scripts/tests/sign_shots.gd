extends Node3D
## Pictures of every road sign on one wall, to hold beside the drawings of the manual:
##   godot --path game res://scenes/sign_shots.tscn -- [--studio=wall,far,things,shop,wreck] [--hour=22]
## They land in .tmp/a as sign_*.jpg.

var cam := Camera3D.new()
var lamp := SpotLight3D.new()


func _ready() -> void:
	get_window().size = Vector2i(1600, 900)
	var sky := SkyDome.new()
	Mats.setup()
	add_child(sky)
	sky.hour = float(GameState.args.get("hour", "16.5"))
	sky.settle()
	var g := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(300, 300)
	g.mesh = pm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.16, 0.16, 0.165)
	m.roughness = 0.93
	g.material_override = m
	add_child(g)
	cam.near = 0.03
	cam.attributes = sky.lens
	add_child(cam)
	cam.current = true
	# The headlights of whoever looks.
	Headlamps.lit(lamp)
	lamp.spot_range = 60.0
	lamp.spot_angle = 32.0
	lamp.position = Vector3(0.4, -0.5, 0)
	lamp.visible = sky.hour > 20.0
	cam.add_child(lamp)
	for part: String in String(GameState.args.get("studio", "wall,far,things,shop,wreck")).split(","):
		await call("_" + part)
	get_tree().quit()


func shoot(name_: String, from: Vector3, to: Vector3, fov := 40.0, wait := 12) -> void:
	cam.fov = fov
	cam.look_at_from_position(from, to)
	for i in wait:
		await get_tree().process_frame
	RenderingServer.force_draw()          # also while another window covers this one
	get_viewport().get_texture().get_image().save_jpg("res://../.tmp/a/sign_%s%s.jpg" % [name_, "_night" if lamp.visible else ""], 0.93)


## All faces, eight to a row and two rows to a picture. The sun stands behind whoever looks from +Z.
func _wall() -> void:
	var all: Array = SignBoard.table().faces.keys()
	var root := Node3D.new()
	add_child(root)
	for i in all.size():
		var n := SignBoard.sign_(all[i])
		n.position = Vector3((i % 8) * 1.45, 1.2 + (i / 8 % 2) * 1.5, -(i / 16) * 12.0)
		root.add_child(n)
	for k in ceili(all.size() / 16.0):
		for i in all.size():
			(root.get_child(i) as Node3D).visible = i / 16 == k
		await shoot("wall%d" % k, Vector3(5.1, 1.95, 9.6 - k * 12.0), Vector3(5.1, 1.95, -k * 12.0), 42.0)
	root.queue_free()


## One of each kind of face from two metres and from sixty.
func _far() -> void:
	var root := Node3D.new()
	add_child(root)
	var some := ["R1-1", "R2-1:35", "R4-7", "W10-2:R", "R3-17", "R6-1:R", "OM3-L", "W11-2"]
	for i in some.size():
		var n := SignBoard.sign_(some[i])
		n.position = Vector3(i * 1.3, 1.8, 0)
		root.add_child(n)
	for d: float in [2.0, 20.0, 60.0]:
		await shoot("at%d" % d, Vector3(0.6 if d < 10.0 else 4.5, 1.8, d), Vector3(0.6 if d < 10.0 else 4.5, 1.8, 0), 45.0)
	root.queue_free()


func _things() -> void:
	var root := Node3D.new()
	add_child(root)
	var on := [root]
	var put := func(n: Node3D, x: float, z: float, turned := false) -> void:
		n.position += Vector3(x, 0, z)
		if turned:
			n.rotation.y = PI
		on[0].add_child(n)
	var i := 0
	for k: String in ["ahead", "onelane", "flagger", "merge", "shiftl", "right", "shoulder", "end", "closed", "cross", "walk", "cone", "drum"]:
		put.call(ZoneModels.thing(k), (i % 6) * 1.8 if i < 11 else 10.4 + (i - 11) * 0.7, -4.0 if i < 6 else 0.0, true)
		i += 1
	var staff := ZoneModels.paddle()
	staff.position.y = 1.3
	put.call(staff, 9.6, 0.0, true)
	await shoot("zone", Vector3(5.0, 1.7, 9.5), Vector3(5.0, 1.0, -2.0), 46.0)
	root.queue_free()
	root = Node3D.new()
	on[0] = root
	add_child(root)
	i = 0
	for q: Array in [["E Concord St", 4], ["Daniel Webster Hwy", 6], ["N Commercial St", 8], ["Elm St", 12]]:
		var b := Node3D.new()
		b.position.y = 2.9 - [0.0, 0.3, 0.72, 1.3][i]
		SignArt.blade(b, q[0], q[1])
		put.call(b, 0.0, 0.0)
		i += 1
	var lit := Node3D.new()
	lit.position.y = 0.5
	SignArt.lit_plate(lit, SignArt.spec("Camelback Rd", 12))
	put.call(lit, 0.2, 0.0)
	var flag := Node3D.new()
	flag.position.y = 1.8
	StopArt.stop(flag, {"t": "Main St at Elm St", "n": 114, "r": ["1", "4", "12"]})
	put.call(flag, 1.9, 0.0)
	var out := Node3D.new()
	out.position.y = 0.9
	StopArt.covered(out)
	put.call(out, 1.9, 0.0)
	for way: String in ["L", "R", ""]:
		var d := Node3D.new()
		StopArt.detour(d, way)
		put.call(d, 4.0 + ["L", "R", ""].find(way) * 1.1, 0.0)
	var x := Node3D.new()
	x.position.y = 1.2
	SignArt.crossbuck(x)
	put.call(x, 4.6, 0.3)
	var closed := Node3D.new()
	closed.add_child(StormModels.closed_sign())
	put.call(closed, 6.6, 0.0, true)
	var p := PoliceFigure.sign_()
	put.call(p, 7.8, 0.0)
	var p2 := PoliceFigure.sign_()
	put.call(p2, 8.5, 0.0, true)
	await shoot("more", Vector3(4.0, 1.6, 7.6), Vector3(4.0, 1.5, 0), 46.0)
	await shoot("more_back", Vector3(4.0, 1.6, -7.6), Vector3(4.0, 1.5, 0), 46.0)
	i = 0
	for b: Array in [["R10-3", "drop"], ["R10-3e", "slab"], ["R10-3a", "cast"], ["R10-3b", ""], ["R10-24", ""], ["R10-25", ""], ["R10-26", ""]]:
		var mi := MeshInstance3D.new()
		var mk := ButtonArt.Maker.new()
		ButtonArt._sign(mk, b[0], Vector2.ZERO, 0.0, true)
		mi.mesh = mk.done()
		mi.material_override = ButtonArt.material()
		mi.set_instance_shader_parameter("age", i / 6.0)
		mi.position = Vector3(i * 0.3, 1.5, 3.0)
		root.add_child(mi)
		i += 1
	await shoot("buttons", Vector3(0.9, 1.5, 4.4), Vector3(0.9, 1.5, 3.0), 45.0)
	root.queue_free()


## The signs in the shops, out of the kit that everything there is made of.
func _shop() -> void:
	var k := StockKit.new()
	var i := 0
	for s: String in Stock.CODES.keys() + ["speed:30", "street:Main St", "blank"]:
		k.at = Transform3D(Basis(Vector3.UP, PI), Vector3((i % 7) * 1.15, 0.6 + i / 7 * 1.15, 0))
		k.stamp(Stock.piece("sign:" + s))
		i += 1
	var mi := MeshInstance3D.new()
	mi.mesh = k.whole()
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/stock.gdshader")
	SignBoard.share(m, "signs")
	mi.material_override = m
	add_child(mi)
	await shoot("shop", Vector3(3.4, 1.2, 6.2), Vector3(3.4, 1.2, 0), 46.0)
	mi.queue_free()


func _wreck() -> void:
	var w := RoadSign.wreck()
	add_child(w)
	await shoot("wreck", Vector3(1.6, 1.7, -3.9), Vector3(0.1, 0.1, -1.8), 45.0)
	w.queue_free()
