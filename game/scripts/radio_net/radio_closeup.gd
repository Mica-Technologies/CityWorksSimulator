class_name RadioCloseup
## What the radio shop and the phone carrier's crew open, change and climb up to, as it looks from an arm's length: batteries,
## the small cell on a street light, the steel cabinets, what hangs up a tower, the arrestors, the tuned cans and the fuel tank.
## Everything stands about the same point as the part it is of, front to -Z, and is one mesh and one draw with a simpler version
## for farther off.

const PUTTY := "#a9a89f:0.52:0.0:0.35"
const IVORY := "#c3b99c:0.50:0.0:0.35"
const RADOME := "#cfd0cc:0.50:0.0:0.4"
const CAST := "#9fa29f:0.55:0.15:0.9"
const GALV := "#8d9396:0.50:0.55:0.9"
const STEEL := "#9a9ea0:0.38:0.75:0.7"
const ZINC := "#b4b6b4:0.35:0.8:0.5"
const BRASS := "#a9853f:0.32:0.85:0.4"
const COPPER := "#b06a3a:0.32:0.85:0.4"
const JACKET := "#141416:0.62:0.0:0.6"
const BLACK := "#1b1c1f:0.60:0.0:0.6"
const DARK := "#0a0b0c:0.9:0.0:0.2"
const FOAM := "#6f7478:0.95:0.0:0.05"
const INK := "#111111:0.6:0.0:0.3"
const PAPER := "#dcdcd4:0.45:0.0:0.6"
const RED := "#a81410:0.5:0.0:0.5"
const GREEN := "#1c5a30:0.6:0.0:0.5"
const AMBER := "#d79a10:0.5:0.0:0.5"
const TAPES := ["#a81410:0.5:0.0:0.4", "#1f4f94:0.5:0.0:0.4", "#d8b020:0.5:0.0:0.4", "#e0e0da:0.5:0.0:0.4"]


## A smooth line through points.
static func _way(pts: Array) -> Array:
	return RadioArt.bend(pts)


## A threaded connector on a cable or a socket: its nut, and the ring behind it.
static func _plug(s: FineSolid, p: Vector3, way: Vector3, r := 0.012) -> void:
	s.turned(p, way, [Vector2(r * 0.8, 0.0), Vector2(r * 0.8, 0.004), Vector2(r * 1.05, 0.005), Vector2(r * 1.05, 0.020), Vector2(r * 0.8, 0.021), Vector2(r * 0.72, 0.030)], ZINC, 12)
	s.level = FineSolid.NEAR
	for i in 6:
		var a := TAU * i / 6.0
		var x := way.cross(Vector3.RIGHT if absf(way.x) < 0.8 else Vector3.UP).normalized()
		var o := x.rotated(way, a)
		s.rod(p + way * 0.006 + o * r * 1.04, p + way * 0.019 + o * r * 1.04, r * 0.10, STEEL, 5)
	s.level = FineSolid.ALL


# ---------------------------------------------------------------- batteries

## A sealed block, its foot at the origin and half as wide, tall and deep as `h` says. Its posts stand on the top near the
## front, or come out of the front.
static func battery(room: bool) -> ArrayMesh:
	return GearCloseup._of(["radio_battery", room], func(s: FineSolid) -> void:
		var h := Vector3(0.130, 0.128, 0.245) if room else Vector3(0.084, 0.152, 0.170)
		var y := h.y * 2.0
		var body := "#232528:0.66:0.0:0.7"
		var lid := "#2f3236:0.58:0.0:0.8"
		s.span(Vector3(-h.x, 0.002, -h.z), Vector3(h.x, y - 0.034, h.z), body, 0.008)
		s.span(Vector3(-h.x - 0.0015, y - 0.036, -h.z - 0.0015), Vector3(h.x + 0.0015, y, h.z + 0.0015), lid, 0.008)
		s.level = FineSolid.NEAR
		# Ribs up the sides and the front, the seam under the lid, and grips let into it.
		for i in 7:
			var z := lerpf(-h.z + 0.03, h.z - 0.03, i / 6.0)
			for e: float in [-1.0, 1.0]:
				s.box(Vector3(e * h.x, y * 0.40, z), Vector3(0.0016, y * 0.34, 0.0035), body, 0.0012)
		for e: float in [-1.0, 1.0]:
			s.box(Vector3(e * (h.x - 0.012), y * 0.40, -h.z), Vector3(0.0035, y * 0.36, 0.0016), body, 0.0012)
			s.box(Vector3(e * h.x * 0.98, y - 0.020, 0.0), Vector3(0.004, 0.007, h.z * 0.32), DARK, 0.002)
		s.box(Vector3(0, y - 0.0365, -h.z - 0.0002), Vector3(h.x, 0.0010, 0.0012), DARK, 0.0)
		# Vents under round caps along the middle.
		for i in 6:
			s.turned(Vector3(0, y, lerpf(-h.z * 0.35, h.z * 0.8, i / 5.0)), Vector3.UP, [Vector2(0.0115, 0.0), Vector2(0.0110, 0.0016), Vector2(0.0, 0.0018)], body, 14)
		s.level = FineSolid.ALL
		var paper := Vector2(h.x * 0.72, 0.056)
		var at := Vector3(0, y * 0.47 if room else y * 0.39, -h.z - 0.0024)
		s.label(at, paper, PAPER, [["STAVRENN", 0.017 if room else 0.0125, 0.030, INK], ["LONGCELL 200" if room else "LONGCELL 190 F", 0.0095 if room else 0.0075, 0.010, INK], ["12 V  200 AH  VRLA" if room else "12 V  190 AH  VRLA", 0.0075 if room else 0.0058, -0.006, INK]])
		s.level = FineSolid.NEAR
		s.box(at + Vector3(0, 0.050, -0.0004), Vector3(paper.x, 0.006, 0.0004), RED, 0.0)
		s.box(at + Vector3(0, -0.034, -0.0004), Vector3(paper.x * 0.92, 0.012, 0.0004), AMBER, 0.0)
		s.text(INK, "SHORT CIRCUIT BURNS", 0.0062, at + Vector3(0, -0.034, -0.0014), paper.x * 1.7)
		s.text(INK, "DATE IN SERVICE  ____", 0.0048, at + Vector3(0, -0.0505, -0.0010), paper.x * 1.7)
		s.level = FineSolid.ALL
		for q: Array in [[RED, 1.0, "+"], [BLACK, -1.0, "-"]]:
			var x: float = q[1] * (0.075 if room else 0.045)
			if room:
				# A lead post with a bolt through the lug, and a soft cover hinged back off it.
				s.span(Vector3(x - 0.026, y - 0.001, -0.200), Vector3(x + 0.026, y + 0.007, -0.140), q[0], 0.004)
				s.turned(Vector3(x, y + 0.006, -0.17), Vector3.UP, [Vector2(0.013, 0.0), Vector2(0.012, 0.012), Vector2(0.0, 0.012)], "#8b8d8e:0.6:0.5:0.6", 16)
				s.bolt(Vector3(x, y + 0.018, -0.17), Vector3.UP, 0.0075, ZINC)
			else:
				s.box(Vector3(x, 0.27, -h.z - 0.004), Vector3(0.024, 0.022, 0.006), q[0], 0.004)
				s.turned(Vector3(x, 0.27, -h.z - 0.009), Vector3.FORWARD, [Vector2(0.012, 0.0), Vector2(0.011, 0.009), Vector2(0.0, 0.009)], "#8b8d8e:0.6:0.5:0.6", 14)
				s.bolt(Vector3(x, 0.27, -h.z - 0.018), Vector3.FORWARD, 0.0065, ZINC)
			s.level = FineSolid.NEAR
			s.text(PAPER, q[2], 0.018, Vector3(x + q[1] * 0.0 , y - 0.018, -h.z - 0.0022))
			s.level = FineSolid.ALL)


