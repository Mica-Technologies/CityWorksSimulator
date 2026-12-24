extends RefCounted
## Public works: the salt shed, plows and spreaders for the winter, a sign shop, barrels, bins that a truck rolls off.


func fit(s: Stage) -> void:
	var b := BaseYard.new(s)
	b.plan(46.0, 26.0, 46.0, 55.0, [19.0, 25.0, 31.0, 37.0, 43.0], 6.2)
	if not await s.breathe():
		return
	s.zone("shop", true, 95.0)
	s.stand("dump_truck:yard_orange:plow", 25.0, 40.2, 180.0, Vector3(2.6, 2.7, 9.0))
	s.stand("dump_truck:yard_orange", 31.0, 40.4, 180.0, Vector3(2.6, 2.7, 7.5))
	# The sign shop along the back wall.
	s.stand("bench:2.7:0.78", 23.2, 26.60, 180.0, Vector3(2.7, 0.9, 0.78))
	s.stand("sign_rack:1.9", 26.2, 26.75, 180.0, Vector3(1.9, 1.1, 0.9))
	s.stand("sign_rack:1.9", 28.5, 26.75, 180.0, Vector3(1.9, 1.1, 0.9))
	var wall := ["sign:stop", "sign:speed:30", "sign:warn", "sign:yield", "sign:ped", "sign:oneway", "sign:nopark", "sign:keep", "sign:speed:25"]
	for i in wall.size():
		s.stamp(wall[i], 22.2 + i * 1.02, 26.17, 180.0, 2.55)
	for i in 3:
		s.stamp("sign:street:%s" % ["Elm St", "Canal St", "Granite St"][i], 23.2 + i * 1.3, 26.17, 180.0, 1.72)
	s.stamp("sign:warn", 23.3, 26.62, 180.0, 0.93)
	s.stand("spill:7:ivory", 31.2, 26.85, 0.0, Vector3(1.2, 0.95, 1.0))
	s.stand("spill:4:ivory", 32.7, 26.85, 0.0, Vector3(1.2, 0.6, 1.0))
	s.stand("bin_wall:2.0:1.75", 16.17, 31.2, -90.0, Vector3(2.0, 1.75, 0.25))
	s.stamp("lutes:1.3", 16.17, 28.55, -90.0)
	for q: Array in [["mower:yard_red", 33.4], ["mower:yard_orange", 34.4], ["mower:yard_red", 35.4]]:
		s.stand(q[0], 45.1, q[1], 90.0, Vector3(0.7, 0.9, 1.0))
	s.stand("drum:pvc_blue", 45.45, 41.0, 0.0, Vector3(0.6, 0.9, 0.6))
	s.stand("drum:yard_red", 45.45, 41.7, 0.0, Vector3(0.6, 0.9, 0.6))
	if not await s.breathe():
		return
	s.zone("yard", false, 260.0)
	s.stand("shed:9.0:8.0", 6.2, 5.6, 180.0, Vector3(0.1, 0.1, 0.1))
	s.solid(1.4, 1.3, 1.75, 9.8, 2.6)
	s.solid(10.65, 1.3, 11.0, 9.8, 2.6)
	s.solid(1.4, 1.2, 11.0, 1.7, 2.6)
	s.stamp("heap:4.4:4.2:3.3:salt", 6.2, 4.6)
	s.solid(3.0, 1.7, 9.4, 7.4, 1.8)
	if not await s.breathe():
		return
	# Sand and gravel beside it.
	var x := 14.6
	for m: String in ["sand", "gravel", "earth"]:
		s.stamp("bunker:4.0:4.0:3", x, 3.2, 180.0)
		s.stand("heap:2.0:2.1:1.6:" + m, x, 3.1, 0.0, Vector3(3.6, 1.2, 3.4))
		s.solid(x - 2.6, 0.8, x - 2.0, 5.2, 1.9)
		s.solid(x + 2.0, 0.8, x + 2.6, 5.2, 1.9)
		s.solid(x - 2.6, 0.7, x + 2.6, 1.3, 1.9)
		x += 4.65
	# The crews' trucks park along the east side, from (33, 2) to (45, 21), with room behind them. The loader goes from
	# the shed to (17, 13). What stands about keeps clear of both: bins and a truck are in a row before the shop.
	s.stand("rolloff:5.8:1.5:yard_green:scrap", 12.8, 19.7, 180.0, Vector3(2.6, 1.6, 5.9))
	s.stand("rolloff:5.8:1.9:yard_blue", 16.6, 19.7, 180.0, Vector3(2.6, 2.0, 5.9))
	s.stand("rolloff:5.0:1.3:rusty:millings", 20.4, 19.7, 180.0, Vector3(2.6, 1.4, 5.2))
	# Blades and hoppers wait for the snow along the west fence.
	for i in 4:
		s.stand(["plow:3.2:yard_orange", "plow:3.2:yard_yellow", "plow:2.8:yard_orange", "plow:3.2:yard_orange"][i], 1.6, 12.6 + i * 3.5, -90.0, Vector3(3.2, 1.05, 1.3))
	for i in 2:
		s.stand("spreader:3.2", 5.6 + i * 3.2, 19.4, 180.0, Vector3(1.9, 1.7, 3.8))
	for i in 6:
		for j in 2:
			s.stamp("barrel", 5.0 + i * 0.8, 24.2 + j * 0.8, i * 31.0)
	s.solid(4.6, 23.8, 9.4, 25.4, 1.0)
	s.stand("aframes:9", 10.6, 24.9, 0.0, Vector3(0.7, 1.1, 0.8))
	s.stand("barricade:1.8", 12.6, 24.9, 0.0, Vector3(1.8, 1.6, 0.4))
	for i in 7:
		s.stamp("cart:%s" % ["pvc_blue", "unit_green"][i % 2], 19.4 + i * 0.78, 25.2, sin(i * 3.0) * 5.0)
	s.solid(19.0, 24.8, 24.5, 25.65, 1.1)
	for i in 3:
		s.stand("jersey:3.0", 27.0 + i * 3.1, 25.0, 0.0, Vector3(3.0, 0.8, 0.6))
	s.stand("sweeper_broom", 28.0, 21.6, 200.0, Vector3(1.6, 0.9, 1.4))
	s.stand("dump_truck:yard_orange", 24.6, 19.4, 180.0, Vector3(2.6, 2.7, 7.5))
	s.stand("vehicle:pickup:#d8742a", 28.6, 4.2, 180.0, Vector3(2.0, 1.7, 5.6))
	for q: float in [40.4, 45.6]:
		s.stand("bollard", q, 25.3, 0.0, Vector3(0.2, 1.05, 0.2))
