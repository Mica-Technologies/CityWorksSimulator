extends RefCounted
## The power crews: transformers on their pads and pallets, a pile of poles, wire on reels, insulators and meters.


func fit(s: Stage) -> void:
	var b := BaseYard.new(s)
	b.plan(40.0, 26.0, 46.0, 49.0, [19.0, 25.0, 31.0, 37.0], 6.2)
	if not await s.breathe():
		return
	s.zone("shop", true, 95.0)
	s.stand("derrick", 25.0, 40.6, 180.0, Vector3(2.35, 2.5, 7.8))
	# Along the back wall: transformers that were opened, the bench they are tested on, insulators.
	s.stand("bench:2.6:0.78", 23.2, 26.60, 180.0, Vector3(2.6, 0.9, 0.78))
	s.stand("pallet:1.2:1.0", 26.0, 26.85, 0.0, Vector3(1.2, 0.14, 1.0))
	s.stamp("can:0.9:25", 25.72, 26.85, 172.0, 0.127)
	s.stamp("can:0.9:25", 26.30, 26.88, 190.0, 0.127)
	s.solid(25.45, 26.6, 26.58, 27.15, 1.3)
	s.stand("insulators:post", 28.0, 26.80, 0.0, Vector3(1.2, 0.8, 0.8))
	s.stand("insulators:string", 29.5, 26.80, 0.0, Vector3(1.2, 0.8, 0.8))
	s.stand("insulators:pin", 31.0, 26.80, 0.0, Vector3(1.2, 0.8, 0.8))
	# West: small parts and meters. East: wire.
	s.stand("bin_wall:2.0:1.75", 16.17, 31.2, -90.0, Vector3(2.0, 1.75, 0.25))
	s.stamp("meters:1.3:1.0", 16.17, 28.55, -90.0, 0.95)
	s.stand("spool_rack:1.9", 39.53, 34.6, 90.0, Vector3(1.9, 2.0, 0.65))
	s.stamp("harnesses:4", 39.83, 41.4, 90.0, 0.72)
	s.stand("reel:0.5:0.42:0.8:copper", 39.3, 42.8, 90.0, Vector3(0.5, 1.0, 1.0))
	s.stamp("stepladder", 28.0, 33.4, 90.0)
	s.block(28.0, 33.4, 90.0, Vector3(0.6, 1.8, 0.95))
	s.zone("bench", true, 34.0)
	s.stamp("supply", 22.5, 26.60, 180.0, 0.90)
	s.stamp("meter", 23.0, 26.76, 165.0, 0.90)
	s.stamp("scope", 23.6, 26.62, 180.0, 0.90)
	s.stamp("bench_lamp", 24.3, 26.42, 200.0, 0.90)
	if not await s.breathe():
		return
	s.zone("yard", false, 260.0)
	s.stand("poles_wood:12.2:8:4", 8.0, 2.9, 0.0, Vector3(12.6, 1.6, 3.4))
	s.stand("poles_wood:10.6:6:3", 21.4, 2.6, 0.0, Vector3(11.0, 1.3, 2.7))
	s.stand("crossarms:2.4:6:5", 4.0, 7.2, 90.0, Vector3(2.4, 0.75, 0.9))
	s.stand("crossarms:2.4:6:3", 6.0, 7.2, 90.0, Vector3(2.4, 0.5, 0.9))
	if not await s.breathe():
		return
	# Pad-mounted transformers in rows, on timber.
	for i in 5:
		s.stamp("pallet:1.3:1.2", 2.2, 11.4 + i * 1.9, -90.0)
		s.stand(["padmount:1.05:0.95:1.0", "padmount:1.05:0.95:1.0", "padmount:1.25:1.1:1.1"][i % 3], 2.2, 11.4 + i * 1.9, -90.0, Vector3(1.2, 1.05, 1.2), 0.127)
	s.stand("padmount:1.9:1.75:1.7", 5.2, 12.2, -90.0, Vector3(1.9, 1.75, 1.8))
	s.stand("padmount:1.9:1.75:1.7", 5.2, 15.0, -90.0, Vector3(1.9, 1.75, 1.8))
	# Pole-top ones by size, against the office's wall.
	for i in 4:
		s.stamp("pallet:1.2:1.0", 5.4 + i * 1.5, 24.9, 0.0)
		for j in 2:
			s.stamp(["can:1.0:37", "can:0.85:15", "can:1.15:50"][i % 3], 5.12 + i * 1.5 + j * 0.60, 24.9, (i + j) * 7.0 - 10.0, 0.127)
		s.block(5.4 + i * 1.5, 24.9, 0.0, Vector3(1.2, 1.35, 1.0))
	# Reels by the east fence of the yard.
	for q: Array in [["reel:0.95:1.0:0.8:jacket", 29.0], ["reel:0.95:1.0:0.4:worn", 30.7], ["reel:0.75:0.8:0.8:worn", 32.3], ["reel:0.75:0.8:0.6:jacket", 33.7], ["reel:0.75:0.8:0.0:jacket", 35.0], ["reel:0.6:0.7:0.9:cone", 36.2]]:
		s.stand(q[0], q[1], 1.95, sin(q[1] * 7.0) * 8.0, Vector3(1.1, 1.7, 1.7))
	s.stand("reel_trailer:yard_yellow", 40.5, 3.6, 0.0, Vector3(2.3, 2.0, 4.4))
	s.stand("bucket_truck:power", 13.0, 13.8, -90.0, Vector3(2.35, 2.5, 7.7))
	s.stand("vehicle:pickup:#d9d9d4", 13.0, 18.6, -90.0, Vector3(2.0, 1.7, 5.6))
	s.stand("container:yard_grey", 23.8, 7.4, 90.0, Vector3(2.44, 2.6, 6.06))
	s.stand("jersey:3.0", 31.0, 6.4, 0.0, Vector3(3.0, 0.8, 0.6))
	for x: float in [34.4, 39.6]:
		s.stand("bollard", x, 25.3, 0.0, Vector3(0.2, 1.05, 0.2))