## The straps from block to block and the two cables away, for four blocks `step` apart from `x0`, whose posts are at (y, z).
static func straps(room: bool) -> ArrayMesh:
	return GearCloseup._of(["radio_straps", room], func(s: FineSolid) -> void:
		var step := 0.29 if room else 0.182
		var x0 := 0.435 if room else 0.273
		var p := 0.075 if room else 0.045
		var y := 0.270 if room else 0.27
		var z := -0.17 if room else -0.180
		for b in 3:
			var a := Vector3(x0 - b * step - p, y, z)
			var c := Vector3(x0 - (b + 1) * step + p, y, z)
			var up := Vector3(0, 0.014, 0) if room else Vector3(0, 0.0, -0.014)
			# A flat bar of tinned copper in a black sleeve.
			s.box((a + c) / 2.0 + up, Vector3((a.x - c.x) / 2.0 - 0.012, 0.0035 if room else 0.010, 0.010 if room else 0.0035), JACKET, 0.003)
			for q: Vector3 in [a, c]:
				s.box(q + up * 0.75, Vector3(0.014, 0.0018 if room else 0.010, 0.010 if room else 0.0018), ZINC, 0.0012)
		var line := func(way: Array, what: String) -> void:
			s.tube(_way(way), 0.0085, what, 10)
			var d: Vector3 = ((way[1] as Vector3) - (way[0] as Vector3)).normalized()
			s.tube([way[0], (way[0] as Vector3) + d * 0.030], [0.0075, 0.0095], ZINC, 10)
			s.level = FineSolid.NEAR
			s.tube([(way[0] as Vector3) + d * 0.026, (way[0] as Vector3) + d * 0.060], 0.0105, what, 10)
			s.level = FineSolid.ALL
		if room:
			line.call([Vector3(0.51, 0.285, -0.17), Vector3(0.58, 0.315, -0.15), Vector3(0.615, 0.30, -0.02), Vector3(0.61, 0.14, 0.12), Vector3(0.60, -0.02, 0.23), Vector3(0.60, -0.10, 0.24)], RED)
			line.call([Vector3(-0.51, 0.285, -0.17), Vector3(-0.58, 0.315, -0.15), Vector3(-0.615, 0.30, -0.02), Vector3(-0.61, 0.14, 0.12), Vector3(-0.60, -0.02, 0.23), Vector3(-0.60, -0.10, 0.24)], JACKET)
		else:
			line.call([Vector3(0.318, 0.27, -0.196), Vector3(0.352, 0.285, -0.190), Vector3(0.375, 0.36, -0.14), Vector3(0.378, 0.50, -0.03), Vector3(0.378, 0.62, 0.05)], RED)
			line.call([Vector3(-0.318, 0.27, -0.196), Vector3(-0.352, 0.285, -0.190), Vector3(-0.375, 0.36, -0.14), Vector3(-0.378, 0.50, -0.03), Vector3(-0.378, 0.62, 0.05)], JACKET))


# ---------------------------------------------------------------- the small cell on a street light

## The box at chest height, open at the front, with what is in it. The pole is at the origin.
static func small_box() -> ArrayMesh:
	return GearCloseup._of("radio_small_box", func(s: FineSolid) -> void:
		var z0 := -0.105
		var z1 := -0.303
		s.span(Vector3(-0.19, 1.01, z0 - 0.006), Vector3(0.19, 1.69, z0 + 0.004), PUTTY, 0.003)
		for x: float in [-0.188, 0.182]:
			s.span(Vector3(x, 1.01, z1), Vector3(x + 0.006, 1.69, z0), PUTTY, 0.002)
		s.span(Vector3(-0.19, 1.01, z1), Vector3(0.19, 1.017, z0), PUTTY, 0.002)
		# The roof leans forward past the door, so that the rain drips off in front of it.
		s.span(Vector3(-0.200, 1.686, z1 - 0.022), Vector3(0.200, 1.694, z0 + 0.008), PUTTY, 0.003)
		s.span(Vector3(-0.200, 1.670, z1 - 0.022), Vector3(0.200, 1.692, z1 - 0.018), PUTTY, 0.002)
		# Two steel bands hold it to the pole.
		for y: float in [1.12, 1.58]:
			s.turned(Vector3(0, y, 0), Vector3.UP, [Vector2(0.096, -0.010), Vector2(0.0975, -0.010), Vector2(0.0975, 0.010), Vector2(0.096, 0.010)], STEEL, 24, true)
			s.box(Vector3(0, y, -0.096), Vector3(0.060, 0.022, 0.006), GALV, 0.003)
			s.level = FineSolid.NEAR
			s.box(Vector3(0.098, y, 0.018), Vector3(0.008, 0.013, 0.018), STEEL, 0.003)
			s.bolt(Vector3(0.104, y, 0.030), Vector3.RIGHT, 0.006, STEEL)
			s.level = FineSolid.ALL
		# What comes in from below, each in its own gland.
		for q: Array in [[0.095, 0.016, JACKET], [0.030, 0.013, JACKET], [-0.075, 0.020, "#8f9594:0.55:0.0:0.8"]]:
			s.turned(Vector3(q[0], 1.012, -0.19), Vector3.DOWN, [Vector2(q[1] * 1.5, 0.0), Vector2(q[1] * 1.5, 0.010), Vector2(q[1] * 1.25, 0.012), Vector2(q[1] * 1.15, 0.030), Vector2(q[1], 0.032)], BLACK, 12)
			s.tube(_way([Vector3(q[0], 0.985, -0.19), Vector3(q[0], 0.93, -0.185), Vector3(q[0] * 0.5, 0.86, -0.13), Vector3(q[0] * 0.35 + 0.02, 0.76, -0.098)]), q[1] * 0.62, q[2], 9)
		_small_inside(s))


