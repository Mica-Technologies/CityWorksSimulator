extends RefCounted
## A fire station: the rigs in their bays under the hoses that take their exhaust, gear, tools and air bottles
## along the walls.


func fit(s: Stage) -> void:
	var n := BaseDress.station(s.place)
	var ours := Maps.yours("Engine")
	rigs(s, s.place.map.rigs, [Maps.number(ours, n) if Maps.home_of(ours) == s.place.id else n, str(int(n) + 7)], n)
	if not await s.breathe():
		return
	_bay(s)
	if not await s.breathe():
		return
	_outside(s)


## Engines and the ladder where the plan puts them, each with what hangs over it.
static func rigs(s: Stage, list: Array, engines: Array, ladder: String) -> void:
	var e := 0
	for r: Dictionary in list:
		var big: bool = r.kind == "ladder"
		var name := ("ladder_truck:" + ladder) if big else ("engine:" + str(engines[e % engines.size()]))
		if not big:
			e += 1
		var size := Vector3(2.5, 3.5, 12.9) if big else Vector3(2.5, 3.1, 10.5)
		var node := s.unit(name, r.at[0], r.at[1], r.get("yaw", 180.0), size)
		s.rigs.append({"node": node, "kind": r.kind, "x": r.at[0], "z": r.at[1], "out": false, "home": node.transform, "player": r.get("player", false)})
		s.zone("shop", true, 95.0)
		s.stamp("exhaust:13:5.25:6.5", r.at[0] - 1.05, r.at[1] - 1.5)
		s.stamp("cord_reel:5.0:6.5", r.at[0] + 1.5, r.at[1] + 1.6, 0.0)
		s.stamp("drain:14", r.at[0], r.at[1] + 0.4)
		s.stamp("bunkers:2", r.at[0] + 1.62, r.at[1] + 2.0, 90.0)
		s.stamp("bunkers:1", r.at[0] - 1.62, r.at[1] + 2.4, -90.0)


func _bay(s: Stage) -> void:
	s.zone("shop", true, 95.0)
	for x: float in [23.0, 29.0, 35.0]:
		s.stamp("bay_lines:4.4:22", x, 18.6)
	# East wall: more gear, between the doors. The sprinkler riser is north of it.
	for q: Array in [[15.8, 5.0]]:
		s.put(37.56, q[0], 90.0)
		s.k.model("turnout_rack", Vector3(q[1], 2.0, 0.55))
		s.block(37.56, q[0], 90.0, Vector3(q[1], 2.0, 0.55))
	# West wall: tools and hose over the racks, the flag.
	s.stamp("tool_wall:1.8", 20.16, 14.9, -90.0, 1.35)
	s.stamp("flag:1.9", 20.15, 18.0, -90.0, 3.6)
	s.stand("bottles:1.7", 20.45, 14.9, -90.0, Vector3(1.7, 1.25, 0.42))
	# North wall, clear of the back door.
	s.stamp("hose_hang:9:3.4", 30.7, 7.15, 0.0)
	s.stamp("fan", 21.5, 6.75, 150.0)
	s.block(21.5, 6.75, 0.0, Vector3(0.75, 1.0, 0.7))
	for i in 6:
		s.stamp("pail:%s" % ["pvc_white", "safety"][i % 2], 27.35 + (i % 3) * 0.33, 6.42 + (i / 3) * 0.33)
	s.solid(27.2, 6.2, 28.2, 6.95, 0.8)
	for q: Array in [[26.0, 29.55], [26.45, 29.55]]:
		s.stand("cones:7", q[0], q[1], 10.0, Vector3(0.38, 1.0, 0.38))


func _outside(s: Stage) -> void:
	s.zone("yard", false, 260.0)
	for x: float in [20.45, 25.75, 26.25, 31.75, 32.25, 37.55]:
		s.stand("bollard:yard_red", x, 30.55, 0.0, Vector3(0.2, 1.05, 0.2))
	s.put(14.6, 34.6)
	s.k.model("flagpole", Vector3(0.8, 9.0, 0.8))
	s.block(14.6, 34.6, 0.0, Vector3(0.7, 3.0, 0.7))
	for x: float in [23.0, 29.0, 35.0]:
		s.lamp(x, 30.0, 5.05, 180.0)
	s.lamp(9.5, 30.0, 3.75, 180.0)
	s.lamp(29.0, 6.0, 3.6, 0.0)
	s.stand("vehicle:suv:#a01216", 43.4, 34.2, 180.0, Vector3(1.9, 1.6, 4.7))
