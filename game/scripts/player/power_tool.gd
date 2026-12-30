class_name PowerTool
extends Node3D
## A jackhammer or an impact wrench, held in both hands. Whatever a Usable needs one for says so in `info.power`, by `give`;
## while the player points at it the tool is in their hands, and while they hold the key it runs. What the key brings about is
## the Usable's own business: this only shows it. Another player's stands before them in the same way (see Mate).
##
## The jackhammer's chisel is at its origin with the tool above it, its handles along X, and whoever holds it at +Z. The
## wrench's socket is at its origin and looks along -Z, its grip down.

const TOP := 1.03                    # from the chisel up to the handles
const STEP := 1.3                    # how much closer the view goes at most
const REACH := [0.42, 0.95]          # how far before their feet somebody can hold it
const SLEEVE := 0.459                # from the wrist to its end
const COAT := "#30363c:0.92:0.0:0.5"
const HIDE := "#a9793a:0.88:0.0:0.6"
const PALM := "#8c6330:0.92:0.0:0.6"
const PAINT := "#c9540f:0.42:0.0:0.9"
const DARK := "#1d1e20:0.62:0.0:0.8"
const STEEL := "#9a9ea0:0.38:0.75:0.7"
const INK := "#111111:0.6:0.0:0.3"
const PAPER := "#dcdcd4:0.45:0.0:0.6"
## Where the hands are on each, right and left.
const GRIPS := {"jackhammer": [Vector3(0.222, TOP + 0.022, 0.052), Vector3(-0.222, TOP + 0.022, 0.052)], "impact": [Vector3(0.022, -0.094, 0.255), Vector3(-0.030, -0.068, 0.160)]}

var player: Player                   # whose it is, or null in the hands of somebody else
var kind := ""
var on := false
var _body := MeshInstance3D.new()
var _sleeves: Array[MeshInstance3D] = []
var _noise := AudioStreamPlayer3D.new()
var _chips: GPUParticles3D
var _dust: GPUParticles3D
var _gain := 0.0
var _t := 0.0
var _lean := Vector3.ZERO            # how far the view has gone toward the work: a step closer, or down on one knee
var _far := 0.0                      # how much of it is done
var _nut := -1
var _shots := 0
var _new := true


## `u` is worked with a tool. `more`: "body" is the BreakUp that comes apart, "nuts" where the nuts are, as `u` has them,
## "way" where they look, "when" whether it wants the tool at all, "keep" is told how far it got when they let go, and
## "hold" how long it takes with the tool and without.
static func give(u: Usable, what: String, more := {}) -> void:
	u.info.power = {"kind": what}.merged(more)
	shape(what)


## Whoever looks for something to do has found something for a tool.
static func take(p: Player) -> void:
	var q: Dictionary = p.target.info.power
	var due: bool = not q.has("when") or q.when.call()
	if q.has("hold"):
		p.target.hold = q.hold[0 if due else 1]
	if not due:
		return
	if p.power == null:
		p.power = PowerTool.new()
		p.power.player = p
		p.add_child(p.power)
	if not p.power.is_processing():
		p.power._new = true
		p.power.set_process(true)


func _init() -> void:
	top_level = true
	visible = false


func _ready() -> void:
	set_process(player != null)
	_body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if player else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(_body)
	if player:
		for i in 2:
			var s := MeshInstance3D.new()
			s.mesh = sleeve()
			s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(s)
			_sleeves.append(s)
	_noise.unit_size = 4.0
	_noise.max_distance = 70.0
	add_child(_noise)


## What they are pointing at, if it wants a tool now.
func _wanted() -> Usable:
	var u := player.target
	if u == null or not is_instance_valid(u) or player.frozen or player.truck or player.bike or not u.info.has("power"):
		return null
	var q: Dictionary = u.info.power
	return u if not q.has("when") or q.when.call() else null