static func _small_inside(s: FineSolid) -> void:
	# The plate everything is screwed to, and the lining of the walls.
	s.span(Vector3(-0.172, 1.030, -0.119), Vector3(0.172, 1.672, -0.112), "#c4c7c5:0.5:0.1:0.4", 0.002)
	s.level = FineSolid.NEAR
	for x: float in [-0.160, 0.160]:
		for y: float in [1.045, 1.657]:
			s.bolt(Vector3(x, y, -0.119), Vector3.FORWARD, 0.0052, ZINC)
	# A rubber seal all around the opening.
	for x: float in [-0.180, 0.180]:
		s.rod(Vector3(x, 1.022, -0.3035), Vector3(x, 1.676, -0.3035), 0.0045, "rubber", 8)
	for y: float in [1.021, 1.677]:
		s.rod(Vector3(-0.180, y, -0.3035), Vector3(0.180, y, -0.3035), 0.0045, "rubber", 8)
	s.level = FineSolid.ALL
	# The radio and its modem: a cast case with fins on both sides, a row of sockets below, a plate with its lamps.
	s.box(Vector3(0, 1.50, -0.152), Vector3(0.112, 0.084, 0.032), "#4a4e53:0.55:0.2:0.7", 0.008, 2)
	s.level = FineSolid.NEAR
	for e: float in [-1.0, 1.0]:
		for i in 7:
			s.box(Vector3(e * 0.1165, 1.50, -0.128 - i * 0.0085), Vector3(0.0060, 0.076, 0.0014), "#4a4e53:0.55:0.2:0.7", 0.0008)
	s.box(Vector3(0, 1.515, -0.1845), Vector3(0.102, 0.058, 0.0010), BLACK, 0.0008)
	s.text(PAPER, "ARDENCOTE", 0.0105, Vector3(-0.036, 1.548, -0.1860), 0.10)
	s.text("#9aa0a4:0.5:0.0:0.3", "STREET NODE 5G", 0.0062, Vector3(-0.036, 1.533, -0.1860), 0.10)
	s.text(PAPER, "STATUS", 0.0052, Vector3(0.064, 1.5500, -0.1860))
	for i in 3:
		s.box(Vector3(-0.060 + i * 0.026, 1.4905, -0.1858), Vector3(0.0085, 0.0070, 0.0012), DARK, 0.001)
		s.box(Vector3(-0.060 + i * 0.026, 1.4870, -0.1868), Vector3(0.0045, 0.0018, 0.0010), "#c79a12:0.4:0.5:0.2", 0.0)
	s.box(Vector3(0.050, 1.4900, -0.1862), Vector3(0.0300, 0.0075, 0.0004), PAPER, 0.0)
	s.text(INK, "SN 40 771 208", 0.0045, Vector3(0.050, 1.4900, -0.1872), 0.055)
	s.level = FineSolid.ALL
	for q: Array in [[-0.075, ZINC], [-0.025, ZINC], [0.040, BLACK], [0.085, BLACK]]:
		s.turned(Vector3(q[0], 1.417, -0.152), Vector3.DOWN, [Vector2(0.011, 0.0), Vector2(0.011, 0.008), Vector2(0.009, 0.010), Vector2(0.009, 0.020), Vector2(0.006, 0.026)], q[1], 12)
	# Two whips for the radio above, the power, and the glass fiber with its spare turns.
	s.tube(_way([Vector3(-0.025, 1.392, -0.152), Vector3(-0.028, 1.365, -0.158), Vector3(-0.115, 1.345, -0.170), Vector3(-0.160, 1.40, -0.165), Vector3(-0.163, 1.55, -0.150), Vector3(-0.163, 1.672, -0.140)]), 0.0058, JACKET, 9)
	s.tube(_way([Vector3(-0.075, 1.392, -0.152), Vector3(-0.078, 1.374, -0.155), Vector3(-0.118, 1.362, -0.150), Vector3(-0.148, 1.41, -0.145), Vector3(-0.149, 1.55, -0.140), Vector3(-0.149, 1.672, -0.135)]), 0.0058, JACKET, 9)
	s.tube(_way([Vector3(0.040, 1.392, -0.152), Vector3(0.040, 1.36, -0.156), Vector3(0.012, 1.328, -0.160), Vector3(-0.030, 1.305, -0.162), Vector3(-0.055, 1.280, -0.160), Vector3(-0.058, 1.245, -0.158)]), 0.0048, JACKET, 9)
	var turns := _way([Vector3(0.085, 1.392, -0.152), Vector3(0.088, 1.365, -0.152), Vector3(0.128, 1.330, -0.142), Vector3(0.134, 1.30, -0.134)])
	for i in 37:
		var a := -i * TAU / 18.0
		var r := 0.046 - i * 0.0003
		turns.append(Vector3(0.088 + cos(a) * r, 1.285 + sin(a) * r, -0.134 - i * 0.0005))
	turns.append_array([Vector3(0.122, 1.24, -0.154), Vector3(0.112, 1.15, -0.158), Vector3(0.095, 1.02, -0.188)])
	s.tube(turns, 0.0018, "#d8b414:0.5:0.0:0.3", 5)
	s.level = FineSolid.NEAR
	for i in 3:
		var a := TAU * i / 3.0 + 0.5
		s.box(Vector3(0.088 + cos(a) * 0.043, 1.285 + sin(a) * 0.043, -0.140), Vector3(0.0065, 0.0065, 0.022), "#c4c7c5:0.5:0.1:0.4", 0.002)
	s.label(Vector3(0.088, 1.285, -0.1202), Vector2(0.024, 0.012), AMBER, [["FIBER", 0.0062, 0.0035, INK], ["DON'T BEND", 0.0040, -0.0055, INK]])
	s.level = FineSolid.ALL
	# The breaker on its rail beside a surge arrestor and a row of terminals. The handle is a part of its own.
	s.box(Vector3(-0.055, 1.20, -0.1235), Vector3(0.105, 0.0175, 0.0045), ZINC, 0.001)
	s.box(Vector3(-0.07, 1.20, -0.150), Vector3(0.026, 0.045, 0.030), "#d5d6d2:0.5:0.0:0.6", 0.003)
	s.box(Vector3(-0.07, 1.20, -0.172), Vector3(0.026, 0.024, 0.012), "#d5d6d2:0.5:0.0:0.6", 0.002)
	s.box(Vector3(-0.013, 1.20, -0.146), Vector3(0.0265, 0.045, 0.026), "#7c1512:0.5:0.0:0.5", 0.003)
	s.level = FineSolid.NEAR
	s.box(Vector3(-0.07, 1.204, -0.1838), Vector3(0.0125, 0.0165, 0.0010), DARK, 0.0)
	s.text(INK, "RADIO 20 A", 0.0056, Vector3(-0.07, 1.1655, -0.1806), 0.046)
	s.box(Vector3(-0.013, 1.212, -0.1722), Vector3(0.0075, 0.0055, 0.0006), "#25a24a:0.3:0.0:0.1", 0.0)
	s.text(PAPER, "SURGE", 0.0062, Vector3(-0.013, 1.1905, -0.1726))
	for x: float in [-0.082, -0.058, -0.024, -0.002]:
		for y: float in [1.2475, 1.1525]:
			s.turned(Vector3(x, y, -0.158), Vector3.UP if y > 1.2 else Vector3.DOWN, [Vector2(0.0050, -0.004), Vector2(0.0050, 0.0006), Vector2(0.0, 0.0006)], DARK, 8)
	for i in 5:
		s.box(Vector3(-0.130 + i * 0.0105, 1.20, -0.140), Vector3(0.0046, 0.024, 0.020), [PAPER, PAPER, BLACK, GREEN, GREEN][i], 0.0015)
	s.level = FineSolid.ALL
	# In from below: black, white and green, each to its place, and the ground bar at the foot.
	for q: Array in [[-0.082, JACKET, 0.0], [-0.024, JACKET, 0.004], [-0.119, "#d8d8d2:0.5:0.0:0.4", 0.008], [-0.098, GREEN, 0.012]]:
		s.tube(_way([Vector3(q[0], 1.152 if q[0] > -0.09 else 1.176, -0.156 + q[2]), Vector3(q[0], 1.13, -0.158 + q[2]), Vector3(-0.078 + q[2], 1.085, -0.172 + q[2]), Vector3(-0.076 + q[2] * 0.5, 1.02, -0.188)]), 0.0032, q[1], 7)
	s.box(Vector3(0.015, 1.062, -0.126), Vector3(0.048, 0.0085, 0.0030), COPPER, 0.001)
	s.level = FineSolid.NEAR
	for i in 5:
		s.bolt(Vector3(-0.022 + i * 0.0185, 1.062, -0.129), Vector3.FORWARD, 0.0038, ZINC)
	s.tube(_way([Vector3(-0.022, 1.062, -0.136), Vector3(-0.040, 1.050, -0.150), Vector3(-0.065, 1.035, -0.175), Vector3(-0.072, 1.018, -0.188)]), 0.0034, GREEN, 7)
	s.level = FineSolid.ALL


## Its door, hinged at the origin on the right as you look at it.
static func small_door() -> ArrayMesh:
	return GearCloseup._of("radio_small_door", func(s: FineSolid) -> void:
		var x := -0.19
		s.box(Vector3(x, 0, -0.004), Vector3(0.190, 0.340, 0.0070), PUTTY, 0.004)
		s.level = FineSolid.NEAR
		s.box(Vector3(x, 0, 0.0042), Vector3(0.166, 0.316, 0.0022), "#96958d:0.6:0.0:0.6", 0.001)
		# A raised field stiffens it, the hinges show their knuckles, and the slots have hoods over them.
		s.box(Vector3(x, 0.005, -0.0112), Vector3(0.168, 0.314, 0.0010), PUTTY, 0.0009)
		for y: float in [-0.24, 0.0, 0.24]:
			s.rod(Vector3(0.0, y - 0.032, -0.010), Vector3(0.0, y + 0.032, -0.010), 0.0062, STEEL, 10)
			s.rod(Vector3(0.0, y - 0.006, -0.010), Vector3(0.0, y + 0.006, -0.010), 0.0068, STEEL, 10)
		for i in 6:
			var y := -0.185 - i * 0.021
			s.box(Vector3(x, y, -0.0124), Vector3(0.088, 0.0045, 0.0006), DARK, 0.0)
			s.box(Transform3D(Basis(Vector3.RIGHT, 0.55), Vector3(x, y + 0.0052, -0.0150)), Vector3(0.091, 0.0056, 0.0012), PUTTY, 0.0008)
		for q: Vector2 in [Vector2(-0.345, 0.300), Vector2(-0.035, 0.300), Vector2(-0.345, -0.300), Vector2(-0.035, -0.300)]:
			s.turned(Vector3(q.x, q.y, -0.0120), Vector3.FORWARD, [Vector2(0.0045, 0.0), Vector2(0.0040, 0.0014), Vector2(0.0, 0.0018)], STEEL, 10)
		s.level = FineSolid.ALL
		# The latch: a paddle in a dish, with a lock on it.
		s.box(Vector3(-0.345, 0, -0.0125), Vector3(0.0190, 0.062, 0.0020), STEEL, 0.0018)
		s.level = FineSolid.NEAR
		s.box(Vector3(-0.345, 0.010, -0.0147), Vector3(0.0135, 0.044, 0.0006), DARK, 0.0)
		s.box(Transform3D(Basis(Vector3.RIGHT, -0.10), Vector3(-0.345, 0.006, -0.0180)), Vector3(0.0120, 0.040, 0.0024), "#a2a6a8:0.30:0.8:0.5", 0.002)
		s.turned(Vector3(-0.345, -0.050, -0.0140), Vector3.FORWARD, [Vector2(0.0085, 0.0), Vector2(0.0080, 0.0030), Vector2(0.0, 0.0030)], BRASS, 14)
		s.box(Vector3(-0.345, -0.050, -0.0174), Vector3(0.0010, 0.0045, 0.0003), DARK, 0.0)
		# The notice about the radio above.
		s.label(Vector3(x, 0.025, -0.0128), Vector2(0.075, 0.050), "#d8a514:0.5:0.0:0.6", [])
		s.label(Vector3(x, 0.052, -0.0132), Vector2(0.072, 0.019), INK, [["NOTICE", 0.018, 0.0, "#e4b21c:0.5:0.0:0.4"]])
		for q: Array in [["RADIO ANTENNA ABOVE", 0.021], ["STAY 5 FT AWAY FROM IT", 0.007], ["CALL US BEFORE YOU CLIMB", -0.007]]:
			s.text(INK, q[0], 0.0066, Vector3(x, q[1], -0.0136), 0.138)
		s.level = FineSolid.ALL)


