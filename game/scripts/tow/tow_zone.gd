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
	# Where cars park along the curb, the lane begins farther out.
	var lane_ := kerb - (2.3 if edge.cls in ["main", "core", "side"] else 0.0)
	if is_nan(middle):
		middle = maxf(0.4, lane_ - 2.6) if not many else lane_ - 3.9
	var x := side * lerpf(middle, lane_, 0.5)
	var room := (from if d > 0.0 else float(edge.len) - from) - 1.0
	if room < 8.0:
		# Right behind it is the crossing: one row across the lane is all there is room for.
		_mark("triangle", from, x, d)
		_mark("cone", from, side * (lane_ - 0.45), d)
		_mark("cone", from, side * middle, d)
		return
	# All three beyond the slant of the cones, and closer together where the street begins just behind.
	var slant := minf(9.0, room - 5.0)
	for k: float in [0.0, 0.45, 1.0]:
		_mark("triangle", from - d * lerpf(minf(13.0, slant + 1.5), minf(room, 42.0), k), x, d)
	for i in 4:
		var k := i / 3.0
		_mark("cone", from - d * lerpf(slant, 0.5, k), side * lerpf(lane_ - 0.45, middle, k), d)


func _thing(kind: String) -> Node3D:
	if kind != "triangle":
		return super(kind)
	var n := MeshInstance3D.new()
	n.mesh = TowModels.tool("triangle")
	n.set_instance_shader_parameter("dirt", 0.1)
	return n


func _called(kind: String) -> String:
	return "warning triangle" if kind == "triangle" else super(kind)