func _process(delta: float) -> void:
	_t += delta
	var u := _wanted()
	if u == null:
		run(false, delta)
		visible = false
		_toward(Vector3.ZERO, delta)
		if _gain <= 0.0 and _lean == Vector3.ZERO:
			_noise.stop()
			set_process(false)
		return
	var q: Dictionary = u.info.power
	wear(q.kind)
	var k := clampf(player.held / maxf(u.hold, 0.01), 0.0, 1.0)
	var go := player.held > 0.0
	if go:
		u.info.done = k
		_far = k
	elif on and q.has("keep"):
		q.keep.call(float(u.info.get("done", 0.0)))
	if kind == "jackhammer":
		_hammer(u, q, k if go else float(u.info.get("done", 0.0)), go, delta)
	else:
		_wrench(u, q, k if go else float(u.info.get("done", 0.0)), go, delta)
	visible = true
	_arms()
	run(go, delta)


## The view itself moves, not the player: a step closer to what is to be broken, or down to the nuts.
func _toward(to: Vector3, delta: float) -> void:
	_lean = _lean.lerp(to, 1.0 - exp(-delta * 5.0))
	if to == Vector3.ZERO and _lean.length() < 0.004:
		_lean = Vector3.ZERO
	player.cam.global_position += _lean


## Puts the tool on. Its mesh is made once.
func wear(what: String) -> void:
	if kind == what:
		return
	kind = what
	_new = true
	_body.mesh = shape(what)


func _hammer(u: Usable, q: Dictionary, k: float, go: bool, delta: float) -> void:
	var at := u.global_position
	var b: Variant = q.get("body")
	if b is BreakUp and is_instance_valid(b):
		if go:
			b.begin(player.global_position)
			b.broken = k
		at = b.place(k)
	# As far from them as arms are long, and they step up to what is farther.
	var to := (player.global_position - at) * Vector3(1, 0, 1)
	var far := to.length()
	to = to / far if far > 0.05 else player.global_basis.z
	at = Vector3(player.global_position.x, at.y, player.global_position.z) - to * clampf(far, REACH[0], REACH[1] + STEP)
	_toward(-to * clampf(far - 0.72, 0.0, STEP) if go else Vector3.ZERO, delta)
	stand(at, to, go, delta)
	if go and not GameState.steady_view:
		var c := player.cam
		c.global_position += Vector3(0, Dice.looks.randf_range(-0.0016, 0.0016), 0)
		c.rotate_object_local(Vector3.RIGHT, Dice.looks.randf_range(-0.0016, 0.0016))


## The jackhammer on its chisel at a place, leaning toward whoever holds it in the direction `to`.
func stand(at: Vector3, to: Vector3, go: bool, delta: float) -> void:
	var up := (Vector3.UP + to * 0.16).normalized()
	var z := (to - up * to.dot(up)).normalized()
	var due := Transform3D(Basis(up.cross(z), up, z), at)
	global_transform = due if _new else Transform3D(due.basis, global_position.lerp(at, 1.0 - exp(-delta * 9.0)))
	_new = false
	var much := 0.35 if GameState.steady_view and player else 1.0
	_body.position = Vector3(Dice.looks.randf_range(-0.0015, 0.0015), 0.010 * absf(sin(_t * 95.0)), Dice.looks.randf_range(-0.0015, 0.0015)) * much if go else Vector3.ZERO


func _wrench(u: Usable, q: Dictionary, k: float, go: bool, delta: float) -> void:
	var nuts: Array = q.nuts
	var way := (u.global_basis * (q.way as Vector3)).normalized()
	var n := clampi(int(k * nuts.size()), 0, nuts.size() - 1)
	var part := fposmod(k * nuts.size(), 1.0)
	var at := u.global_transform * (nuts[n] as Vector3)
	# Down to them in a straight line, but no closer than somebody on their knee is.
	var mid := Vector3.ZERO
	for v: Vector3 in nuts:
		mid += v / nuts.size()
	var line := u.global_transform * mid - player.cam.global_position
	var flat := (line * Vector3(1, 0, 1)).length()
	var share := minf(1.0 - 0.62 / maxf(flat, 0.62), 1.0 - 0.72 / maxf(-line.y, 0.72) if way.y > 0.7 else 1.0)
	_toward(line * maxf(share, 0.0) if go else Vector3.ZERO, delta)
	# On the nut for most of its share, and off it on the way to the next.
	var off := 0.0 if go and part < 0.84 else 0.05
	fasten(at + way * off, way, player.cam.global_position, delta)
	if go and n != _nut:
		_nut = n
		_shots = 0
	if not go:
		_nut = -1
	elif part > [0.14, 0.50, 9.0][_shots]:
		_noise.stream = RoadSounds.shot("impact%d" % ((n + _shots) % 3))
		_noise.pitch_scale = Dice.looks.randf_range(0.97, 1.04)
		_noise.volume_db = 0.0
		_noise.play()
		_shots += 1
	var hits := go and _noise.playing
	_body.position = Vector3(Dice.heard.randf_range(-1, 1), Dice.heard.randf_range(-1, 1), Dice.heard.randf_range(0, 1)) * 0.0022 if hits else Vector3.ZERO