## The radio up the pole, `y` metres from its foot, and the pipe the cables climb in.
static func small_radio(y: float) -> ArrayMesh:
	return GearCloseup._of(["radio_small_radio", y], func(s: FineSolid) -> void:
		s.level = FineSolid.FAR
		s.box(Vector3(0, y, -0.21), Vector3(0.15, 0.30, 0.085), PUTTY, 0.0)
		s.level = FineSolid.NEAR
		# A shell of white plastic in front, the cast back with its fins behind it.
		s.box(Vector3(0, y, -0.248), Vector3(0.150, 0.300, 0.046), RADOME, 0.030, 2)
		s.box(Vector3(0, y, -0.190), Vector3(0.144, 0.292, 0.022), CAST, 0.010)
		s.box(Vector3(0, y, -0.2095), Vector3(0.1515, 0.3015, 0.0022), DARK, 0.002)
		for i in 11:
			s.box(Vector3(-0.125 + i * 0.025, y, -0.152), Vector3(0.0024, 0.262, 0.020), CAST, 0.001)
		s.box(Vector3(0, y - 0.255, -0.2945), Vector3(0.050, 0.010, 0.0006), "#b8bab6:0.5:0.0:0.4", 0.0)
		s.level = FineSolid.ALL
		for e: float in [-0.2, 0.2]:
			s.turned(Vector3(0, y + e, 0), Vector3.UP, [Vector2(0.090, -0.016), Vector2(0.0925, -0.016), Vector2(0.0925, 0.016), Vector2(0.090, 0.016)], STEEL, 20, true)
			s.box(Vector3(0, y + e, -0.112), Vector3(0.034, 0.024, 0.024), GALV, 0.004)
		s.level = FineSolid.NEAR
		for e: float in [-0.2, 0.2]:
			for x: float in [-0.050, 0.050]:
				s.box(Vector3(x, y + e, -0.112), Vector3(0.012, 0.018, 0.006), GALV, 0.002)
				s.bolt(Vector3(x, y + e, -0.106), Vector3.BACK, 0.0065, STEEL)
		for i in 4:
			var x := -0.084 + i * 0.044
			_plug(s, Vector3(x, y - 0.292, -0.196), Vector3.DOWN, 0.0105)
			s.tube(_way([Vector3(x, y - 0.315, -0.196), Vector3(x, y - 0.36, -0.196), Vector3(x * 0.4 + 0.03, y - 0.43, -0.150), Vector3(0.06, y - 0.42, -0.108), Vector3(0.06, y - 0.36, -0.10)]), 0.0052, JACKET, 8)
		s.level = FineSolid.ALL
		s.tube([Vector3(0.06, 1.7, -0.10), Vector3(0.06, y - 0.38, -0.10)], 0.0175, "#8f9594:0.55:0.0:0.8", 10)
		s.level = FineSolid.NEAR
		s.turned(Vector3(0.06, y - 0.385, -0.10), Vector3.UP, [Vector2(0.021, -0.03), Vector2(0.025, -0.01), Vector2(0.025, 0.02), Vector2(0.016, 0.026), Vector2(0.0, 0.026)], BLACK, 12)
		var up := 2.1
		while up < y - 0.6:
			s.box(Vector3(0.052, up, -0.094), Vector3(0.034, 0.010, 0.012), STEEL, 0.002)
			up += 1.4
		s.level = FineSolid.ALL)


# ---------------------------------------------------------------- the carrier's steel cabinets

## Half its width, where it begins and ends, half its depth: see CellArt.
const CAB := [0.46, 0.10, 2.05, 0.42]


static func cabinet(power: bool) -> ArrayMesh:
	return GearCloseup._of(["radio_cabinet", power], func(s: FineSolid) -> void:
		var w: float = CAB[0]
		var y0: float = CAB[1]
		var y1: float = CAB[2]
		var d: float = CAB[3]
		s.level = FineSolid.FAR
		s.span(Vector3(-w, y0, -d + 0.03), Vector3(w, y1, d), IVORY, 0.0)
		s.span(Vector3(-w - 0.03, y1, -d - 0.05), Vector3(w + 0.03, y1 + 0.045, d + 0.04), IVORY, 0.0)
		s.level = FineSolid.NEAR
		# The foot it is bolted down by, then walls with a frame around the opening.
		s.span(Vector3(-w + 0.02, 0.0, -d + 0.03), Vector3(w - 0.02, y0, d - 0.03), BLACK, 0.004)
		for x: float in [-w + 0.02, w - 0.02]:
			for z: float in [-d + 0.10, d - 0.10]:
				s.box(Vector3(x + signf(x) * 0.030, 0.006, z), Vector3(0.032, 0.005, 0.030), GALV, 0.002)
				s.bolt(Vector3(x + signf(x) * 0.036, 0.011, z), Vector3.UP, 0.011, GALV)
		for e: float in [-1.0, 1.0]:
			s.span(Vector3(e * w, y0, -d), Vector3(e * (w - 0.022), y1, d), IVORY, 0.004)
			s.span(Vector3(e * (w - 0.022), y0 + 0.02, -d + 0.004), Vector3(e * (w - 0.050), y1 - 0.02, -d + 0.022), IVORY, 0.002)
			s.span(Vector3(e * (w - 0.024), y0 + 0.05, -d + 0.05), Vector3(e * (w - 0.040), y1 - 0.05, d - 0.04), FOAM, 0.006)
		s.span(Vector3(-w + 0.02, y0, d - 0.022), Vector3(w - 0.02, y1, d), IVORY, 0.003)
		s.span(Vector3(-w + 0.03, y0 + 0.05, d - 0.040), Vector3(w - 0.03, y1 - 0.05, d - 0.024), FOAM, 0.004)
		s.span(Vector3(-w + 0.02, y0, -d + 0.004), Vector3(w - 0.02, y0 + 0.022, d - 0.02), IVORY, 0.002)
		s.span(Vector3(-w + 0.02, y1 - 0.022, -d + 0.004), Vector3(w - 0.02, y1, d - 0.02), IVORY, 0.002)
		for q: Array in [[Vector3(-w + 0.036, y0 + 0.034, -d), Vector3(-w + 0.036, y1 - 0.034, -d)], [Vector3(w - 0.036, y0 + 0.034, -d), Vector3(w - 0.036, y1 - 0.034, -d)], [Vector3(-w + 0.036, y0 + 0.034, -d), Vector3(w - 0.036, y0 + 0.034, -d)], [Vector3(-w + 0.036, y1 - 0.034, -d), Vector3(w - 0.036, y1 - 0.034, -d)]]:
			s.rod(q[0], q[1], 0.0065, "rubber", 8)
		# A roof of two skins with air between them, and eyes to lift it by.
		s.span(Vector3(-w - 0.030, y1 + 0.022, -d - 0.052), Vector3(w + 0.030, y1 + 0.044, d + 0.040), IVORY, 0.010)
		s.span(Vector3(-w - 0.030, y1 + 0.004, -d - 0.052), Vector3(w + 0.030, y1 + 0.030, -d - 0.046), IVORY, 0.002)
		s.span(Vector3(-w + 0.01, y1, -d + 0.03), Vector3(w - 0.01, y1 + 0.024, d - 0.03), DARK, 0.0)
		for x: float in [-w + 0.06, w - 0.06]:
			for z: float in [-d + 0.06, d - 0.06]:
				s.turned(Vector3(x, y1 + 0.044, z), Vector3.UP, [Vector2(0.018, 0.0), Vector2(0.018, 0.006), Vector2(0.010, 0.008), Vector2(0.010, 0.014), Vector2(0.0, 0.014)], STEEL, 12)
				var ring := []
				for k in 13:
					ring.append(Vector3(x + cos(TAU * k / 12.0) * 0.015, y1 + 0.072 + sin(TAU * k / 12.0) * 0.015, z))
				s.tube(ring, 0.0045, STEEL, 7, false)
		# Slots in the sides with a hood over each, and the plate with the plugs at the foot of the left one.
		for e: float in [-1.0, 1.0]:
			for i in 9:
				var y := 0.32 + i * 0.040
				s.box(Vector3(e * (w + 0.0004), y, 0.05), Vector3(0.0008, 0.008, 0.20), DARK, 0.0)
				s.box(Transform3D(Basis(Vector3.BACK, e * 0.55), Vector3(e * (w + 0.0065), y + 0.011, 0.05)), Vector3(0.0014, 0.013, 0.205), IVORY, 0.001)
			for y: float in [1.35, 1.75]:
				s.box(Vector3(e * (w + 0.0014), y, 0.0), Vector3(0.0014, 0.0055, d - 0.03), IVORY, 0.001)
		# Inside, along both walls: cables in rings, a ground bar, a lamp under the roof.
		for e: float in [-1.0, 1.0]:
			for i in 5:
				var x := e * (w - 0.072 - (i % 3) * 0.0135)
				var z := 0.055 + (i / 3) * 0.014 + i * 0.002
				var what: String = [JACKET, RED if power else "#1f4f94:0.55:0.0:0.4", JACKET, "#8a8d90:0.6:0.0:0.4", JACKET][i]
				s.tube(_way([Vector3(x, y1 - 0.03, z + 0.03), Vector3(x, 1.75, z), Vector3(x + 0.004 * sin(i * 2.0), 1.3, z), Vector3(x, 0.8, z), Vector3(x - e * 0.02 * (i % 2), 0.42, z + 0.01), Vector3(x - e * 0.03, y0 + 0.03, z + 0.05)]), 0.0062, what, 8)
			for y: float in [0.62, 0.98, 1.34, 1.70]:
				s.box(Vector3(e * (w - 0.085), y, 0.062), Vector3(0.024, 0.0045, 0.026), BLACK, 0.003)
		s.box(Vector3(0, 0.175, 0.20), Vector3(0.22, 0.018, 0.0035), COPPER, 0.001)
		for i in 9:
			s.bolt(Vector3(-0.18 + i * 0.045, 0.175, 0.1965), Vector3.FORWARD, 0.0065, ZINC)
			if i % 2 == 0:
				s.tube(_way([Vector3(-0.18 + i * 0.045, 0.175, 0.188), Vector3(-0.17 + i * 0.045, 0.21, 0.16), Vector3((-0.18 + i * 0.045) * 1.6, 0.28, 0.12), Vector3(signf(i - 3.9) * 0.335, 0.42, 0.08)]), 0.0045, GREEN, 7)
		s.box(Vector3(0, y1 - 0.034, -d + 0.085), Vector3(0.17, 0.010, 0.018), "#e6e8e4:0.3:0.0:0.1", 0.006)
		s.box(Vector3(0, y1 - 0.026, -d + 0.085), Vector3(0.19, 0.006, 0.024), "#c4c7c5:0.5:0.1:0.4", 0.003)
		s.level = FineSolid.ALL)


