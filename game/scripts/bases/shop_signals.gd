class_name ShopSignals
extends RefCounted
## The signal shop: heads on their racks, the test bench with its open cabinet, spare modules in the parts room, the
## board with the truck keys, and a yard of mast arms, cabinets, reels and barrels.

const CABINET := Vector3(26.32, 0.0, 18.58)
const CONSOLE := Vector3(24.9, 0.97, 18.745)
const KEYS := Vector3(16.17, 1.35, 26.95)

var _heads: BenchSignal


func fit(s: Stage) -> void:
	_shop(s)
	if not await s.breathe():
		return
	_benches(s)
	_keys(s)
	_spares(s)
	if not await s.breathe():
		return
	_yard(s)
	if not await s.breathe():
		return
	_yard_long(s)


func _shop(s: Stage) -> void:
	s.zone("shop", true, 95.0)
	for x: float in [18.8, 24.4, 30.0]:
		s.stamp("bay_lines:4.7:9.6", x, 30.6)
	s.stand("bucket_truck", 24.4, 29.6, 180.0, Vector3(2.35, 2.5, 7.7))
	s.stand("head_rack:5.4", 22.6, 21.95, 0.0, Vector3(5.5, 2.45, 0.95))
	# Heads on rails along the back wall, over the benches.
	for y: float in [1.72, 2.30, 2.98, 3.56]:
		s.put(0, 0)
		s.k.box("galv", Vector3(21.35, y - 0.02, 18.17), Vector3(25.65, y + 0.02, 18.21), 0.002)
	var types := ["head:ball3:black:none:tunnel", "head:ball3:yellow:none:tunnel", "head:ball3:black:none:tunnel:lit", "", "head:arrow3:black:none:cut", "head:fyaL:black:none:tunnel", "head:ball3:black:none:cut::grooved", "head:arrow3:yellow:none:tunnel"]
	var upper := ["head:ball3:black:border:tunnel", "head:arrow3:black:border:tunnel", "head:ball3:black:border:tunnel", "head:fyaL:black:border:tunnel", "head:ball3:yellow:none:tunnel", "head:ball3:black:border:cut"]
	for i in 8:
		if types[i] != "":
			s.stamp(types[i], 21.75 + i * 0.51, 18.37, 180.0, 2.03)
	s.stamp("ped:black", 21.75 + 3 * 0.51, 18.40, 180.0, 1.94)
	for i in 6:
		s.stamp(upper[i], 21.85 + i * 0.70, 18.37, 180.0, 3.30)
	var run := BenchSignal.new().setup(s, Transform3D(Basis(Vector3.UP, PI), Vector3(21.75 + 2 * 0.51, 2.03, 18.37)), Transform3D(Basis(Vector3.UP, PI), Vector3(21.75 + 3 * 0.51, 1.94, 18.40)))
	_heads = run
	run.position = s.place.at(0, 0, 0)
	s.place.builder.indoors.add_child(run)
	# West wall: small parts, then the signs.
	s.stand("bin_wall:1.3:1.75", 16.17, 20.5, -90.0, Vector3(1.3, 1.75, 0.25))
	s.stand("sign_rack:1.9", 16.66, 29.65, 90.0, Vector3(1.9, 1.1, 0.9))
	var old := [["sign:stop", 27.6, 3.2], ["sign:warn", 28.65, 3.2], ["sign:speed:25", 29.6, 3.2], ["sign:ped", 30.6, 3.2], ["sign:yield", 31.6, 3.15], ["sign:oneway", 32.6, 3.35], ["sign:nopark", 33.45, 3.2], ["sign:street:" + Maps.street(1), 32.6, 2.95], ["sign:keep", 34.2, 3.2]]
	for q: Array in old:
		s.stamp(q[0], 16.17, q[1], -90.0, q[2])
	s.stamp("ladder:3.2", 16.5, 34.6, -90.0)
	# East wall: wire on spools, a reel of signal cable.
	s.stand("spool_rack:1.9", 32.33, 31.35, 90.0, Vector3(1.9, 2.0, 0.65))
	s.stand("reel:0.5:0.42:0.8:jacket", 32.12, 32.75, 90.0, Vector3(0.5, 1.0, 1.0))
	# Between the doors at the front.
	for q: Array in [["cones:9", 21.40], ["cones:12", 21.80], ["barrels:5", 27.0]]:
		s.stand(q[0], q[1], 35.42, 0.0, Vector3(0.4, 1.1, 0.4))
	s.stamp("bin", 27.42, 35.25)
	s.stamp("stepladder", 27.2, 24.2, 90.0)
	s.block(27.2, 24.2, 90.0, Vector3(0.6, 1.8, 0.95))
	s.stand("visor_crate", 19.0, 24.1, 90.0, Vector3(1.1, 0.75, 0.8))


