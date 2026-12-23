class_name TowZone
extends WorkZone
## The warning a tow truck sets out behind itself: three triangles up the road and four cones that slant across the lane.


static func lay(parent: Node3D, world_: Node3D, traffic_: Traffic, e: Dictionary, side_: float, a: float, b: float, wide := false, across := NAN) -> TowZone:
	var z := TowZone.new()
	z.world = world_
	z.traffic = traffic_
	z.edge = e
	z.side = side_
	z.many = wide
	z.middle = across
	z.from = minf(a, b) if side_ > 0.0 else maxf(a, b)
	z.to = maxf(a, b) if side_ > 0.0 else minf(a, b)
	parent.add_child(z)
	z._plan()
	return z


func _plan() -> void:
	var d := side
	kerb = WorkZone.find_kerb(world, edge, clampf((from + to) / 2.0, 3.0, float(edge.len) - 3.0), side)
	if is_nan(middle):
		middle = maxf(0.4, kerb - 2.6) if not many else kerb - 3.9
	var x := side * lerpf(middle, kerb, 0.5)
	for back: float in [6.0, 18.0, 34.0]:
		_mark("triangle", clampf(from - d * back, 4.0, float(edge.len) - 4.0), x, d)
	for i in 4:
		var k := i / 3.0
		_mark("cone", from - d * lerpf(9.0, 0.5, k), side * lerpf(kerb - 0.45, middle, k), d)


func _thing(kind: String) -> Node3D:
	if kind != "triangle":
		return super(kind)
	var n := MeshInstance3D.new()
	n.mesh = TowModels.tool("triangle")
	n.set_instance_shader_parameter("dirt", 0.1)
	return n


func _called(kind: String) -> String:
	return "warning triangle" if kind == "triangle" else super(kind)