## The door of a cabinet, hinged at the origin. `hinge` is 1 with the hinges at the right as you look at it.
static func cabinet_door(hinge: float) -> ArrayMesh:
	return GearCloseup._of(["radio_cab_door", hinge], func(s: FineSolid) -> void:
		var w: float = CAB[0]
		var mid := -hinge * w
		var my: float = (CAB[1] + CAB[2]) / 2.0
		var half: float = (CAB[2] - CAB[1]) / 2.0
		var free := -hinge * (w * 2.0 - 0.07)
		s.level = FineSolid.FAR
		s.box(Vector3(mid, my, 0), Vector3(w - 0.004, half, 0.014), IVORY, 0.0)
		s.level = FineSolid.NEAR
		s.box(Vector3(mid, my, 0), Vector3(w - 0.004, half, 0.013), IVORY, 0.006)
		# Two fields pressed into the sheet, hinges, and a lock rod with a long handle in a dish.
		for q: Vector2 in [Vector2(1.36, 0.60), Vector2(0.42, 0.235)]:
			s.box(Vector3(mid, q.x, -0.0136), Vector3(w - 0.055, q.y, 0.0012), IVORY, 0.0011)
		for y: float in [0.34, my, 1.86]:
			s.rod(Vector3(0, y - 0.055, -0.012), Vector3(0, y + 0.055, -0.012), 0.0095, STEEL, 12)
			for k: float in [-0.018, 0.018]:
				s.rod(Vector3(0, y + k - 0.001, -0.012), Vector3(0, y + k + 0.001, -0.012), 0.0102, DARK, 12)
		s.box(Vector3(free, 1.10, -0.0152), Vector3(0.030, 0.140, 0.0022), STEEL, 0.002)
		s.box(Vector3(free, 1.105, -0.0176), Vector3(0.0225, 0.122, 0.0005), DARK, 0.0)
		s.box(Transform3D(Basis(Vector3.RIGHT, -0.05), Vector3(free, 1.095, -0.0250)), Vector3(0.0115, 0.105, 0.0048), "#a2a6a8:0.30:0.8:0.5", 0.004)
		s.turned(Vector3(free, 1.195, -0.0160), Vector3.FORWARD, [Vector2(0.0150, 0.0), Vector2(0.0150, 0.010), Vector2(0.0110, 0.013), Vector2(0.0, 0.013)], STEEL, 16)
		# Its padlock.
		var bow := []
		for k in 9:
			var a := PI * k / 8.0
			bow.append(Vector3(free + cos(a) * 0.0115, 0.9750 + sin(a) * 0.015, -0.0300))
		s.tube(bow, 0.0030, ZINC, 7)
		s.box(Vector3(free, 0.9550, -0.0300), Vector3(0.0190, 0.0190, 0.0085), BRASS, 0.004)
		s.rod(Vector3(free, 0.9375, -0.0300), Vector3(free, 0.9355, -0.0300), 0.0042, DARK, 10)
		# The slots the fans pull through, each under its own hood.
		for i in 8:
			var y := 0.250 + i * 0.045
			s.box(Vector3(mid, y, -0.0152), Vector3(0.27, 0.0090, 0.0005), DARK, 0.0)
			s.box(Transform3D(Basis(Vector3.RIGHT, 0.55), Vector3(mid, y + 0.0115, -0.0215)), Vector3(0.275, 0.0135, 0.0014), IVORY, 0.001)
		# What is on its inside: foam, the rods that shut it above and below, and a pocket with the drawing.
		s.box(Vector3(mid, my, 0.0205), Vector3(w - 0.060, half - 0.060, 0.0080), FOAM, 0.006)
		s.rod(Vector3(free, CAB[1] + 0.03, 0.034), Vector3(free, CAB[2] - 0.03, 0.034), 0.0055, STEEL, 8)
		s.box(Vector3(free, 1.10, 0.030), Vector3(0.020, 0.036, 0.0080), STEEL, 0.003)
		for y: float in [0.45, 1.72]:
			s.box(Vector3(free, y, 0.031), Vector3(0.014, 0.009, 0.0065), BLACK, 0.002)
		s.box(Vector3(mid, 1.20, 0.0330), Vector3(0.155, 0.115, 0.0050), "#c9c4b2:0.7:0.0:0.1", 0.003)
		s.at = Transform3D(Basis(Vector3.UP, PI), Vector3(mid, 0, 0))
		s.label(Vector3(0, 1.245, -0.0372), Vector2(0.135, 0.095), "#e4e4de:0.7:0.0:0.4", [["WIRING, AS BUILT", 0.010, 0.080, INK]])
		for i in 5:
			for k in 4:
				s.box(Vector3(-0.095 + k * 0.063, 1.290 - i * 0.030, -0.0380), Vector3(0.017, 0.0075, 0.0002), "#a9b4bd:0.7:0.0:0.2", 0.0)
				if k < 3:
					s.box(Vector3(-0.0635 + k * 0.063, 1.290 - i * 0.030, -0.0380), Vector3(0.0145, 0.0006, 0.0002), INK, 0.0)
		s.box(Vector3(0, 1.140, -0.0390), Vector3(0.155, 0.052, 0.0018), "#c9c4b2:0.7:0.0:0.1", 0.001)
		s.label(Vector3(0, 1.62, -0.0290), Vector2(0.10, 0.065), "#d8a514:0.5:0.0:0.6", [["CAUTION", 0.022, 0.030, INK], ["48 V DC BEHIND THIS DOOR", 0.0095, 0.002, INK], ["TAKE YOUR RINGS OFF", 0.0095, -0.022, INK]])
		s.at = Transform3D.IDENTITY
		s.level = FineSolid.ALL)


# ---------------------------------------------------------------- up the tower