func _benches(s: Stage) -> void:
	s.zone("shop", true, 95.0)
	# The bench's cabinet is a real one, so its parts have to be within reach of a hand: only people walking go
	# round these two boxes.
	s.detour(CABINET.x, CABINET.z, 180.0, Vector3(1.14, 1.55, 0.74))
	s.detour(27.05, 19.35, 22.0, Vector3(0.06, 1.45, 1.05))
	var list: Signals = s.main().signals if s.main() and "signals" in s.main() else null
	if list:
		var bench := TestBench.make(s.place.builder.indoors, list, s.place.at(CABINET.x, CABINET.y, CABINET.z))
		bench.console(s.place.at(CONSOLE.x, CONSOLE.y, CONSOLE.z))
		_heads.bench = bench
	_console(s)
	s.stand("bench:2.7:0.78", 22.95, 18.60, 180.0, Vector3(2.7, 0.9, 0.78))
	s.zone("bench", true, 34.0)
	var y := 0.90
	s.stamp("scope", 22.05, 18.62, 180.0, y)
	s.stamp("supply", 22.55, 18.60, 180.0, y)
	s.stamp("solder", 23.65, 18.60, 180.0, y)
	s.stamp("meter", 23.10, 18.76, 160.0, y)
	s.stamp("bench_lamp", 24.12, 18.42, 200.0, y)
	s.stamp("toolbox:red", 24.0, 18.70, 170.0, 0.225)
	s.stamp("button", 23.36, 18.84, 180.0, y + 0.06)
	# The leads from the supply up to the heads that burn.
	s.put(0, 0)
	for i in 4:
		var wire: String = ["hw:w_red", "hw:w_orange", "hw:w_green", "hw:w_white"][i]
		s.k.pipe(wire, [Vector3(22.60 + i * 0.02, 0.95, 18.44), Vector3(22.64 + i * 0.015, 1.05, 18.26), Vector3(22.70 + i * 0.012, 1.42, 18.22), Vector3(22.75 + i * 0.012, 1.50, 18.30)], 0.0035, 5)
		s.k.pipe(wire, [Vector3(22.68 + i * 0.02, 0.95, 18.44), Vector3(22.90 + i * 0.015, 1.12, 18.26), Vector3(23.24 + i * 0.012, 1.55, 18.22), Vector3(23.27 + i * 0.012, 1.72, 18.28)], 0.0035, 5)
	# A head opened up for a new lens module, on the mat.
	s.put(23.2, 18.55, 200.0, y + 0.004)
	s.k.box("w_shell", Vector3(-0.17, 0, -0.17), Vector3(0.17, 0.03, 0.17), 0.01)
	s.k.lathe("#0a3a26", Vector3(0, 0.03, 0), Vector3(0, 1, 0), [[0.149, 0.0], [0.11, 0.022], [0.0, 0.03]], 22)


## The stand beside the cabinet, with the bench's readout and its three controls.
func _console(s: Stage) -> void:
	s.zone("bench", true, 34.0)
	s.put(CONSOLE.x, CONSOLE.z - 0.005)
	for x: float in [-0.27, 0.23]:
		s.k.box("yard_grey", Vector3(x, 0.0, -0.36), Vector3(x + 0.04, 0.95, -0.02), 0.003)
	s.k.box("yard_grey", Vector3(-0.27, 0.40, -0.36), Vector3(0.27, 0.42, -0.02), 0.003)
	s.k.box("charcoal", Vector3(-0.30, 0.95, -0.34), Vector3(0.30, 1.28, 0.0), 0.006)
	s.k.box("#0b2016", Vector3(-0.26, 1.065, 0.0), Vector3(0.26, 1.215, 0.002), 0.0)
	for x: float in [-0.19, 0.0, 0.19]:
		s.k.box("dark", Vector3(x - 0.075, 0.975, 0.0), Vector3(x + 0.075, 1.055, 0.003), 0.0)
	for x: float in [-0.19, 0.0]:
		s.k.lathe("worn", Vector3(x, 1.015, 0.0), Vector3(x, 1.015, 1.0), [[0.022, 0.0], [0.019, 0.022], [0.0, 0.022]], 16)
	for i in 3:
		s.k.lathe(["sheet_red", "sheet_white", "ink"][i], Vector3(0.15 + i * 0.04, 1.015, 0.0), Vector3(0.15 + i * 0.04, 1.015, 1.0), [[0.011, 0.0], [0.009, 0.020], [0.0, 0.020]], 10)
	s.block(CONSOLE.x, CONSOLE.z - 0.185, 0.0, Vector3(0.60, 1.28, 0.34))
	# Its leads run along the wall to the cabinet.
	for i in 3:
		s.k.pipe("jacket", [Vector3(0.18 - i * 0.05, 1.1, -0.34), Vector3(0.18 - i * 0.05, 0.9 - i * 0.03, -0.45), Vector3(0.72, 0.55 - i * 0.04, -0.47)], 0.009, 6)


