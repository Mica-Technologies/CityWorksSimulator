extends RefCounted
## The paving crews: a paver and rollers, stone and millings in bunkers, tack, saws and hand tools.


func fit(s: Stage) -> void:
	var b := BaseYard.new(s)
	b.plan(40.8, 30.0, 50.0, 49.8, [19.1, 25.3, 31.5, 37.7], 6.2)
	if not await s.breathe():
		return
	s.zone("shop", true, 95.0)
	s.stand("roller", 25.3, 45.6, 180.0, Vector3(1.75, 2.6, 3.7))
	s.stand("paver", 31.5, 44.6, 180.0, Vector3(3.2, 3.1, 6.2))
	s.stamp("lutes:2.6", 23.0, 30.17, 180.0)
	s.solid(21.6, 30.1, 24.4, 30.3, 2.0)
	for q: Array in [["plate", 25.2], ["plate:yard_red", 26.1], ["saw", 27.2]]:
		s.stand(q[0], q[1], 31.0, 180.0, Vector3(0.65, 1.0, 1.4))
	for i in 5:
		s.stand("drum:%s" % ["ink", "ink", "pvc_blue", "ink", "yard_red"][i], 28.6 + i * 0.66, 30.55, i * 30.0, Vector3(0.6, 0.9, 0.6))
	s.stand("gas_bottles:4", 32.6, 30.45, 180.0, Vector3(1.15, 1.4, 0.4))
	s.stand("bin_wall:2.0:1.75", 16.17, 35.2, -90.0, Vector3(2.0, 1.75, 0.25))
	s.stand("sign_stand:crew", 16.8, 32.6, -90.0, Vector3(0.9, 1.7, 0.9))
	s.stand("aframes:8", 40.1, 38.6, 90.0, Vector3(0.7, 1.1, 0.8))
	s.stand("barrels:6", 40.3, 45.2, 0.0, Vector3(0.5, 1.7, 0.5))
	s.stand("barrels:5", 40.3, 45.9, 40.0, Vector3(0.5, 1.6, 0.5))
	if not await s.breathe():
		return
	s.zone("yard", false, 260.0)
	var x := 4.0
	for q: Array in [["stone", 2.2], ["gravel", 1.9], ["sand", 1.6], ["millings", 2.3]]:
		s.stamp("bunker:5.0:5.0:3", x, 3.8, 180.0)
		s.stand("heap:2.5:2.8:%s:%s" % [q[1], q[0]], x, 3.7, 0.0, Vector3(4.6, 1.5, 4.4))
		s.solid(x - 3.1, 0.8, x - 2.5, 6.3, 1.9)
		s.solid(x + 2.5, 0.8, x + 3.1, 6.3, 1.9)
		s.solid(x - 3.1, 0.7, x + 3.1, 1.6, 1.9)
		x += 5.65
		if not await s.breathe():
			return
	# A great pile of what was milled off the streets, loose in the corner.
	s.stand("heap:4.6:3.6:2.8:millings", 31.0, 4.8, 0.0, Vector3(7.0, 1.8, 5.2))
	s.stand("roller:yard_orange", 4.6, 12.0, -90.0, Vector3(1.75, 2.6, 3.7))
	s.stand("roller", 4.6, 14.8, -90.0, Vector3(1.75, 2.6, 3.7))
	s.stand("tack", 2.6, 18.4, -90.0, Vector3(2.0, 1.7, 3.9))
	s.stand("excavator:yard_orange", 11.4, 12.6, 150.0, Vector3(1.9, 2.4, 4.4))
	s.stand("dump_truck:unit_grey", 12.8, 20.6, -90.0, Vector3(2.6, 2.7, 7.5))
	s.stand("arrow_board", 38.8, 5.4, 0.0, Vector3(2.4, 2.2, 3.2))
	s.stand("manholes", 5.6, 28.9, 0.0, Vector3(1.7, 0.6, 0.8))
	s.stand("valve_boxes:12", 7.6, 28.9, 0.0, Vector3(1.2, 0.95, 1.0))
	for i in 5:
		for j in 2:
			s.stamp("barrel", 9.6 + i * 0.8, 28.2 + j * 0.8, i * 31.0)
	s.solid(9.2, 27.8, 13.2, 29.4, 1.0)
	for i in 3:
		s.stand("jersey:3.0", 21.0 + i * 3.1, 28.9, 0.0, Vector3(3.0, 0.8, 0.6))
	s.stand("vehicle:pickup:#e0c23a", 45.2, 4.4, 180.0, Vector3(2.0, 1.7, 5.6))
	for q: float in [35.1, 40.3]:
		s.stand("bollard", q, 29.3, 0.0, Vector3(0.2, 1.05, 0.2))