## What a sector hangs on: two pipes on arms from the tower, `r` metres from its middle, and something to stand on. At a
## water tank (`r` over 3) the pipes are clamped to its rail.
static func sector(r: float) -> ArrayMesh:
	return GearCloseup._of(["radio_sector", r], func(s: FineSolid) -> void:
		var own := r < 3.0
		if own:
			for q: float in [-1.22, 0.55]:
				s.rod(Vector3(-1.15, q, 0.16), Vector3(1.45, q, 0.16), 0.030, GALV, 10)
				s.rod(Vector3(0, q, 0.16), Vector3(0, q, r - 0.05), 0.042, GALV, 10)
				s.rod(Vector3(0.75, q, 0.16), Vector3(0.05, q, 0.95), 0.022, GALV, 8)
			s.level = FineSolid.FAR
			s.span(Vector3(-1.15, -1.432, 0.28), Vector3(0.95, -1.408, 0.96), GALV, 0.0)
			s.level = FineSolid.NEAR
			# A grating to stand on: you see the ground through it.
			for z: float in [0.28, 0.96]:
				s.span(Vector3(-1.15, -1.440, z - 0.004), Vector3(0.95, -1.400, z + 0.004), GALV, 0.0)
			for i in 43:
				s.span(Vector3(-1.152 + i * 0.05, -1.436, 0.284), Vector3(-1.148 + i * 0.05, -1.408, 0.956), GALV, 0.0)
			for i in 6:
				s.span(Vector3(-1.15, -1.414, 0.355 + i * 0.105), Vector3(0.95, -1.408, 0.361 + i * 0.105), GALV, 0.0)
			# The arms end in collars with bolts around the tower.
			for q: float in [-1.22, 0.55]:
				s.box(Vector3(0, q, r - 0.09), Vector3(0.085, 0.055, 0.012), GALV, 0.004)
				for e: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
					s.bolt(Vector3(e.x * 0.064, q + e.y * 0.036, r - 0.102), Vector3.FORWARD, 0.010, GALV)
				for x: float in [-1.15, 1.45]:
					s.turned(Vector3(x, q, 0.16), Vector3(signf(x), 0, 0), [Vector2(0.031, -0.006), Vector2(0.033, -0.004), Vector2(0.032, 0.004), Vector2(0.0, 0.006)], BLACK, 12)
			s.level = FineSolid.ALL
			for x: float in [-1.0, 0.8]:
				s.rod(Vector3(x, -1.42, 0.3), Vector3(x, -1.22, 0.16), 0.014, GALV, 6)
			s.rod(Vector3(0, -1.45, 0.3), Vector3(0, -1.45, r), 0.030, GALV, 8)
		for x: float in [0.25, 1.2]:
			s.rod(Vector3(x, -1.30, 0.09), Vector3(x, 1.18, 0.09), 0.030, GALV, 12)
			for q: float in [-1.22 if own else -0.60, 0.55]:
				s.level = FineSolid.FAR
				s.box(Vector3(x, q, 0.13), Vector3(0.055, 0.045, 0.030), GALV, 0.0)
				s.level = FineSolid.NEAR
				# Two plates over the crossing, and the long bolts that squeeze them together.
				for z: float in [0.052, 0.198]:
					s.box(Vector3(x, q, z), Vector3(0.062, 0.050, 0.0045), GALV, 0.002)
				for e: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
					s.rod(Vector3(x + e.x * 0.048, q + e.y * 0.038, 0.030), Vector3(x + e.x * 0.048, q + e.y * 0.038, 0.214), 0.0050, ZINC, 7)
					s.bolt(Vector3(x + e.x * 0.048, q + e.y * 0.038, 0.2025), Vector3.BACK, 0.0080, ZINC)
				s.level = FineSolid.ALL
		# The older antenna beside the one that is worked on, for the low bands.
		_radome(s, Vector3(1.2, 0.05, -0.16), Vector3(0.14, 1.05, 0.055))
		for q: float in [-0.7, 0.8]:
			s.box(Vector3(1.2, q, -0.04), Vector3(0.030, 0.025, 0.080), GALV, 0.0)
			s.level = FineSolid.NEAR
			s.box(Vector3(1.2, q, 0.055), Vector3(0.056, 0.030, 0.0045), GALV, 0.002)
			for e: float in [-1.0, 1.0]:
				s.bolt(Vector3(1.2 + e * 0.044, q, 0.050), Vector3.FORWARD, 0.0075, ZINC)
			s.level = FineSolid.ALL
		# The head's power and fiber, up from the middle, clipped to the arm.
		var up := _way([Vector3(0.02, -1.2, minf(r - 0.35, 1.0)), Vector3(0.05, -1.1, 0.7), Vector3(0.12, -0.85, 0.42), Vector3(0.18, -0.74, 0.32), Vector3(0.18, -0.62, 0.30)])
		s.tube(up, 0.012, JACKET, 8)
		s.level = FineSolid.NEAR
		s.tube(up.map(func(p: Vector3) -> Vector3: return p + Vector3(0.021, 0.002, 0.004)), 0.0062, JACKET, 8)
		for i: int in [4, 11, 18]:
			s.box(up[i] + Vector3(0.009, 0, 0), Vector3(0.026, 0.0075, 0.0165), BLACK, 0.004)
		s.level = FineSolid.ALL)


## The white shell of a panel antenna: `h` is half its size.
static func _radome(s: FineSolid, p: Vector3, h: Vector3) -> void:
	s.level = FineSolid.FAR
	s.box(p, h, RADOME, 0.0)
	s.level = FineSolid.NEAR
	s.box(p, h, RADOME, minf(h.z * 0.75, 0.045), 2)
	# Caps at both ends, and the aluminum tray behind it that carries everything.
	for e: float in [-1.0, 1.0]:
		s.box(p + Vector3(0, e * (h.y - 0.018), 0), Vector3(h.x + 0.002, 0.020, h.z + 0.002), "#b4b6b3:0.55:0.0:0.8", minf(h.z * 0.75, 0.018))
	s.box(p + Vector3(0, 0, h.z - 0.002), Vector3(h.x * 0.82, h.y - 0.05, 0.007), CAST, 0.003)
	for e: float in [-1.0, 1.0]:
		s.box(p + Vector3(e * h.x * 0.74, 0, h.z + 0.007), Vector3(0.0040, h.y - 0.06, 0.0060), CAST, 0.0015)
	s.level = FineSolid.ALL


## The antenna that is worked on. It swings and tips about the origin, on its pipe.
static func antenna() -> ArrayMesh:
	return GearCloseup._of("radio_antenna", func(s: FineSolid) -> void:
		_radome(s, Vector3(0, 0, -0.27), Vector3(0.205, 0.95, 0.065))
		for q: float in [-0.68, 0.68]:
			s.level = FineSolid.FAR
			s.box(Vector3(0, q, -0.10), Vector3(0.040, 0.035, 0.100), GALV, 0.0)
			s.level = FineSolid.NEAR
			# A clamp around the pipe with its jaws, and two arms to the tray with a bolt through each joint.
			for z: float in [-0.040, 0.040]:
				s.box(Vector3(0, q, z), Vector3(0.062, 0.032, 0.0055), GALV, 0.002)
			for e: float in [-1.0, 1.0]:
				s.box(Vector3(e * 0.034, q, -0.118), Vector3(0.0040, 0.030, 0.078), GALV, 0.002)
				s.rod(Vector3(e * 0.050, q, -0.056), Vector3(e * 0.050, q, 0.060), 0.0055, ZINC, 7)
				s.bolt(Vector3(e * 0.050, q, 0.0455), Vector3.BACK, 0.0085, ZINC)
				s.bolt(Vector3(e * 0.038, q, -0.150), Vector3(e, 0, 0), 0.0085, ZINC)
				for k in 5:
					s.box(Vector3(e * 0.030, q + (k - 2) * 0.012, 0.0335), Vector3(0.010, 0.0030, 0.0040), GALV, 0.001)
			s.box(Vector3(0, q, -0.196), Vector3(0.050, 0.042, 0.0050), GALV, 0.002)
		# The small motor that sets the beam.
		s.turned(Vector3(0.165, -0.955, -0.27), Vector3.DOWN, [Vector2(0.017, 0.0), Vector2(0.017, 0.070), Vector2(0.013, 0.074), Vector2(0.013, 0.082), Vector2(0.0, 0.082)], BLACK, 14)
		s.at = Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, -0.196))
		s.label(Vector3(0, -0.36, -0.0065), Vector2(0.085, 0.060), PAPER, [["ARDENCOTE", 0.0165, 0.034, INK], ["5G-64  3.5 GHZ", 0.0100, 0.010, INK], ["37 LB   THIS END UP", 0.0080, -0.012, INK]])
		s.box(Vector3(0, -0.402, -0.0070), Vector3(0.060, 0.008, 0.0002), INK, 0.0)
		s.box(Vector3(0, 0.32, -0.0066), Vector3(0.008, 0.040, 0.0004), RED, 0.0)
		for e: float in [-1.0, 1.0]:
			s.box(Transform3D(Basis(Vector3.FORWARD, e * 0.75), Vector3(e * 0.012, 0.348, -0.0066)), Vector3(0.0055, 0.022, 0.0004), RED, 0.0)
		s.at = Transform3D.IDENTITY
		for i in 4:
			var x := -0.12 + i * 0.08
			s.turned(Vector3(x, -0.948, -0.26), Vector3.DOWN, [Vector2(0.018, 0.0), Vector2(0.018, 0.004), Vector2(0.0125, 0.005), Vector2(0.0125, 0.020)], ZINC, 14)
			s.rod(Vector3(x, -0.966, -0.26), Vector3(x, -0.984, -0.26), 0.0100, BRASS, 12)
			s.box(Vector3(x, -0.915, -0.2035), Vector3(0.012, 0.006, 0.0008), TAPES[i], 0.0)
		s.level = FineSolid.ALL)