## The wrench on a nut that looks along `way`, its grip toward `eye`.
func fasten(at: Vector3, way: Vector3, eye: Vector3, delta: float) -> void:
	var y := Vector3.UP
	if absf(way.y) > 0.7:
		y = (at - eye) * Vector3(1, 0, 1)
		y = y.normalized() if y.length() > 0.05 else Vector3.FORWARD
	var due := Transform3D(Basis.looking_at(-way, y), at)
	global_transform = due if _new else Transform3D(due.basis, global_position.lerp(at, 1.0 - exp(-delta * 16.0)))
	_new = false


## From the wrists to the shoulders, below and behind the view.
func _arms() -> void:
	var c := player.cam.global_basis
	var eye := player.cam.global_position
	for i in 2:
		var wrist: Vector3 = global_transform * (GRIPS[kind][i] as Vector3)
		var side := 1.0 if i == 0 else -1.0
		var d := eye + c.x * side * 0.26 - c.y * 0.30 + c.z * 0.05 - wrist
		var b := Basis.looking_at(d.normalized(), Vector3.UP if absf(d.normalized().y) < 0.98 else c.z)
		_sleeves[i].global_transform = Transform3D(b.scaled_local(Vector3(1, 1, maxf(d.length() / SLEEVE, 1.0))), wrist)


## The noise and what flies, on and off without a click.
func run(go: bool, delta: float) -> void:
	on = go
	if kind != "jackhammer":
		_gain = 0.0 if not _noise.playing else 1.0
	else:
		if go and _gain <= 0.0:
			_noise.stream = RoadSounds.loop("jackhammer")
			_noise.pitch_scale = 1.0
			_noise.volume_db = -60.0
			_noise.play()
		_gain = move_toward(_gain, 1.0 if go else 0.0, delta / (0.05 if go else 0.10))
		if _gain > 0.0:
			_noise.volume_db = linear_to_db(maxf(_gain, 0.001))
		elif _noise.playing:
			_noise.stop()
	var fly := go and kind == "jackhammer"
	if fly and _chips == null:
		_chips = _flight("splinter", 16, 0.55)
		_dust = _flight("dust", 12, 1.5)
	if _chips and _chips.emitting != fly:
		_chips.emitting = fly
		_dust.emitting = fly


func _flight(what: String, count: int, life: float) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = maxi(4, int(count * [0.5, 0.8, 1.0, 1.2][TrashCrush.level()]))
	p.lifetime = life
	p.emitting = false
	p.visibility_aabb = AABB(Vector3(-3, -2, -3), Vector3(6, 5, 6))
	if what == "dust":
		p.process_material = TrashFx._way("dust", 0.55, Vector3(0.12, 0.02, 0.12))
		p.draw_pass_1 = TrashFx._mesh("smoke")
	else:
		var m: ParticleProcessMaterial = TrashFx._way("splinter", 1.7, Vector3(0.05, 0.01, 0.05)).duplicate()
		var ramp := GradientTexture1D.new()
		ramp.gradient = TrashFx._colours(["4a4a4b", "38383a", "6b675f", "57544e"])
		m.color_initial_ramp = ramp
		p.process_material = m
		var b := BoxMesh.new()
		b.size = Vector3(0.018, 0.012, 0.014)
		var s := StandardMaterial3D.new()
		s.vertex_color_use_as_albedo = true
		s.roughness = 0.95
		b.material = s
		p.draw_pass_1 = b
	add_child(p)
	return p


