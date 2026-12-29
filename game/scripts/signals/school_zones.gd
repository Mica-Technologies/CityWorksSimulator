class_name SchoolZones
extends Node3D
## The school zones of a map, as world.json has them (tools/world/schools.mjs): which stretches of which streets are slower
## while children come and go, and the beacon at each end that says when. A map without any has nothing here.

var zones: Array = []
var posts: Array[Node3D] = []            # one for each beacon, in the order of the zones and their ways


func setup(net: Dictionary) -> void:
	zones = net.get("schools", [])
	for z: Dictionary in zones:
		for w: Dictionary in z.ways:
			if w.has("beacon"):
				_beacon(z, w.beacon)
				Boot.breathe()


func _beacon(z: Dictionary, b: Dictionary) -> void:
	var post := Node3D.new()
	post.transform = Transform3D(Basis.looking_at(Vector3(b.f[0], 0, b.f[1]), Vector3.UP), Vector3(b.p[0], b.p[1], b.p[2]))
	add_child(post)
	var heads := []
	for h: Array in b.heads:
		heads.append(Vector2(h[0], h[1]))
	# Yellow housings where the zone goes by the beacons, black over the set of signs of the west.
	SolarKit.build(post, {"heads": heads, "south": post.basis.inverse() * Vector3(0, 0, 1), "body": "yellow" if z.kind == "flash" else "black"})
	posts.append(post)