## The radio head behind it, about its own middle, with its back and its fins to +Z.
static func head() -> ArrayMesh:
	return GearCloseup._of("radio_head", func(s: FineSolid) -> void:
		s.level = FineSolid.FAR
		s.box(Vector3(0, 0, 0.015), Vector3(0.165, 0.25, 0.085), PUTTY, 0.0)
		s.level = FineSolid.NEAR
		s.box(Vector3(0, 0, 0), Vector3(0.163, 0.248, 0.060), PUTTY, 0.016, 2)
		s.box(Vector3(0, 0, 0.030), Vector3(0.1665, 0.2515, 0.0040), "#7e7f79:0.6:0.0:0.9", 0.003)
		# Fins that thin out to their edges, tallest in the middle, and a guard to hold it by.
		for i in 15:
			var x := -0.147 + i * 0.021
			s.box(Vector3(x, 0.0, 0.082), Vector3(0.0019, 0.228 - 0.014 * absf(i - 7.0) / 7.0, 0.024), PUTTY, 0.001)
		for y: float in [-0.120, 0.120]:
			s.box(Vector3(0, y, 0.074), Vector3(0.155, 0.0032, 0.014), PUTTY, 0.001)
		s.tube([Vector3(-0.085, 0.246, 0.045), Vector3(-0.085, 0.285, 0.052), Vector3(-0.070, 0.300, 0.054), Vector3(0.070, 0.300, 0.054), Vector3(0.085, 0.285, 0.052), Vector3(0.085, 0.246, 0.045)], 0.0075, STEEL, 10)
		for x: float in [-0.150, 0.150]:
			for y: float in [-0.235, -0.08, 0.08, 0.235]:
				s.bolt(Vector3(x, y, 0.034), Vector3.BACK, 0.0055, STEEL)
		# The window with its lamp is on the side you climb up to, over a small lid for the fiber.
		s.box(Vector3(-0.1645, 0.120, 0), Vector3(0.0022, 0.054, 0.040), BLACK, 0.002)
		s.box(Vector3(-0.1650, -0.080, 0), Vector3(0.0030, 0.095, 0.042), PUTTY, 0.002)
		for q: Vector2 in [Vector2(-0.160, -0.030), Vector2(-0.160, 0.030), Vector2(0.000, -0.030), Vector2(0.000, 0.030)]:
			s.bolt(Vector3(-0.168, q.x, q.y), Vector3.LEFT, 0.0045, STEEL)
		s.at = Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(-0.1684, 0, 0))
		s.text(PAPER, "RUN", 0.0085, Vector3(0.018, 0.140, 0.0014))
		s.text(PAPER, "ARDENCOTE", 0.0095, Vector3(0, 0.112, 0.0014), 0.066)
		s.text(PAPER, "RH-320", 0.0085, Vector3(0, 0.094, 0.0014), 0.06)
		s.label(Vector3(0, -0.085, -0.0002), Vector2(0.034, 0.030), "#d8a514:0.5:0.0:0.6", [["HOT", 0.0140, 0.010, INK], ["LET IT COOL", 0.0058, -0.012, INK]])
		s.at = Transform3D.IDENTITY
		s.level = FineSolid.ALL
		# What it hangs by.
		for e: float in [-1.0, 1.0]:
			s.box(Vector3(0, e * 0.17, -0.080), Vector3(0.055, 0.030, 0.030), GALV, 0.0)
			s.level = FineSolid.NEAR
			for z: float in [-0.232, -0.166]:
				s.box(Vector3(0, e * 0.17, z), Vector3(0.062, 0.026, 0.0050), GALV, 0.002)
			for x: float in [-0.048, 0.048]:
				s.rod(Vector3(x, e * 0.17, -0.245), Vector3(x, e * 0.17, -0.110), 0.0050, ZINC, 7)
				s.bolt(Vector3(x, e * 0.17, -0.237), Vector3.FORWARD, 0.0080, ZINC)
			s.level = FineSolid.ALL
		s.level = FineSolid.NEAR
		for x: float in [-0.10, -0.03, 0.04, 0.11]:
			s.turned(Vector3(x, -0.247, 0), Vector3.DOWN, [Vector2(0.018, 0.0), Vector2(0.018, 0.005), Vector2(0.0125, 0.006), Vector2(0.0125, 0.030)], ZINC, 14)
		# The gland the power and the fiber go in by.
		s.turned(Vector3(-0.07, -0.247, 0.010), Vector3.DOWN, [Vector2(0.021, 0.0), Vector2(0.021, 0.018), Vector2(0.016, 0.022), Vector2(0.0125, 0.040)], BLACK, 14)
		s.level = FineSolid.ALL)


## Four jumpers from the head down in a loop and up into the antenna, with their plugs, wraps and colored tape.
static func jumpers() -> ArrayMesh:
	return GearCloseup._of("radio_jumpers", func(s: FineSolid) -> void:
		for i in 4:
			var x0 := 0.15 + i * 0.07
			var x1 := 0.13 + i * 0.08
			var from := Vector3(x0, -0.625, 0.29)
			var to := Vector3(x1, -0.890, -0.17)
			var way := _way([from, Vector3(x0, -0.75, 0.29), Vector3(x0 + 0.004 * (i - 1.5), -0.90, 0.22), Vector3((x0 + x1) / 2.0, -1.055 - 0.012 * (i % 2), 0.05), Vector3(x1, -1.05, -0.115), Vector3(x1, -0.98, -0.166), to])
			s.tube(way, 0.0088, JACKET, 9)
			_plug(s, from + Vector3(0, -0.006, 0), Vector3.DOWN, 0.0135)
			if i > 0:
				# The first is the one that is taken off, and its nut is a part of its own.
				_plug(s, to + Vector3(0, -0.012, 0), Vector3.UP, 0.0135)
			s.level = FineSolid.NEAR
			# Rubber tape wound around the joint in turns, thick in the middle.
			var wrap := []
			var rs := []
			for k in 11:
				wrap.append(from + Vector3(0, -0.026 - k * 0.0085, 0))
				rs.append(0.0105 + 0.0050 * sin(PI * k / 10.0) + (0.0009 if k % 2 else 0.0))
			s.tube(wrap, rs, "#101011:0.78:0.0:0.5", 12)
			for k in i + 1:
				s.tube([way[13 + k], way[14 + k]], 0.0097, TAPES[i], 9)
			s.level = FineSolid.ALL
		s.level = FineSolid.NEAR
		# A tie keeps them from rubbing in the wind.
		s.box(Vector3(0.258, -1.052, 0.050), Vector3(0.128, 0.0145, 0.0050), BLACK, 0.004)
		s.level = FineSolid.ALL)


# ---------------------------------------------------------------- where the cables come in, and what tunes them

## The bar every cable is grounded to, on the origin and looking to +X.
static func ground_bar() -> ArrayMesh:
	return GearCloseup._of("radio_ground_bar", func(s: FineSolid) -> void:
		s.at = Transform3D(Basis(Vector3.UP, -PI / 2.0), Vector3.ZERO)
		s.box(Vector3.ZERO, Vector3(0.30, 0.050, 0.0034), COPPER, 0.0015)
		for i in 12:
			var p := Vector3(-0.25 + (i % 6) * 0.10, 0.028 - (i / 6) * 0.056, -0.0034)
			if i in [1, 4, 6, 9, 10]:
				# A lug under the bolt, and the green wire that goes with it.
				var down := Vector3(0, -1 if i > 5 else 1, 0)
				s.box(p + Vector3(0, 0, -0.0022), Vector3(0.0105, 0.012, 0.0016), ZINC, 0.001)
				s.rod(p + down * 0.010 + Vector3(0, 0, -0.005), p + down * 0.040 + Vector3(0, 0, -0.007), 0.0062, ZINC, 9)
				var wire := [p + down * 0.036 + Vector3(0, 0, -0.007), p + down * 0.075 + Vector3(0, 0, -0.012), p + down * 0.12 + Vector3(0.02 * (3.0 - i % 6), 0, -0.006), p + down * 0.16 + Vector3(0.03 * (3.0 - i % 6), 0, 0.034)]
				s.tube(_way(wire), 0.0048, GREEN, 8)
				s.bolt(p + Vector3(0, 0, -0.0038), Vector3.FORWARD, 0.0072, ZINC)
			else:
				s.turned(p, Vector3.FORWARD, [Vector2(0.0060, 0.0), Vector2(0.0, 0.0002)], DARK, 12)
		s.level = FineSolid.NEAR
		s.text("#5c3114:0.6:0.4:0.4", "SITE GROUND   DO NOT DISCONNECT", 0.0125, Vector3(0, 0, -0.0038), 0.42)
		s.level = FineSolid.ALL)


## A lightning arrestor on a cable, looking to +X.
static func arrestor() -> ArrayMesh:
	return GearCloseup._of("radio_arrestor", func(s: FineSolid) -> void:
		s.at = Transform3D(Basis(Vector3.UP, -PI / 2.0), Vector3(0.012, 0, 0))
		s.box(Vector3.ZERO, Vector3(0.031, 0.027, 0.020), ZINC, 0.004, 2)
		s.turned(Vector3(0, 0, -0.018), Vector3.FORWARD, [Vector2(0.0150, 0.0), Vector2(0.0150, 0.0080), Vector2(0.0125, 0.0105), Vector2(0.0, 0.0105)], STEEL, 6, true)
		s.box(Vector3(0, -0.004, 0.0215), Vector3(0.046, 0.0165, 0.0020), ZINC, 0.001)
		s.level = FineSolid.NEAR
		for x: float in [-0.039, 0.039]:
			s.bolt(Vector3(x, -0.004, 0.0190), Vector3.FORWARD, 0.0050, ZINC)
		s.text(INK, "HV-40", 0.0050, Vector3(0.0, 0.0205, -0.0206))
		s.level = FineSolid.ALL
		for e: float in [-1.0, 1.0]:
			var way := Vector3(0, e, 0)
			s.turned(Vector3(0, e * 0.026, 0), way, [Vector2(0.0145, 0.0), Vector2(0.0145, 0.0035), Vector2(0.0105, 0.0045), Vector2(0.0105, 0.0100)], ZINC, 16)
			_plug(s, Vector3(0, e * 0.034, 0), way, 0.0135))