# ---------------------------------------------------------------- in the hands of somebody else

## What the others are told: which tool, where it is, which way it looks, and whether it runs. Nothing with none in hand.
func told() -> Array:
	if not visible:
		return []
	return [kind, global_position, global_basis.z, on, snappedf(_far, 0.02)]


static func fits(d: Variant) -> bool:
	return d is Array and (d.is_empty() or d.size() == 5 and d[0] is String and GRIPS.has(d[0]) and Fit.spot(d[1]) and d[2] is Vector3 and d[2].is_finite() and d[2].length() < 1.1 and d[3] is bool and Fit.num(d[4], 0.0, 1.0))


## Shows somebody else's, and puts their hands on it.
func follow(d: Array, body: Human, delta: float) -> void:
	_t += delta
	if d.is_empty():
		visible = false
		run(false, delta)
		return
	wear(d[0])
	if kind == "jackhammer":
		var to := (d[2] as Vector3) * Vector3(1, 0, 1)
		var off: Vector3 = (d[1] - body.global_position) * Vector3(1, 0, 1)
		stand(Vector3(body.global_position.x, d[1].y, body.global_position.z) + off.limit_length(0.55), to.normalized() if to.length() > 0.05 else Vector3.BACK, d[3], delta)
		if d[3] and d[4] != _far:
			_far = d[4]
			for b: BreakUp in get_tree().get_nodes_in_group("break_up"):
				if b.global_position.distance_to(d[1]) < 1.9 and b.broken < _far:
					b.begin(body.global_position)
					b.broken = _far
	else:
		var way: Vector3 = d[2].normalized() if d[2].length() > 0.05 else Vector3.BACK
		# They are drawn standing: it is held out toward the nut as far as they can reach.
		var chest := body.global_position + Vector3(0, 1.12, 0)
		var out: Vector3 = d[1] - chest
		if out.length() > 0.62:
			out = out.normalized() * 0.62
		fasten(chest + out, way, body.global_position + Vector3(0, 1.4, 0), delta)
		if d[3] and not _noise.playing and _t > 0.35:
			_t = 0.0
			_noise.stream = RoadSounds.shot("impact%d" % (Dice.heard.randi() % 3))
			_noise.play()
	visible = body.visible
	run(d[3], delta)
	body.grip([global_transform * (GRIPS[kind][1] as Vector3), global_transform * (GRIPS[kind][0] as Vector3)])


# ---------------------------------------------------------------- what they look like

static func shape(what: String) -> ArrayMesh:
	return GearCloseup._of("tool_" + what, _jackhammer if what == "jackhammer" else _impact)


## A sleeve from the wrist at the origin along -Z to the elbow.
static func sleeve() -> ArrayMesh:
	return GearCloseup._of("tool_sleeve", func(s: FineSolid) -> void:
		# The cuff of the glove over the cuff of the coat.
		s.turned(Vector3.ZERO, Vector3.FORWARD, [Vector2(0.030, 0.030), Vector2(0.037, 0.045), Vector2(0.043, 0.095), Vector2(0.046, 0.110), Vector2(0.042, 0.113)], HIDE, 16)
		s.turned(Vector3.ZERO, Vector3.FORWARD, [Vector2(0.0370, 0.052), Vector2(0.0392, 0.054), Vector2(0.0400, 0.060), Vector2(0.0392, 0.064)], PALM, 16)
		var line := []
		for i in 12:
			line.append(Vector2(0.040 + 0.0022 * i + (0.0030 if i % 3 == 1 else 0.0), 0.085 + i * 0.034))
		s.turned(Vector3.ZERO, Vector3.FORWARD, line, COAT, 16)
		s.turned(Vector3.ZERO, Vector3.FORWARD, [Vector2(0.0478, 0.170), Vector2(0.0492, 0.172), Vector2(0.0512, 0.206), Vector2(0.0502, 0.208)], "#c9ccc8:0.30:0.1:0.3", 16))


