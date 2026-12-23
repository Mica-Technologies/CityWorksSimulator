extends RefCounted
## The cell crews: antennas and radio units, cabinets for sites, coax on its reels, lengths of mast.


func fit(s: Stage) -> void:
	var b := BaseYard.new(s)
	b.plan(27.2, 14.0, 32.0, 36.2, [18.8, 24.4], 5.0)
	if not await s.breathe():
		return
	s.zone("shop", true, 95.0)
	s.stand("bin_wall:1.3:1.75", 16.17, 16.5, -90.0, Vector3(1.3, 1.75, 0.25))
	# Down the middle, a site set up to be tried before it goes out.
	s.stand("bench:2.6:0.78", 19.6, 20.6, 180.0, Vector3(2.6, 0.9, 0.78))
	s.stand("test_rack:1.9", 17.75, 20.5, 180.0, Vector3(0.6, 1.95, 0.55))
	s.stamp("harnesses:4", 27.03, 27.4, 90.0, 0.72)
	s.stand("spool_rack:1.6", 26.72, 29.2, 90.0, Vector3(1.6, 2.0, 0.65))
	s.stand("reel:0.42:0.36:0.7:jacket", 26.6, 30.6, 90.0, Vector3(0.45, 0.85, 0.85))
	s.stamp("antennas:1.2", 16.17, 30.9, -90.0, 1.6)
	s.zone("bench", true, 34.0)
	s.stamp("radios:4", 19.2, 20.66, 180.0, 0.905)
	s.stamp("scope", 20.35, 20.58, 180.0, 0.905)
	s.stamp("meter", 20.65, 20.82, 160.0, 0.90)
	if not await s.breathe():
		return
	s.zone("yard", false, 260.0)
	s.stand("panels:6:2.0", 2.9, 1.7, 180.0, Vector3(2.8, 2.1, 0.7))
	s.stand("panels:5:2.4", 6.0, 1.7, 180.0, Vector3(2.4, 2.5, 0.7))
	s.stand("panels:6:1.5", 8.9, 1.7, 180.0, Vector3(2.8, 1.6, 0.7))
	for i in 4:
		s.stamp("pallet:1.1:1.1", 11.6 + i * 1.45, 1.7, 180.0)
		s.stand(["outdoor_cabinet:0.8:1.8:0.8", "outdoor_cabinet:0.8:1.5:0.8", "outdoor_cabinet:0.9:2.0:0.9"][i % 3], 11.6 + i * 1.45, 1.7, 180.0, Vector3(0.95, 2.0, 1.0), 0.127)
	for q: Array in [["reel:0.75:0.8:0.8:jacket", 17.6], ["reel:0.75:0.8:0.5:jacket", 18.9], ["reel:0.6:0.6:0.8:cone", 20.0], ["reel:0.6:0.6:0.0:jacket", 21.0]]:
		s.stand(q[0], q[1], 1.8, sin(q[1] * 7.0) * 8.0, Vector3(0.9, 1.4, 1.4))
	s.stand("mast_section:6.0", 4.4, 5.2, 0.0, Vector3(6.0, 0.9, 0.9))
	s.stand("mast_section:6.0", 4.4, 6.6, 0.0, Vector3(6.0, 0.9, 0.9))
	s.stand("generator:2.4", 30.6, 2.6, 0.0, Vector3(1.1, 1.5, 2.6))
	s.stand("shelter:3.0:2.7:2.2", 26.2, 2.2, 180.0, Vector3(3.9, 2.8, 2.3))
	s.stand("reel_trailer:yard_white", 2.4, 10.6, 180.0, Vector3(2.3, 2.0, 4.4))
	s.stand("vehicle:van:#e4e6e8", 10.2, 7.0, -90.0, Vector3(2.0, 2.2, 5.6))
	s.stand("pallets:6", 12.6, 12.9, 4.0, Vector3(1.2, 0.85, 1.0))
	s.stand("pipes:3.6:0.05:10:3:galv", 6.8, 12.8, 0.0, Vector3(3.6, 0.5, 1.2))
	for x: float in [21.8, 27.0]:
		s.stand("bollard", x, 13.3, 0.0, Vector3(0.2, 1.05, 0.2))
