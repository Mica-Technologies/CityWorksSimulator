extends RefCounted
## The water crews: lengths of pipe, hydrants, boxes and fittings in the yard, meters and keys in the shop.


func fit(s: Stage) -> void:
	var b := BaseYard.new(s)
	b.plan(33.4, 22.0, 40.0, 42.4, [18.9, 24.7, 30.5], 5.8)
	if not await s.breathe():
		return
	s.zone("shop", true, 95.0)
	s.stand("vehicle:service:#dfe3e4", 24.7, 34.6, 180.0, Vector3(2.2, 2.2, 6.2))
	s.stand("bench:2.7:0.78", 23.1, 22.60, 180.0, Vector3(2.7, 0.9, 0.78))
	s.stamp("keys:2.6", 23.1, 22.17, 180.0, 1.02)
	s.stand("shelf:1.5:0.5:1.9:4", 25.6, 22.50, 180.0, Vector3(1.5, 1.9, 0.5))
	for i in 3:
		s.stamp("water_meters:7", 25.6, 22.48, 180.0, 0.14 + 1.72 * (i + 1) / 3.0 - 0.0)
	s.stand("bin_wall:1.3:1.75", 16.17, 24.5, -90.0, Vector3(1.3, 1.75, 0.25))
	s.stand("hydrant", 32.7, 29.4, 90.0, Vector3(0.4, 0.85, 0.4))
	s.stand("hydrant:body_alu", 32.7, 30.05, 90.0, Vector3(0.4, 0.85, 0.4))
	s.stand("fittings:7", 32.55, 35.6, 90.0, Vector3(1.2, 0.5, 1.0))
	s.stamp("stepladder", 27.4, 27.6, 90.0)
	s.block(27.4, 27.6, 90.0, Vector3(0.6, 1.8, 0.95))
	s.zone("bench", true, 34.0)
	s.stamp("water_meters:5", 22.6, 22.62, 180.0, 0.905)
	s.stamp("meter", 23.5, 22.76, 160.0, 0.90)
	s.stamp("bench_lamp", 24.2, 22.42, 200.0, 0.90)
	s.stamp("toolbox:red", 24.0, 22.70, 170.0, 0.225)
	if not await s.breathe():
		return
	s.zone("yard", false, 260.0)
	s.stand("pipes:5.5:0.17:7:4:ductile:bell", 4.4, 2.4, 0.0, Vector3(5.8, 1.5, 2.9))
	s.stand("pipes:5.5:0.11:9:5:ductile:bell", 11.0, 2.2, 0.0, Vector3(5.8, 1.3, 2.5))
	s.stand("pipes:6.0:0.10:9:5:pvc_blue:bell", 17.8, 2.2, 0.0, Vector3(6.2, 1.2, 2.3))
	s.stand("pipes:4.0:0.30:4:2:ductile:bell", 24.0, 2.3, 0.0, Vector3(4.3, 1.4, 2.9))
	if not await s.breathe():
		return
	s.stand("pipes:4.0:0.16:6:3:pvc_green:bell", 29.2, 2.1, 0.0, Vector3(4.2, 1.1, 2.2))
	# Hydrants on pallets, their tops in the colour of their flow.
	var tops := ["hydrant", "body_alu", "yard_green", "pvc_blue"]
	for i in 3:
		s.stamp("pallet:1.3:1.3", 1.9, 6.6 + i * 1.7, -90.0)
		for j in 4:
			s.stamp("hydrant:" + tops[(i + j) % 4], 1.58 + (j % 2) * 0.64, 6.28 + i * 1.7 + (j / 2) * 0.64, -90.0 + j * 9.0, 0.127)
		s.block(1.9, 6.6 + i * 1.7, 0.0, Vector3(1.3, 1.0, 1.3))
	s.stand("fittings:9", 1.9, 12.0, -90.0, Vector3(1.2, 0.6, 1.0))
	s.stand("fittings:8", 1.9, 13.6, -85.0, Vector3(1.2, 0.6, 1.0))
	s.stand("valve_boxes:12", 1.9, 15.2, -90.0, Vector3(1.2, 0.95, 1.0))
	s.stand("manholes", 1.9, 17.2, -90.0, Vector3(1.7, 0.6, 0.8))
	for i in 3:
		s.stand("pull_box", 1.9, 19.0 + i * 0.95, -90.0, Vector3(0.8, 0.53, 0.56))
	s.stand("excavator", 9.4, 9.4, 200.0, Vector3(1.9, 2.4, 4.4))
	s.stand("bucket_spare:0.9", 7.0, 9.0, 160.0, Vector3(0.9, 0.7, 0.6))
	s.stand("trench_box:3.0", 14.4, 7.6, 0.0, Vector3(3.0, 1.8, 1.3))
	s.stand("trench_box:3.0", 14.4, 9.4, 4.0, Vector3(3.0, 1.8, 1.3))
	s.stamp("bunker:3.6:3.4:2", 36.6, 2.9, 180.0)
	s.stand("heap:1.9:1.8:1.3:gravel", 36.6, 2.7, 0.0, Vector3(3.4, 1.0, 3.0))
	s.solid(34.2, 1.0, 34.8, 4.6, 1.2)
	s.solid(38.4, 1.0, 39.0, 4.6, 1.2)
	s.stand("vehicle:pickup:#dfe3e4", 8.0, 18.0, -90.0, Vector3(2.0, 1.7, 5.6))
	s.stand("barricade:1.8", 20.4, 20.8, 0.0, Vector3(1.8, 1.6, 0.4))
	s.stand("barrels:6", 22.2, 21.1, 0.0, Vector3(0.5, 1.7, 0.5))
	s.stand("barrels:5", 22.9, 21.1, 40.0, Vector3(0.5, 1.6, 0.5))
	for x: float in [27.9, 33.1]:
		s.stand("bollard", x, 21.3, 0.0, Vector3(0.2, 1.05, 0.2))