## A gloved fist round a bar at `p` that runs along `bar`; `back` is where the back of the hand looks.
static func _fist(s: FineSolid, p: Vector3, bar: Vector3, back: Vector3, r: float) -> void:
	var x := bar.normalized()
	var z := (back - x * back.dot(x)).normalized()
	var y := z.cross(x)
	var was := s.at
	s.at = was * Transform3D(Basis(x, y, z), p)
	s.box(Vector3(0, 0.004, r + 0.017), Vector3(0.043, 0.036, 0.016), HIDE, 0.014, 2)
	for i in 4:
		var pts := []
		var rs := []
		for k in 8:
			var a := lerpf(0.55, 4.35, k / 7.0)
			var far := r + 0.0125 - (0.001 if k == 7 else 0.0)
			pts.append(Vector3((i - 1.5) * 0.0215, sin(a) * far, cos(a) * far))
			rs.append(0.0122 if k < 6 else 0.0108)
		s.tube(pts, rs, HIDE, 8)
		s.box(Vector3((i - 1.5) * 0.0215, 0.028, r + 0.026), Vector3(0.0085, 0.010, 0.005), PALM, 0.004)
	var thumb := []
	for k in 5:
		var a := lerpf(-0.5, -2.7, k / 4.0)
		thumb.append(Vector3(-0.040 + 0.008 * k, sin(a) * (r + 0.015), cos(a) * (r + 0.015)))
	s.tube(thumb, [0.016, 0.0155, 0.0145, 0.0135, 0.012], HIDE, 8)
	s.at = was


