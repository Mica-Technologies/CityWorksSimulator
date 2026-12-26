extends RefCounted
## The towing company: a bay for the truck, chains and dollies along the walls, and a fenced lot behind where the cars
## that were brought in stand in their rows.


func fit(s: Stage) -> void:
	var b := BaseYard.new(s)
	b.plan(28.4, 32.0, 50.0, 37.4, [19.1, 25.3], 6.2)
	if not await s.breathe():
		return
	s.zone("shop", true, 95.0)
	s.stand("bin_wall:2.0:1.75", 16.17, 43.7, -90.0, Vector3(2.0, 1.75, 0.25))
	for i in 3:
		s.stand("drum:%s" % ["ink", "pvc_blue", "yard_red"][i], 22.0 + i * 0.68, 32.65, i * 40.0, Vector3(0.6, 0.9, 0.6))
	s.stand("gas_bottles:3", 24.9, 32.55, 180.0, Vector3(1.0, 1.4, 0.4))
	# The ways to the parts, the hall and the yard stay clear.
	s.stand("cones:9", 16.7, 34.4, 0.0, Vector3(0.38, 1.0, 0.38))
	s.stand("cones:7", 16.7, 34.95, 0.0, Vector3(0.38, 1.0, 0.38))
	s.stand("barrels:4", 27.8, 45.4, 0.0, Vector3(0.5, 1.5, 0.5))
	if not await s.breathe():
		return
	s.zone("yard", false, 260.0)
	# Along the back of the shop, out of the way of whoever unloads.
	s.stand("pallets:6", 6.4, 30.6, 3.0, Vector3(1.2, 0.85, 1.0))
	s.stand("pipes:3.6:0.05:8:3:galv", 10.6, 30.7, 0.0, Vector3(3.6, 0.5, 1.2))
	s.stand("container:yard_blue", 18.2, 27.4, 90.0, Vector3(2.5, 2.6, 6.1))
	s.stand("vehicle:pickup:#3a4a5a", 2.6, 26.4, 180.0, Vector3(2.0, 1.7, 5.6))
	for x: float in [28.0, 36.6]:
		s.stand("bollard", x, 31.3, 0.0, Vector3(0.2, 1.05, 0.2))
