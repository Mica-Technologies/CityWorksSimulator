extends RefCounted
## The bus garage: two service bays with room for a bus, a wall of tires, fluids, and a bus wash along the fence.


func fit(s: Stage) -> void:
	var b := BaseYard.new(s)
	b.plan(40.8, 34.0, 56.0, 49.8, [19.1, 25.3, 31.5, 37.7], 5.6)
	if not await s.breathe():
		return
	s.zone("shop", true, 95.0)
	s.stand("bench:2.7:0.78", 20.2, 34.62, 180.0, Vector3(2.7, 0.9, 0.78))
	s.stand("bench:2.7:0.78", 23.4, 34.62, 180.0, Vector3(2.7, 0.9, 0.78))
	s.stand("bin_wall:2.0:1.75", 16.17, 40.0, -90.0, Vector3(2.0, 1.75, 0.25))
	s.stand("drum:pvc_blue", 40.2, 45.0, 0.0, Vector3(0.6, 0.9, 0.6))
	s.stand("drum:yard_red", 40.2, 45.8, 0.0, Vector3(0.6, 0.9, 0.6))
	s.stand("drum:pvc_blue", 40.2, 46.6, 0.0, Vector3(0.6, 0.9, 0.6))
	if not await s.breathe():
		return
	s.zone("yard", false, 260.0)
	for i in 6:
		s.stamp("barrel", 5.0 + i * 0.8, 31.8, i * 31.0)
	s.solid(4.6, 31.4, 9.4, 32.2, 1.0)
	s.stand("aframes:9", 11.6, 31.8, 0.0, Vector3(0.7, 1.1, 0.8))
	s.stand("vehicle:pickup:" + str(Maps.livery("bus", BusRig.COLORS)[1]), 6.0, 24.0, 0.0, Vector3(2.0, 1.7, 5.6))
	for i in 3:
		s.stand("bollard", 41.4, 36.0 + i * 8.0, 0.0, Vector3(0.2, 1.05, 0.2))