static func _jackhammer(s: FineSolid) -> void:
	# The chisel, with dust on it, and the latch that holds it in.
	s.turned(Vector3.ZERO, Vector3.UP, [Vector2(0.002, -0.012), Vector2(0.0145, 0.050), Vector2(0.0155, 0.060), Vector2(0.0155, 0.235)], "#77736b:0.46:0.65:1.0", 12)
	s.turned(Vector3.ZERO, Vector3.UP, [Vector2(0.0155, 0.235), Vector2(0.027, 0.238), Vector2(0.027, 0.262), Vector2(0.018, 0.266)], STEEL, 16)
	s.turned(Vector3.ZERO, Vector3.UP, [Vector2(0.034, 0.258), Vector2(0.044, 0.266), Vector2(0.050, 0.290), Vector2(0.050, 0.375), Vector2(0.058, 0.392)], DARK, 20)
	s.tube([Vector3(-0.052, 0.30, 0.0), Vector3(-0.056, 0.262, 0.028), Vector3(0.0, 0.250, 0.056), Vector3(0.056, 0.262, 0.028), Vector3(0.052, 0.30, 0.0)], 0.0085, STEEL, 8)
	# The barrel between two flanges, drawn together by four long bolts.
	s.turned(Vector3.ZERO, Vector3.UP, [Vector2(0.0, 0.385), Vector2(0.070, 0.387), Vector2(0.073, 0.391), Vector2(0.073, 0.408), Vector2(0.070, 0.412), Vector2(0.054, 0.413), Vector2(0.054, 0.640), Vector2(0.074, 0.642), Vector2(0.078, 0.648), Vector2(0.078, 0.664), Vector2(0.072, 0.668)], PAINT, 24)
	for i in 4:
		var a := TAU * (i + 0.5) / 4.0
		var p := Vector3(cos(a) * 0.062, 0, sin(a) * 0.062)
		s.rod(p + Vector3(0, 0.396, 0), p + Vector3(0, 0.650, 0), 0.0062, STEEL, 8)
		s.bolt(p + Vector3(0, 0.387, 0), Vector3.DOWN, 0.0090)
	s.level = FineSolid.NEAR
	for i in 5:
		s.turned(Vector3(0, 0.455 + i * 0.030, 0), Vector3.UP, [Vector2(0.054, 0.0), Vector2(0.0590, 0.004), Vector2(0.0590, 0.010), Vector2(0.054, 0.014)], PAINT, 20)
	s.level = FineSolid.ALL
	# Its motor: a rounded case with cooling slots, a tank on top, a silencer and the cord that starts it.
	s.box(Vector3(0, 0.765, 0), Vector3(0.105, 0.100, 0.088), PAINT, 0.030, 3)
	s.box(Vector3(0, 0.765, 0), Vector3(0.108, 0.020, 0.091), DARK, 0.016, 2)
	s.box(Vector3(0.012, 0.895, -0.022), Vector3(0.082, 0.036, 0.056), DARK, 0.022, 3)
	s.turned(Vector3(0.052, 0.930, -0.034), Vector3.UP, [Vector2(0.021, -0.004), Vector2(0.023, 0.002), Vector2(0.023, 0.013), Vector2(0.019, 0.017), Vector2(0.0, 0.017)], "#c79a12:0.45:0.0:0.6", 14)
	s.box(Vector3(-0.122, 0.755, -0.010), Vector3(0.024, 0.062, 0.052), "#4b4744:0.55:0.5:1.0", 0.014, 2)
	s.turned(Vector3(-0.122, 0.725, -0.058), Vector3(-0.2, -0.3, -1).normalized(), [Vector2(0.010, 0.0), Vector2(0.010, 0.030), Vector2(0.007, 0.030), Vector2(0.007, 0.010)], STEEL, 10)
	s.turned(Vector3(0.107, 0.775, 0.0), Vector3.RIGHT, [Vector2(0.062, 0.0), Vector2(0.058, 0.014), Vector2(0.020, 0.018), Vector2(0.0, 0.018)], DARK, 20)
	s.level = FineSolid.NEAR
	for i in 7:
		s.box(Vector3(-0.054 + i * 0.018, 0.712, 0.0886), Vector3(0.0045, 0.022, 0.0012), INK, 0.001)
		s.box(Vector3(-0.054 + i * 0.018, 0.712, -0.0886), Vector3(0.0045, 0.022, 0.0012), INK, 0.001)
		var a := TAU * i / 7.0
		s.box(Transform3D(Basis(Vector3.RIGHT, a), Vector3(0.1230, 0.775, 0) + Basis(Vector3.RIGHT, a) * Vector3(0, 0.040, 0)), Vector3(0.0010, 0.012, 0.004), INK, 0.0)
	s.box(Vector3(0.090, 0.838, 0.052), Vector3(0.018, 0.007, 0.007), DARK, 0.004)
	var was := s.at
	s.at = Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0.815, 0.0885))
	s.text(PAPER, "OXBOW 30", 0.021, Vector3(0, 0.006, 0), 0.13)
	s.at = Transform3D(Basis(Vector3.UP, PI), Vector3(0.0, 0.893, 0.0355))
	s.text("#d9a312:0.5:0.0:0.5", "EARS  EYES  FEET", 0.009, Vector3.ZERO, 0.12)
	s.at = was
	s.level = FineSolid.ALL
	# The handles stand on springs, and the lever that opens it lies under the right one.
	for e: float in [-1.0, 1.0]:
		s.tube([Vector3(e * 0.070, 0.835, 0.030), Vector3(e * 0.105, 0.915, 0.020), Vector3(e * 0.118, 0.985, 0.013), Vector3(e * 0.140, TOP - 0.006, 0.012), Vector3(e * 0.170, TOP, 0.012), Vector3(e * 0.285, TOP, 0.012)], 0.0135, DARK, 10)
		s.turned(Vector3(e * 0.150, TOP, 0.012), Vector3(e, 0, 0), [Vector2(0.0135, 0.0), Vector2(0.022, 0.002), Vector2(0.022, 0.008), Vector2(0.0175, 0.011), Vector2(0.0175, 0.128), Vector2(0.022, 0.131), Vector2(0.021, 0.138), Vector2(0.0, 0.140)], "rubber", 14)
		_fist(s, Vector3(e * 0.215, TOP, 0.012), Vector3(e, 0, 0), Vector3(0, 0.55, 0.83), 0.0175)
	s.tube([Vector3(0.115, 0.998, 0.030), Vector3(0.150, 1.004, 0.040), Vector3(0.285, 1.000, 0.036)], 0.0055, "#b01714:0.45:0.0:0.6", 7)
	s.tube([Vector3(0.112, 0.992, 0.026), Vector3(0.120, 0.930, 0.055), Vector3(0.098, 0.870, 0.066), Vector3(0.085, 0.835, 0.060)], 0.0040, DARK, 6)