## The six tuned cans of the combiner with their shelf and the cables between them. A rod goes into each from above: that is
## a part of its own.
static func cans() -> ArrayMesh:
	return GearCloseup._of("radio_cans", func(s: FineSolid) -> void:
		s.box(Vector3(0, 0.60, 0.09), Vector3(0.265, 0.014, 0.25), BLACK, 0.004)
		var can := "#a3a7aa:0.34:0.6:0.5"
		for i in 6:
			var x := 0.172 - (i % 3) * 0.172
			var z := -0.010 + (i / 3) * 0.185
			var foot := Vector3(x, 0.614, z)
			s.turned(foot, Vector3.UP, [Vector2(0.0835, 0.0), Vector2(0.0835, 0.022), Vector2(0.0815, 0.024), Vector2(0.0815, 0.574), Vector2(0.0850, 0.576), Vector2(0.0850, 0.603), Vector2(0.0835, 0.607), Vector2(0.026, 0.607)], can, 32)
			s.level = FineSolid.NEAR
			# Its lid is screwed down all around, and a brass collar holds the rod.
			for k in 8:
				var a := TAU * (k + 0.5) / 8.0
				s.bolt(foot + Vector3(cos(a) * 0.069, 0.607, sin(a) * 0.069), Vector3.UP, 0.0036, STEEL)
			s.level = FineSolid.ALL
			s.turned(foot, Vector3.UP, [Vector2(0.026, 0.606), Vector2(0.026, 0.611), Vector2(0.017, 0.613), Vector2(0.006, 0.613)], BRASS, 18)
			# The loop it is coupled by, on the front of the lid, with its two plugs.
			for e: float in [-1.0, 1.0]:
				var at := foot + Vector3(e * 0.048, 0.607, -0.022)
				s.turned(at, Vector3.UP, [Vector2(0.0125, 0.0), Vector2(0.0125, 0.004), Vector2(0.0088, 0.005), Vector2(0.0088, 0.022), Vector2(0.0060, 0.024)], ZINC, 12)
			if i % 3 < 2:
				# To the next one in a loop. They are cut to length: a finger's width more, and the channel is lost.
				var a := foot + Vector3(-0.048, 0.628, -0.022)
				var b := foot + Vector3(-0.172 + 0.048, 0.628, -0.022)
				s.tube(_way([a, a + Vector3(-0.004, 0.030, -0.006), (a + b) / 2.0 + Vector3(0, 0.048, -0.012), b + Vector3(0.004, 0.030, -0.006), b]), 0.0052, "#5a3420:0.45:0.0:0.4", 8)
			s.level = FineSolid.NEAR
			if i < 3:
				s.label(foot + Vector3(0, 0.330, -0.0822), Vector2(0.030, 0.026), PAPER, [["QC-6", 0.0075, 0.013, INK], ["PASS  1 CH", 0.0052, -0.001, INK], ["LOSS  1.3 DB", 0.0052, -0.012, INK]])
			s.level = FineSolid.ALL
		# From the stations, up from below into the row in front.
		for i in 6:
			var x := 0.172 - (i % 3) * 0.172
			s.tube(_way([Vector3(x + (0.02 if i > 2 else -0.02), 0.60, -0.09 if i < 3 else 0.09), Vector3(x, 0.50, -0.12 + i * 0.01), Vector3(0.10 - i * 0.04, 0.34, -0.05), Vector3(0.22, 0.20 + i * 0.012, 0.05), Vector3(0.30, 0.18 + i * 0.012, 0.10)]), 0.0065, JACKET, 7))


# ---------------------------------------------------------------- in the yard

## The tank the generator drinks from, along Z over the origin.
static func tank() -> ArrayMesh:
	return GearCloseup._of("radio_tank", func(s: FineSolid) -> void:
		var white := "#cfd0cb:0.42:0.0:1.0"
		var line := []
		# Straight in the middle, with a deep round end on both sides.
		for k in 7:
			var a := PI / 2.0 * k / 6.0
			line.append(Vector2(0.50 * sin(a), -1.10 - 0.40 * cos(a)))
		for k in 7:
			var a := PI / 2.0 * k / 6.0
			line.append(Vector2(0.50 * cos(a), 1.10 + 0.40 * sin(a)))
		s.level = FineSolid.FAR
		s.turned(Vector3(0, 0.82, 0), Vector3.BACK, [Vector2(0.0, -1.50), Vector2(0.36, -1.38), Vector2(0.50, -1.10), Vector2(0.50, 1.10), Vector2(0.36, 1.38), Vector2(0.0, 1.50)], white, 12)
		s.level = FineSolid.NEAR
		s.turned(Vector3(0, 0.82, 0), Vector3.BACK, line, white, 32)
		for z: float in [-1.10, 0.0, 1.10]:
			s.turned(Vector3(0, 0.82, z), Vector3.BACK, [Vector2(0.4995, -0.007), Vector2(0.5030, -0.003), Vector2(0.5030, 0.003), Vector2(0.4995, 0.007)], white, 32)
		s.level = FineSolid.ALL
		# It stands on two saddles of steel on their blocks.
		for z: float in [-0.85, 0.85]:
			s.span(Vector3(-0.42, -0.02, z - 0.11), Vector3(0.42, 0.18, z + 0.11), "concrete", 0.012)
			s.box(Vector3(0, 0.27, z), Vector3(0.30, 0.10, 0.006), white, 0.002)
			s.box(Vector3(0, 0.187, z), Vector3(0.33, 0.007, 0.050), white, 0.002)
			s.level = FineSolid.NEAR
			for x: float in [-0.27, 0.27]:
				s.box(Vector3(x, 0.265, z), Vector3(0.006, 0.075, 0.040), white, 0.002)
				s.bolt(Vector3(x + signf(x) * 0.036, 0.194, z + 0.025), Vector3.UP, 0.011, GALV)
			s.level = FineSolid.ALL
		# The hood over its fittings, tipped open as far as its chain lets it.
		s.turned(Vector3(0, 1.295, 0), Vector3.UP, [Vector2(0.170, 0.0), Vector2(0.170, 0.030), Vector2(0.165, 0.034), Vector2(0.0, 0.034)], white, 24)
		s.level = FineSolid.NEAR
		s.turned(Vector3(0.05, 1.33, -0.05), Vector3.UP, [Vector2(0.028, 0.0), Vector2(0.028, 0.012), Vector2(0.034, 0.014), Vector2(0.034, 0.034), Vector2(0.0, 0.036)], "#a7a9a6:0.3:0.2:0.4", 18)
		s.turned(Vector3(0.05, 1.3665, -0.05), Vector3.UP, [Vector2(0.029, 0.0), Vector2(0.0, 0.0006)], PAPER, 18)
		s.box(Transform3D(Basis(Vector3.UP, 0.7), Vector3(0.055, 1.3678, -0.055)), Vector3(0.0012, 0.0004, 0.014), RED, 0.0)
		for q: Array in [[-0.075, 0.03, 0.020, 0.055], [-0.02, 0.095, 0.016, 0.075]]:
			s.turned(Vector3(q[0], 1.33, q[1]), Vector3.UP, [Vector2(q[2], 0.0), Vector2(q[2], q[3] * 0.4), Vector2(q[2] * 0.7, q[3] * 0.45), Vector2(q[2] * 0.7, q[3] * 0.8), Vector2(q[2] * 1.1, q[3] * 0.82), Vector2(q[2] * 1.1, q[3]), Vector2(0.0, q[3])], BRASS, 14)
		s.at = Transform3D(Basis(Vector3.BACK, 1.15), Vector3(-0.165, 1.325, 0))
		s.turned(Vector3(0.165, 0, 0), Vector3.UP, [Vector2(0.158, 0.0), Vector2(0.165, 0.0), Vector2(0.165, 0.090), Vector2(0.150, 0.118), Vector2(0.080, 0.136), Vector2(0.0, 0.140)], white, 24)
		s.turned(Vector3(0.165, 0, 0), Vector3.DOWN, [Vector2(0.158, 0.0), Vector2(0.158, -0.088), Vector2(0.0, -0.120)], "#9d9e99:0.5:0.0:0.8", 24)
		s.at = Transform3D.IDENTITY
		# Its plate, and the notice that goes on every one.
		s.at = Transform3D(Basis(Vector3.UP, -PI / 2.0), Vector3(0.502, 0.82, -0.62))
		s.label(Vector3(0, -0.02, 0), Vector2(0.085, 0.060), "#b01714:0.45:0.0:0.6", [["NO SMOKING", 0.021, 0.020, PAPER], ["OR FLAMES WITHIN 25 FT", 0.0095, -0.018, PAPER]])
		s.at = Transform3D.IDENTITY
		s.level = FineSolid.ALL
		s.tube(_way([Vector3(0.0, 1.345, 0.02), Vector3(0.09, 1.36, 0.0), Vector3(0.17, 1.36, 0.0), Vector3(0.25, 1.355, 0.02), Vector3(0.38, 1.21, 0.14), Vector3(0.50, 0.98, 0.34), Vector3(0.545, 0.72, 0.38), Vector3(0.555, 0.05, 0.38)]), 0.0095, COPPER, 8))