## The board by the door from the hall: a hook for each truck, and the cabinet keys.
func _keys(s: Stage) -> void:
	s.zone("bench", true, 34.0)
	s.put(KEYS.x, KEYS.z, -90.0, KEYS.y)
	s.k.box("ply", Vector3(-0.26, -0.20, -0.018), Vector3(0.26, 0.20, 0.0), 0.003)
	s.k.box("sheet_white", Vector3(-0.24, 0.13, -0.020), Vector3(0.24, 0.18, -0.018), 0.0)
	s.k.text("ink", "TRUCK KEYS", 0.032, Vector3(0, 0.155, -0.0215))
	for i in 8:
		var x := -0.20 + (i % 4) * 0.133
		var y := 0.075 - (i / 4) * 0.145
		s.k.rod("worn", Vector3(x, y, -0.018), Vector3(x, y, -0.045), 0.003, 6)
		if i in [2, 7]:
			continue
		s.k.box("sheet_orange" if i < 3 else "ivory", Vector3(x - 0.014, y - 0.050, -0.042), Vector3(x + 0.014, y - 0.006, -0.038), 0.002)
		for j in 2:
			s.k.box("bronze", Vector3(x - 0.010 + j * 0.012, y - 0.100, -0.040 + j * 0.003), Vector3(x - 0.003 + j * 0.012, y - 0.046, -0.038 + j * 0.003), 0.0)


## Along the parts room's west wall: LED modules of each color, and cards in their boxes.
func _spares(s: Stage) -> void:
	s.zone("spares", true, 26.0)
	s.put(0, 0)
	var x := 11.72
	for z: float in [21.66, 23.72]:
		s.k.box("galv", Vector3(x, 0, z), Vector3(x + 0.40, 2.05, z + 0.03), 0.002)
	for i in 4:
		var y := 0.12 + i * 0.47
		s.k.box("galv", Vector3(x, y - 0.02, 21.66), Vector3(x + 0.40, y, 23.75), 0.002)
		for j in 6:
			var z := 21.87 + j * 0.33
			if i > 0:
				if (i * 6 + j) % 11 == 7:
					continue
				var c: String = ["", "#0a3a26", "#7a5a0c", "#6a0f10"][i]
				s.k.lathe("w_shell", Vector3(x + 0.10, y + 0.155, z), Vector3(30, y + 0.155, z), [[0.0, 0.0], [0.06, 0.0], [0.152, 0.07], [0.152, 0.09]], 20)
				s.k.lathe(c, Vector3(x + 0.19, y + 0.155, z), Vector3(30, y + 0.155, z), [[0.149, 0.0], [0.11, 0.022], [0.0, 0.03]], 22)
			else:
				s.k.box("card" if j % 2 else "ivory", Vector3(x + 0.05, y, z - 0.13), Vector3(x + 0.36, y + 0.16 + 0.05 * (j % 3), z + 0.13), 0.003)
	s.block(x + 0.20, 22.70, 0.0, Vector3(0.40, 2.05, 2.1))