static func _impact(s: FineSolid) -> void:
	# The deep socket and what drives it.
	s.turned(Vector3.ZERO, Vector3.BACK, [Vector2(0.0, 0.028), Vector2(0.015, 0.027), Vector2(0.016, 0.0), Vector2(0.0225, -0.002), Vector2(0.024, 0.002), Vector2(0.024, 0.048), Vector2(0.021, 0.054), Vector2(0.021, 0.068), Vector2(0.010, 0.070)], "#3a3b3d:0.36:0.7:0.6", 20)
	s.rod(Vector3(0, 0, 0.060), Vector3(0, 0, 0.090), 0.010, STEEL, 10)
	# The hammer's housing, the motor behind it, and the cap at the back.
	s.turned(Vector3.ZERO, Vector3.BACK, [Vector2(0.013, 0.078), Vector2(0.020, 0.079), Vector2(0.024, 0.086), Vector2(0.037, 0.104), Vector2(0.041, 0.116), Vector2(0.042, 0.160), Vector2(0.040, 0.166)], "#55585b:0.40:0.55:0.8", 24)
	s.turned(Vector3.ZERO, Vector3.BACK, [Vector2(0.040, 0.160), Vector2(0.045, 0.163), Vector2(0.046, 0.172), Vector2(0.043, 0.178), Vector2(0.041, 0.250), Vector2(0.044, 0.256), Vector2(0.044, 0.286), Vector2(0.036, 0.300), Vector2(0.0, 0.303)], PAINT, 24)
	s.level = FineSolid.NEAR
	s.turned(Vector3.ZERO, Vector3.BACK, [Vector2(0.0445, 0.262), Vector2(0.0460, 0.264), Vector2(0.0460, 0.279), Vector2(0.0445, 0.281)], DARK, 24)
	for i in 10:
		var a := TAU * i / 10.0
		s.box(Transform3D(Basis(Vector3.BACK, a), Basis(Vector3.BACK, a) * Vector3(0, 0.0440, 0.222)), Vector3(0.0032, 0.0012, 0.017), INK, 0.0)
	for i in 4:
		var a := TAU * (i + 0.5) / 4.0
		s.bolt(Vector3(cos(a) * 0.034, sin(a) * 0.034, 0.112), Vector3.FORWARD, 0.0042)
	for e: float in [-1.0, 1.0]:
		var was := s.at
		s.at = Transform3D(Basis(Vector3.UP, -e * PI / 2.0), Vector3(e * 0.0462, 0.0, 0.215))
		s.text(PAPER, "OXBOW", 0.015, Vector3.ZERO, 0.066)
		s.at = was
	s.level = FineSolid.ALL
	# The grip with its trigger, and the battery it stands on.
	s.box(Transform3D(Basis(Vector3.RIGHT, -0.16), Vector3(0, -0.095, 0.214)), Vector3(0.0165, 0.070, 0.021), "rubber", 0.013, 2)
	s.box(Transform3D(Basis(Vector3.RIGHT, -0.10), Vector3(0, -0.056, 0.186)), Vector3(0.0075, 0.017, 0.008), "#b01714:0.45:0.0:0.6", 0.005)
	s.box(Vector3(0, -0.168, 0.214), Vector3(0.036, 0.012, 0.052), PAINT, 0.009, 2)
	s.box(Vector3(0, -0.203, 0.212), Vector3(0.039, 0.025, 0.060), DARK, 0.010, 2)
	s.level = FineSolid.NEAR
	for i in 4:
		s.box(Vector3(-0.0110 + i * 0.0075, -0.198, 0.2730), Vector3(0.0024, 0.0030, 0.0008), "#1fae3f:0.2" if i < 3 else "#2a3a2e:0.4", 0.0)
	s.box(Vector3(0, -0.206, 0.1515), Vector3(0.018, 0.008, 0.0010), "#c79a12:0.45:0.0:0.6", 0.002)
	s.level = FineSolid.ALL
	_fist(s, Vector3(0, -0.092, 0.214), Vector3(0, 1, 0.16), Vector3(0.45, 0, 0.9), 0.021)
	# The other hand steadies it from below, right behind the nose.
	_fist(s, Vector3(0, 0, 0.140), Vector3(0, 0, 1), Vector3(-0.35, -0.94, 0), 0.042)