func _yard(s: Stage) -> void:
	s.zone("yard", false, 260.0)
	for q: Array in [[8.0, 18.0, 3.6, 0.0], [21.0, 18.0, 5.6, 0.0], [32.9, 25.0, 5.6, -90.0], [26.6, 36.0, 5.75, 180.0]]:
		s.lamp(q[0], q[1], q[2], q[3])
	s.fence([Vector2(4.0, 18.3), Vector2(0.5, 18.3), Vector2(0.5, 0.5), Vector2(41.3, 0.5), Vector2(41.3, 36.4)])
	s.stand("container:yard_blue", 2.4, 9.6, 180.0, Vector3(2.44, 2.6, 6.06))
	# Cabinets as they come from the maker, on pallets.
	var list := [["cabinet:1.12:1.42:0.66", 16.2], ["cabinet:1.12:1.72:0.66", 17.9], ["cabinet:0.76:1.22:0.44", 19.4], ["cabinet:1.12:1.42:0.66:hw:green", 20.8]]
	for q: Array in list:
		s.stamp("pallet:1.3:1.0", q[1], 1.75, 180.0)
		s.stand(q[0].replace(":hw:green", ":unit_green"), q[1], 1.75, 180.0, Vector3(1.2, 1.6, 0.8), 0.127)
	for q: Array in [["reel:0.75:0.8:0.75:jacket", 23.4], ["reel:0.75:0.8:0.35:jacket", 24.9], ["reel:0.6:0.7:0.8:cone", 26.2], ["reel:0.6:0.6:0.0:jacket", 27.3]]:
		s.stand(q[0], q[1], 1.9, k_yaw(q[1]), Vector3(0.9, 1.4, 1.4))
	# What the work zones need, by the back door.
	for i in 5:
		for j in 3:
			s.stamp("barrel", 5.6 + i * 0.80, 13.6 + j * 0.80, i * 37.0 + j * 60.0)
	s.solid(5.2, 13.2, 9.2, 15.6, 1.0)
	for i in 3:
		s.stand("barrels:6", 10.3 + i * 0.66, 15.4, i * 50.0, Vector3(0.5, 1.7, 0.5))
	s.stand("aframes:8", 12.9, 15.0, 0.0, Vector3(0.65, 1.1, 0.8))
	s.stand("sign_stand:ahead", 14.4, 14.7, 8.0, Vector3(1.0, 1.7, 0.9))
	s.stand("sign_stand:crew", 15.6, 14.9, -12.0, Vector3(1.0, 1.7, 0.9))
	s.stand("barricade:1.8", 13.7, 12.9, 0.0, Vector3(1.8, 1.6, 0.4))
	s.stand("arrow_board", 9.3, 8.9, -90.0, Vector3(2.4, 2.2, 3.2))
	s.stand("vehicle:crew:#ebebe9", 22.0, 9.5, -90.0, Vector3(2.0, 2.0, 5.9))
	for i in 3:
		s.stand("jersey:3.0", 14.6 + i * 3.1, 5.9, 0.0, Vector3(3.0, 0.8, 0.6))


func k_yaw(x: float) -> float:
	return sin(x * 7.0) * 9.0


func _yard_long(s: Stage) -> void:
	s.zone("yard", false, 260.0)
	s.stand("long_rack:11:1.3", 8.0, 1.75, 180.0, Vector3(11.0, 2.6, 1.3))
	var levels := [[0.14, ["pole:7.5:galv:0.19", "pole:7.2:galv:0.17", "pole:7.5:hw:black"]], [0.78, ["arm:9.5:galv", "arm:9.0:galv", "arm:8.0:galv", "arm:8.5:hw_black"]], [1.42, ["arm:7.0:galv", "arm:7.5:galv", "arm:6.0:galv"]], [2.06, ["arm:5.0:galv", "arm:5.5:hw_black", "arm:4.5:galv", "arm:5.0:galv"]]]
	for q: Array in levels:
		var n: int = q[1].size()
		for i in n:
			var name: String = str(q[1][i]).replace("hw:black", "gloss_black").replace("hw_black", "gloss_black")
			var r := 0.19 if name.begins_with("pole") else 0.13
			s.stamp(name, 8.0 + (i % 2) * 0.35 - 0.2, 1.42 + i * (0.36 if r > 0.15 else 0.27), 0.0 if i % 2 else 180.0, q[0] + r)
	# Pedestals and posts on timber in front of it.
	s.stand("pipes:4.2:0.057:9:3:galv", 5.0, 4.2, 0.0, Vector3(4.2, 0.5, 1.2))
	s.stand("pipes:3.0:0.032:12:4:galv", 9.3, 4.2, 0.0, Vector3(3.0, 0.45, 0.9))
	for i in 3:
		s.stand("bolt_cage", 5.6 + i * 1.75, 6.2, 8.0 - i * 6.0, Vector3(1.6, 0.6, 0.6))
	s.stamp("pallets:7", 12.4, 4.3, 4.0)
	s.block(12.4, 4.3, 4.0, Vector3(1.2, 0.9, 1.0))
	for q: Array in [[14.1, 3.9, 0.0], [15.1, 3.9, 0.0], [14.6, 3.9, 0.53]]:
		s.stand("pull_box", q[0], q[1], 180.0, Vector3(0.8, 0.53, 0.56), q[2])
