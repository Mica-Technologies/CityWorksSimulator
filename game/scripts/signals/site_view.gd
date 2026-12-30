class_name SiteView
extends Node3D
## One intersection's hardware in the scene. Each pole is its own node, so it can be knocked down.
## Lamps are drawn by one material for the site, which takes what is lit as a list.

const MAX := 160

var site: SignalSite
var poles: Array[Node3D] = []
var head_at: Array[Vector3] = []        # the middle of each head, for reaching it
var ped_at: Array[Vector3] = []         # and of each pedestrian head
var sensor_at := {}                     # by device that watches the traffic: {at, out}
var puck_at := {}                       # by detector: the lid in the road
var button_at: Array[Vector3] = []
var speaking: Array[int] = []           # the push buttons that make themselves heard
var _kept := {}                         # the shapes of each pole and wire: [what they were made from, the mesh, that of the lenses]
var _old := {}
var _pilots: Array = []                 # the lamp of each push button: [what is drawn near by, phase, head, lit]
var uses := {}                          # the things to point at, by name, for the walk-through
var _mat: ShaderMaterial
var _lit := PackedFloat32Array()
var _kind := PackedFloat32Array()      # what each lamp is, for the shader: LampKind.code
var _hot := PackedFloat32Array()       # how hot the filament of a bulb is
var _glow := PackedFloat32Array()      # and what is seen of it: as _lit, but a bulb takes a moment
var _wrong: Array[String] = []         # what was wrong with each lamp when that was worked out
var _losing := {}
var _calm := false                      # whether less flashing was asked for when that was worked out
var _fades: Array[int] = []             # bulbs that are neither quite lit nor quite dark
var _digits := PackedFloat32Array()
var _count_of: Array[int] = []          # the pedestrian heads that are up
var _key := "galv"
var _steel := ""                    # what its poles are of, but for new ones: see MastWork
var crane: CraneTruck = null
var _look := {}
var _rng := RandomNumberGenerator.new()
var _t := 0.0
var _todo := 0                           # poles still to put up, when they go up a piece at a time
var _waits := false                      # in the middle of one, until the next frame
var _hurry := false
var _from := 0

signal _go_on

const PIECE := 700                       # microseconds, and then the piece in hand is finished
var _boards: Array = []                  # a portable stop sign for each approach: [node, what to point at, ghost]


## Far away it goes up a pole at a time, by `more`: a whole intersection at once is a frame everybody notices.
## `before`: the one it takes the place of. What has not changed since is taken over from there.
func _init(s: SignalSite, slowly := false, before: SiteView = null) -> void:
	site = s
	if before:
		_old = before._kept
	_mat = Hardware.lenses_of(s.d.style == "span" and Wind.on)
	_rng.seed = s.id * 31 + 5
	_lit.resize(MAX)
	_glow.resize(MAX)
	_kind.resize(MAX)
	_hot.resize(MAX)
	_hot.fill(Filament.COLD)
	set_process(false)
	_digits.resize(MAX)
	_digits.fill(-1.0)
	build()
	if not slowly:
		complete()


func build() -> void:
	if _waits:
		complete()
	for c in get_children():
		c.queue_free()
	poles.clear()
	head_at.clear()
	button_at.clear()
	_count_of.clear()
	speaking.clear()
	_pilots.clear()
	_boards.clear()
	head_at.resize(site.d.heads.size())
	button_at.resize(site.d.peds.size())
	ped_at.resize(site.d.peds.size())
	var d := site.d
	var made := SignalSite.generation(site.id, d)
	var old := made == 0
	_rng.seed = site.id * 77 + 5
	crane = null
	_steel = {"galvanized": "galv", "black": "black", "ornamental": "black", "post": "green" if d.era > 0.5 else "alu", "span": "galv", "west": "galv"}[d.style]
	_key = _steel
	_look = {
		"plate": _plates(site.id, d),
		"visor": "cut" if old or d.style == "post" else "tunnel",
		"walk": walk_style(site.id)}
	# Its housings, by how long ago all this was put up. What each of them has been through comes with each.
	_look.merge(Housings.casing(site.id, d))
	var whole := Housings.state(site.id, d, "pipes")
	_look.age = whole.age
	_look.wear = whole.wear
	_look.tee = HeadMounts.tees(site.id, whole.age)
	if _look.walk == "crate" and whole.years < 10:
		_look.walk = "hood"          # nobody has put up a lattice for a while
	# The pipes to the heads on poles are painted like these, or left bare where the poles are.
	_look["arms"] = "galv" if _key in ["galv", "alu"] and hash("%d bare" % site.id) % 100 < 35 else _look.body
	_lamp_kinds()
	for i in mini(site.lamps.size(), MAX):
		_hot[i] = 1.0 if site.lit(i) else Filament.COLD
	# Dark until something says otherwise: a list that was never sent is full of noughts, and they would be shown.
	_mat.set_shader_parameter("lit", _glow)
	_mat.set_shader_parameter("digits", _digits)
	_todo = d.poles.size()


## Goes on putting it up for a millisecond or so. True when there is nothing left to put up.
func more() -> bool:
	_from = Time.get_ticks_usec()
	if _task >= 0:
		if not _hurry and not WorkerThreadPool.is_task_completed(_task):
			return false
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
	if _waits:
		_waits = false
		_go_on.emit()
	elif _todo > 0:
		_next()
	return _todo == 0 and not _waits


## A pole with all that hangs on it, and after the last one what belongs to all of them.
func _next() -> void:
	await _pole(site.d.poles.size() - _todo)
	if _todo > 1:
		_todo -= 1
		return
	if site.d.style == "span":
		await _spans()
	if not site.masts.is_empty() or MastWork.surveying == site.id or not site.crane.is_empty():
		if is_inside_tree():
			MastView.rest(self)
		else:
			ready.connect(MastView.rest.bind(self), CONNECT_ONE_SHOT)
	_todo = 0
	if site.sees == "puck":
		# The road can be felt for only once this is in the world.
		if is_node_ready():
			_pucks()
		else:
			ready.connect(_pucks, CONNECT_ONE_SHOT)
	update()


func complete() -> void:
	_hurry = true
	while not more():
		pass
	_hurry = false


## Between two pieces of a pole: a big mast arm takes far more than one frame can spare.
func _breath() -> void:
	if not _hurry and Time.get_ticks_usec() - _from > PIECE:
		_waits = true
		await _go_on


## The shapes of a pole or a wire from the signal that was here before, if they would come out the same.
func _again(what: String, plan: Array[Callable]) -> bool:
	var parts := [Wind.on]
	for c in plan:
		parts.append(c.get_method())
		# Not what they are drawn into, which is another one each time.
		parts.append(c.get_bound_arguments().filter(func(v: Variant) -> bool: return not v is Object))
	var key := hash(parts)
	_kept[what] = [key, null, null]
	if not _old.has(what) or _old[what][0] != key or _old[what][1] == null:
		return false
	_kept[what] = _old[what]
	return true


var _task := -1

## The mesh of all that is on the list. Most of the work of a signal is in this, thousands of corners at a time, so it
## is done on another thread unless somebody is waiting for it.
func _drawn(plan: Array[Callable]) -> ArrayMesh:
	var out := []
	if _hurry:
		_draw_all(plan, out)
	else:
		_task = WorkerThreadPool.add_task(First.of("signal", _draw_all.bind(plan, out)))
		_waits = true
		await _go_on
	return Hardware.mesh_of(out)


static func _draw_all(plan: Array[Callable], out: Array) -> void:
	var kit := {}
	for c in plan:
		c.call(kit)
	out.append_array(Hardware.surfaces(kit))


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)


func _pole(pi: int) -> void:
	var d := site.d
	var p: Dictionary = d.poles[pi]
	var root := Node3D.new()
	root.position = Vector3(p.p[0], p.p[1], p.p[2])
	add_child(root)
	poles.append(root)
	if site.fallen.has(pi) and site.fallen[pi].stage == 2:
		_stump(root, pi)
		return
	var step := MastWork.at(site, pi)
	if step in [MastWork.CUT, MastWork.BARE]:
		var there := MastWork.place(p) - MastWork.was(p) + Vector3(0, 0.4, 0)
		if step == MastWork.BARE:
			MastView.corner(self, root, there, pi)
		for hi: int in MastWork.heads(site, pi):
			head_at[hi] = root.position + Vector3(0, 6, 0)
		return
	var armless := MastWork.armless(site, pi)
	_key = MastWork.steel(site, pi, _steel)
	var plan: Array[Callable] = []   # what it is made of: drawn all at once, on another thread
	var lens := SurfaceTool.new()
	lens.begin(Mesh.PRIMITIVE_TRIANGLES)
	lens.set_custom_format(0, SurfaceTool.CUSTOM_RGBA_FLOAT)
	var lenses := 0
	var h: float = p.get("h", 3.2)
	var r := 0.16
	var slim := Vector3.ZERO         # a pole that gets thinner: at its foot, at its top, and how high that is
	var held := HeadMounts.on(site.id, d, pi, site.sensors.any(func(q: Dictionary) -> bool: return q.pole == pi))
	match p.kind:
		"mast":
			var longest := 0.0
			for a: Dictionary in p.arms:
				longest = maxf(longest, a.len)
			r = clampf(0.13 + longest * 0.0045, 0.15, 0.21)
			if d.style == "ornamental":
				plan.append(Hardware.pole.bind(_key, 6.6, 0.125, 0.10, false))
				plan.append(Hardware.ornamental_base.bind(_key))
				plan.append(Hardware.tube.bind(_key, [Vector3(0, 6.6, 0), Vector3(0, 6.75, 0)], [0.06, 0.13], 12))
				plan.append(Hardware.tube.bind("globe", [Vector3(0, 6.75, 0), Vector3(0, 6.95, 0), Vector3(0, 7.25, 0), Vector3(0, 7.45, 0)], [0.12, 0.2, 0.19, 0.08], 12))
				plan.append(Hardware.tube.bind(_key, [Vector3(0, 7.45, 0), Vector3(0, 7.55, 0), Vector3(0, 7.72, 0)], [0.10, 0.06, 0.012], 10))
				_lamp(root, Vector3(0, 7.1, 0), 30.0, 11.0)
				r = 0.115
			elif d.style == "west":
				var dir := _inward(p)
				r = clampf(0.13 + longest * 0.0035, 0.15, 0.19)
				if p.get("lum", false):
					plan.append(Hardware.pole.bind(_key, 10.7, r, 0.10))
					slim = Vector3(r, 0.10, 10.7)
					plan.append(Hardware.tube.bind(_key, [Vector3(0, 10.3, 0), dir * 1.5 + Vector3(0, 10.95, 0), dir * 3.4 + Vector3(0, 11.15, 0)], [0.055, 0.045, 0.032], 8))
					var f := Transform3D(Basis.looking_at(dir, Vector3.UP), dir * 3.7 + Vector3(0, 11.14, 0))
					plan.append(Hardware.box.bind("galv", f, Vector3(0.13, 0.045, 0.32)))
					plan.append(Hardware.box.bind("globe", f * Transform3D(Basis.IDENTITY, Vector3(0, -0.048, -0.06)), Vector3(0.10, 0.006, 0.20)))
					_lamp(root, dir * 3.7 + Vector3(0, 10.75, 0), 34.0, 14.0)
				else:
					plan.append(Hardware.pole.bind(_key, h, r, r * 0.8))
			elif p.get("lum", false):
				plan.append(Hardware.pole.bind(_key, 9.6, r, 0.09))
				slim = Vector3(r, 0.09, 9.6)
				var dir := _inward(p)
				plan.append(Hardware.tube.bind(_key, [Vector3(0, 9.3, 0), dir * 1.2 + Vector3(0, 9.9, 0), dir * 2.8 + Vector3(0, 10.1, 0)], [0.045, 0.04, 0.03], 8))
				var f := Transform3D(Basis.looking_at(dir, Vector3.UP), dir * 3.1 + Vector3(0, 10.09, 0))
				plan.append(Hardware.box.bind("galv", f, Vector3(0.13, 0.045, 0.32)))
				plan.append(Hardware.box.bind("globe", f * Transform3D(Basis.IDENTITY, Vector3(0, -0.048, -0.06)), Vector3(0.10, 0.006, 0.20)))
				_lamp(root, dir * 3.1 + Vector3(0, 9.7, 0), 34.0, 14.0)
			else:
				plan.append(Hardware.pole.bind(_key, h, r, r * 0.72))
		"strain":
			if _rng.randf() < 0.35:
				plan.append(Hardware.tube.bind("wood", [Vector3(0, -0.5, 0), Vector3(0, 10.6, 0)], [0.17, 0.115], 14))
				slim = Vector3(0.17, 0.115, 10.6)
			else:
				plan.append(Hardware.pole.bind("galv", 9.1, 0.17, 0.11))
				slim = Vector3(0.17, 0.11, 9.1)
		"bike":
			# A pipe set in the walk beside the path.
			r = 0.045
			plan.append(Hardware.tube.bind("galv", [Vector3(0, -0.4, 0), Vector3(0, h, 0), Vector3(0, h + 0.02, 0)], [r, r, 0.02], 12))
			plan.append(Hardware.tube.bind("galv", [Vector3(0, -0.05, 0), Vector3(0, 0.05, 0), Vector3(0, 0.07, 0)], [0.075, 0.075, 0.05], 12))
		"post", "pedestal":
			var has_head := false
			for q: Dictionary in d.heads:
				has_head = has_head or (q.get("pole", -1) == pi and q.mount == "post")
			h = 4.35 if has_head else 3.1
			if HeadMounts.framed(d, pi):
				h += HeadMounts.RAISED - 0.09
			if held.any(func(m: Dictionary) -> bool: return m.kind == "top"):
				h = HeadMounts.TOP
			r = 0.057
			plan.append(Hardware.pedestal.bind("alu" if _key == "galv" else _key, h))
	for ai in p.arms.size():
		await _breath()
		if not armless:
			_arm(root, plan, p, p.arms[ai], r)
	for i in site.sensors.size():
		if site.sensors[i].pole == pi and not armless and not site.sensors[i].has("wire"):
			_sensor(root, plan, i, r if slim == Vector3.ZERO else lerpf(slim.x, slim.y, clampf((site.sensors[i].at.y - root.position.y) / slim.z, 0.0, 1.0)))
	# Bolts and bands are bare steel where the pole has some already. Elsewhere they are painted with the rest.
	var steel: String = "galv" if _key in ["galv", "alu"] or (p.kind in ["mast", "strain"] and d.style != "ornamental") else _look.arms
	var hang := {"arms": _look.arms, "tee": _look.tee, "steel": steel, "banded": p.kind in ["mast", "strain"], "age": _look.age, "wear": _look.wear}
	var bands := {}
	var framed := HeadMounts.framed(d, pi)
	if framed:
		hang.arms = _look.body
	var frames := []
	var tall := []
	for hi in d.heads.size():
		var q: Dictionary = d.heads[hi]
		if q.mount == "span" or int(q.pole) != pi:
			continue
		await _breath()
		var fwd := Vector3(q.h[0], 0, q.h[1])
		var frame := Transform3D(Basis.looking_at(-fwd, Vector3.UP), Vector3.ZERO)
		if SignalSite.is_bike(q):
			_bike_head(root, plan, lens, hi, frame, fwd, r)
			lenses += 1
			continue
		if q.mount == "post":
			# Beside the pole, held by two short pipes.
			frame = HeadMounts.beside(d, q, r)
			if framed:
				frames.append(frame)
				tall.append(Hardware.layout(q.type)[0].y + Hardware.SECTION / 2.0)
			else:
				plan.append(Hardware.side_mount.bind(frame, hang, r))
			if hang.banded:
				for y: float in [HeadMounts.SIGNAL_PIPE, -HeadMounts.SIGNAL_PIPE]:
					bands[q.y + y - 0.024] = true
					bands[q.y + y + 0.024] = true
		else:
			var a: Dictionary = p.arms[int(q.arm)]
			var y: float = Hardware.swept_y(q.u, a.len, a.y) if d.style == "ornamental" else a.y
			var on := Vector3(a.dir[0], 0, a.dir[1]) * float(q.u) + Vector3(0, y, 0)
			if armless:
				head_at[hi] = root.position + on
				_rng.randf()
				continue
			frame.origin = on - fwd * 0.30
			var spots := Hardware.layout(q.type)
			var along := Vector3(a.dir[0], 0, a.dir[1])
			var thick: float = Hardware.arm_thick(d.style == "ornamental", q.u, a.len)
			plan.append(Hardware.hanger.bind("galv" if _key == "galv" else "black", frame, on, thick, along, spots[0].y + 0.20, spots[-1].y - 0.20))
		var turn: float = site.turned.get(hi, 0.0) + HeadSwap.off(site, hi)
		frame.basis = frame.basis.rotated(Vector3.UP, turn + _rng.randf_range(-0.02, 0.02))
		var look := _look.duplicate()
		look.steel = steel
		look.plate = plate(site.id, d, q)
		_as_it_is(look, hi)
		if not HeadSwap.gone(site, hi):
			plan.append(Hardware.head.bind(lens, frame, HeadSwap.type_at(site, hi), look, site.head_lamps[hi][0], 0.0))
			lenses += 1
		if Renewal.at(site, hi) > Renewal.TODO:
			var way := Vector3.UP
			if q.mount == "arm":
				var a: Dictionary = p.arms[int(q.arm)]
				way = -Vector3(a.dir[0], 0, a.dir[1])
			_beside(plan, lens, frame, hi, look, way)
		head_at[hi] = root.position + frame.origin
		_head_use(root, hi, frame, fwd)
	if framed:
		plan.append(Hardware.cluster.bind(frames, tall, Vector3.ZERO, _look, r))
	for m: Dictionary in held:
		var pj: int = m.pj
		var q: Dictionary = d.peds[pj]
		await _breath()
		var frame: Transform3D = m.frame
		var coat := {"body": Housings.state(site.id, d, "ped:%d" % pj).body}
		coat.merge(Housings.look(site.id, d, "ped:%d" % pj), false)
		HeadSwap.dress(site, -1 - pj, coat)
		var broken: String = coat.get("damage", "")
		frame.basis = frame.basis.rotated(Vector3.UP, HeadSwap.off(site, -1 - pj))
		if broken == "tilt":
			frame.basis = frame.basis * Basis(Vector3.BACK, 0.24) * Basis(Vector3.RIGHT, 0.12)
		if not HeadSwap.gone(site, -1 - pj):
			plan.append(Hardware.ped_head.bind(lens, frame, coat.body, site.ped_lamps[pj][0], _look.walk, walk_points(site.id), steel, coat))
			lenses += 1
			if Renewal.at(site, -1 - pj) > Renewal.TODO:
				_beside(plan, lens, frame, -1 - pj, coat, Vector3.UP)
			if broken == "crack":
				plan.append(Hardware.crack.bind(frame, "alu"))
		_count_of.append(pj)
		ped_at[pj] = root.position + frame.origin
		plan.append(Hardware.ped_mount.bind(m, hang, HeadMounts.thick(d, p, HeadMounts.UP)))
		if hang.banded:
			for y: float in ([-0.10, 0.10] if str(m.kind).begins_with("clamp") else [-0.318, -0.226, 0.226, 0.318]):
				bands[HeadMounts.UP + y] = true
		_ped_use(root, pj, frame)
		if q.get("button", false):
			# It stands square to the crosswalk, for whoever waits there, and its arrow points across.
			var out := PushButtons.looks(d, pj)
			var kind := site.button(pj)
			var mesh := ButtonArt.hang(root, kind, PushButtons.rightward(d, pj), out, r, PushButtons.age(site.id, d, pj, kind))
			_pilots.append([mesh, int(q.phase), pj, false])
			var b := Transform3D(Basis.looking_at(out, Vector3.UP), Vector3(0, kind.up, 0) + out * r)
			button_at[pj] = root.position + b.origin
			if kind.kind in PushButtons.SPEAKS and not site.fallen.has(pi):
				speaking.append(pj)
			_button_use(root, pj, b, kind)
	for y: float in bands:
		plan.append(Hardware.band.bind(steel, y, HeadMounts.thick(d, p, y)))
	await _breath()
	var mi := MeshInstance3D.new()
	var part := "pole%d" % pi
	if not _again(part, plan):
		_kept[part][1] = await _drawn(plan)
		if lenses > 0:
			_kept[part][2] = lens.commit()
	mi.mesh = _kept[part][1]
	# On the lowest setting a pole goes once it is thinner than a dot on the screen. What is lit on it stays.
	mi.visibility_range_end = 900.0 if GameState.quality > 0 else (350.0 if mi.mesh.get_aabb().end.y < 5.0 else 550.0)
	root.add_child(mi)
	await _breath()
	if lenses > 0:
		_show_lenses(root, _kept[part][2])
	if site.fallen.has(pi):
		root.basis = lying(p, site.fallen[pi].way)
		root.position.y += 0.22
		_fallen_use(root, pi)
	else:
		if d.style == "west" and p.kind == "mast":
			_pull_box(root, pi)
		else:
			_handhole(root, pi, r)
		if step >= MastWork.OLD:
			MastView.corner(self, root, Vector3(0, 1.15, 0), pi)
		elif MastWork.surveying == site.id and site.masts.is_empty() and p.kind == "mast":
			var u := Usable.make(root, Vector3(0, 1.3, 0), Vector3(0.6, 1.0, 0.6), "")
			uses["mast:%d" % pi] = u
			u.reach = 3.0
			MastView.measure(self, u, pi)
		var body := StaticBody3D.new()
		body.collision_layer = 2
		var cs := CollisionShape3D.new()
		var cy := CylinderShape3D.new()
		cy.radius = maxf(r, 0.1)
		cy.height = 5.0
		cs.shape = cy
		cs.position.y = 2.5
		body.add_child(cs)
		body.set_meta("pole", pi)
		root.add_child(body)


## Puts into the look of a signal's heads what one of them is like by now.
func _as_it_is(look: Dictionary, hi: int) -> void:
	for k: String in ["case", "door", "shade"]:
		look.erase(k)
	look.merge(Housings.look(site.id, site.d, "head:%d" % hi), true)
	HeadSwap.dress(site, hi, look)


## A bicycle face strapped to the front of its pipe, with the sign that says whose it is.
func _bike_head(root: Node3D, plan: Array[Callable], lens: SurfaceTool, hi: int, frame: Transform3D, fwd: Vector3, r: float) -> void:
	var q: Dictionary = site.d.heads[hi]
	var big: bool = q.type == "bike20"
	frame.origin = Vector3(0, q.y, 0) - fwd * (r + (0.135 if big else 0.10))
	for y: float in ([0.3, -0.3] if big else [0.15, -0.15]):
		plan.append(Hardware.box.bind("galv", Transform3D(frame.basis, Vector3(0, float(q.y) + y, 0) - fwd * 0.02), Vector3(0.05, 0.012, r + 0.015)))
	plan.append(Hardware.bike_head.bind(lens, frame, q.type, _look.body, site.head_lamps[hi][0]))
	if big:
		var s := Node3D.new()
		SignArt.bike(s, "R10-40a")
		s.transform = Transform3D(Basis.looking_at(fwd, Vector3.UP), Vector3(0, float(q.y), 0) - frame.basis.x * 0.34 - fwd * 0.06)
		root.add_child(s)
		plan.append(Hardware.box.bind("galv", Transform3D(frame.basis, Vector3(0, float(q.y), 0) - frame.basis.x * 0.2 - fwd * 0.05), Vector3(0.2, 0.012, 0.004)))
	head_at[hi] = root.position + frame.origin
	_head_use(root, hi, frame, fwd)


## How a pole lies after it has fallen toward `way`, or part of the way down for `f` below 1. It rolls
## as it goes, so that its arms end flat on the road or in the air and not under it.
static func lying(p: Dictionary, way: float, f := 1.0) -> Basis:
	var fall := Vector3(-sin(way), 0, cos(way))
	var roll := 0.0
	var least := 99.0
	for i in 72:
		var t := (i - 36) * TAU / 72.0
		if absf(t) < least and p.arms.all(func(a: Dictionary) -> bool: return Vector3(a.dir[0], 0, a.dir[1]).rotated(Vector3.UP, t).dot(fall) < 0.03):
			least = absf(t)
			roll = t
	return Basis(Vector3(cos(way), 0, sin(way)), 1.50 * f) * Basis(Vector3.UP, roll * f)


## Knocks a pole over while you watch. What is left is drawn when it is down.
func topple(pi: int) -> void:
	var root := poles[pi]
	for c in root.get_children():
		if c is StaticBody3D:
			c.queue_free()
	var p: Dictionary = site.d.poles[pi]
	var way: float = site.fallen[pi].way
	var y := root.position.y
	var t := create_tween()
	t.tween_method(func(f: float) -> void:
		root.basis = lying(p, way, f)
		root.position.y = y + 0.22 * f, 0.0, 1.0, 1.5 if p.kind == "mast" else 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.tween_callback(func() -> void:
		_noise("fall", root.global_position)
		_noise("zap", root.global_position))
	for b: Array in [[0.965, 0.10], [1.0, 0.09]]:
		t.tween_method(func(f: float) -> void: root.basis = lying(p, way, f), 1.0 if b[0] < 1.0 else 0.965, b[0], b[1])
	t.tween_callback(func() -> void: _fallen_use(root, pi))


func _show_lenses(root: Node3D, m: ArrayMesh) -> MeshInstance3D:
	var li := MeshInstance3D.new()
	li.mesh = m
	li.material_override = _mat
	li.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	li.visibility_range_end = 1100.0
	root.add_child(li)
	return li


func _inward(p: Dictionary) -> Vector3:
	return (site.at - Vector3(p.p[0], site.at.y, p.p[2])).normalized()


func _lamp(root: Node3D, at: Vector3, reach: float, energy: float) -> void:
	var holder := World.street_lamps()
	var l := OmniLight3D.new()
	l.position = at
	l.omni_range = reach
	l.light_energy = energy
	l.light_color = Color(1.0, 0.86, 0.68)
	l.distance_fade_enabled = true
	l.distance_fade_begin = 170.0
	l.distance_fade_length = 60.0
	holder.add_child(l)
	root.add_child(holder)


## The plates of a signal, and what one of its heads has.
static func _plates(id: int, d: Dictionary) -> String:
	var made := SignalSite.generation(id, d)
	return "none" if d.style == "post" or (made == 0 and id % 5 < 2) else ("border" if made == 2 else "plain")


## What is behind a head when it is as it should be. Heads that share a hanger have no room for plates beside each other.
static func plate(id: int, d: Dictionary, q: Dictionary) -> String:
	return _plates(id, d) if room(d, q) else "none"


## Whether there is room for a plate behind a head at all.
static func room(d: Dictionary, q: Dictionary) -> bool:
	if q.mount == "span" and HeadMounts.cluster(d, q).size() > 1:
		return false
	return q.mount != "post" or d.style == "west"


## Whether a head has a plate behind it.
static func plated(d: Dictionary, q: Dictionary) -> bool:
	var old := SignalSite.generation(int(d.id), d) == 0
	return d.style != "post" and not (old and int(d.id) % 5 < 2) and HeadMounts.cluster(d, q).size() < 2 and (q.mount != "post" or d.style == "west")


## What is in front of the pedestrian heads of a signal: nothing on most, a short hood on nearly as many, and on one in
## six a lattice of slats. All the heads of one signal were bought together. A map may have other shares.
static func walk_style(id: int) -> String:
	return PushButtons.pick("heads", "%d walk" % id)


## Whether the symbols of its pedestrian heads are made of single lamps that one can count from near by: on one in four.
static func walk_points(id: int) -> bool:
	return hash("%d points" % id) % 100 < 25


func _arm(root: Node3D, plan: Array[Callable], p: Dictionary, a: Dictionary, r: float) -> void:
	var d := site.d
	var dir := Vector3(a.dir[0], 0, a.dir[1])
	if d.style == "ornamental":
		plan.append(Hardware.swept_arm.bind(_key, dir, a.len, a.y, r))
	else:
		plan.append(Hardware.arm.bind(_key, dir, a.len, a.y, r * 0.85, d.style == "black"))
	# Toward the traffic it faces.
	var fwd := Vector3.ZERO
	for ap: Dictionary in d.approaches:
		# Both ways past a hybrid beacon have one phase: an arm there is for those who have its pole on their right.
		if int(ap.phase) == int(a.phase) and (not Hybrid.is_one(d) or float(ap.heading[1]) * a.dir[0] > float(ap.heading[0]) * a.dir[1]):
			fwd = Vector3(ap.heading[0], 0, ap.heading[1])
	if fwd == Vector3.ZERO:
		return
	# Two streets that come from opposite ways can have one phase: the heads on the arm say whose it is.
	for q: Dictionary in d.heads:
		if q.mount == "arm" and is_same(d.poles[int(q.pole)].arms[int(q.arm)], a):
			fwd = Vector3(q.h[0], 0, q.h[1])
			break
	var top := func(u: float) -> Transform3D:
		var y: float = Hardware.swept_y(u, a.len, a.y) if d.style == "ornamental" else a.y
		return Transform3D(Basis.looking_at(-fwd, Vector3.UP), dir * u + Vector3(0, y + 0.07, 0))
	if SignalSite.damped(site.id, d, a):
		# At the very tip on some, over the last head on others.
		var u: float = a.len - (0.12 if site.id % 2 else 0.75)
		plan.append(Hardware.damper.bind(dir * u + Vector3(0, a.y, 0), dir, 0.058))
	if "evp" in p.extras:
		plan.append(Hardware.evp.bind(top.call(a.len * 0.8)))
		_evp_use(root, int(a.phase), top.call(a.len * 0.8))
	# The street name, on the arm or on the pole: tools/world/names.mjs says where and how large.
	# A map from before that has it on the pole. One that says null wants none: the street is a ramp.
	var q: Dictionary = {}
	if a.has("sign"):
		q = a.sign if a.sign else {}
	elif a.get("street", "") and a == p.arms[0]:
		q = SignArt.spec(a.street, 6)
		q.merge({"u": -q.w / 2.0 - 0.2, "y": 5.35, "post": 1})
	if q:
		var s := Node3D.new()
		s.name = "Name%d" % int(a.phase)
		var before := 0.17
		if d.style == "west" and not q.has("post"):
			SignArt.lit_plate(s, q)
			before = 0.05
		else:
			SignArt.name_plate(s, q)
			if q.has("post"):
				before = 0.0
				# A flat bar from the pole along the top and the bottom of the plate.
				for y: float in [-1.0, 1.0]:
					plan.append(Hardware.box.bind("galv", Transform3D(Basis.looking_at(fwd, Vector3.UP), dir * float(q.u) * 0.5 + Vector3(0, float(q.y) + y * 0.13, 0)), Vector3(absf(q.u) * 0.5, 0.012, 0.006)))
		s.transform = Transform3D(Basis.looking_at(fwd, Vector3.UP), dir * float(q.u) + Vector3(0, float(q.y), 0) - fwd * before)
		root.add_child(s)
	# What hangs between two faces: CROSSWALK, STOP ON RED at a hybrid beacon.
	for b: Dictionary in a.get("boards", []):
		var n := Node3D.new()
		SignArt.bike(n, b.code)
		n.transform = Transform3D(Basis.looking_at(fwd, Vector3.UP), dir * float(b.u) + Vector3(0, a.y, 0) - fwd * 0.1)
		root.add_child(n)


func _spans() -> void:
	var d := site.d
	var tied := HeadMounts.tied(site.id)
	for wi in d.spans.size():
		var w := HeadMounts.wire(d, wi)
		var a: Vector3 = w.a
		var b: Vector3 = w.b
		var length: float = w.long
		var wire := func(u: float) -> Vector3: return HeadMounts.on_wire(w, u)
		# From a place on the wire straight down to the tether.
		var down := func(on: Vector3, u: float) -> Vector3: return Vector3(on.x, site.at.y + HeadMounts.tether(w, u), on.z)
		var beat := Wind.phase("%d wire %d" % [site.id, wi])
		# 1 in the middle of the wire and 0 at its poles.
		var give := func(u: float) -> float: return 4.0 * u / length * (1.0 - u / length)
		var parts: Array[Array] = []     # what it is made of, by what hangs together: [what draws it, its lenses, where it hangs]
		var strand: Array[Callable] = []
		var pts: Array = []
		var rs: Array = []
		for i in 17:
			pts.append(wire.call(length * i / 16.0))
			rs.append(0.011)
		strand.append(Hardware.tube.bind("cable", pts, rs, 6))
		# The cable to the heads is lashed along under it.
		var under: Array = []
		var thicker: Array = []
		for i in 17:
			under.append(wire.call(length * i / 16.0) - Vector3(0, 0.024 + 0.008 * (i % 2), 0))
			thicker.append(0.014)
		strand.append(Hardware.tube.bind("cable", under, thicker, 5))
		var on_it := func(v: Vector3) -> Array:
			return [v, 0.0, Vector4(give.call(clampf((v - a).dot((b - a) / length), 0.0, length)), 0.0, beat, beat)]
		parts.append([strand, null, on_it])
		var heads := PackedVector3Array()
		for hi in d.heads.size():
			var q: Dictionary = d.heads[hi]
			if q.mount != "span" or int(q.span) != wi:
				continue
			var group := HeadMounts.cluster(d, q)
			if group[0] != hi:
				continue
			var on: Vector3 = wire.call(float(q.u))
			var plan: Array[Callable] = []
			var lens := SurfaceTool.new()
			lens.begin(Mesh.PRIMITIVE_TRIANGLES)
			lens.set_custom_format(0, SurfaceTool.CUSTOM_RGBA_FLOAT)
			var frames := []
			var tall := []
			var loose := []                    # those that are not held below
			var foot := Vector3.INF            # where the strap to the tether begins
			for hj: int in group:
				await _breath()
				var o: Dictionary = d.heads[hj]
				var fwd := Vector3(o.h[0], 0, o.h[1])
				var frame := Transform3D(Basis.looking_at(-fwd, Vector3.UP), Vector3(on.x, site.at.y + HeadMounts.HEADS, on.z))
				frame.origin -= fwd * HeadMounts.around(d, o)
				frame.basis = frame.basis.rotated(Vector3.UP, float(site.turned.get(hj, 0.0)) + HeadSwap.off(site, hj) + _rng.randf_range(-0.05, 0.05))
				var look := _look.duplicate()
				look.steel = "galv"
				look.plate = plate(site.id, d, o)
				_as_it_is(look, hj)
				var type := HeadSwap.type_at(site, hj)
				var top := Hardware.layout(type)[0].y + Hardware.SECTION / 2.0
				# One that was hit still hangs from its pipe, and is out of its place below.
				look.held = Vector3(0, top, 0.075)
				var crooked: bool = look.get("damage", "") == "tilt"
				if HeadSwap.gone(site, hj) or crooked:
					loose.append(frames.size())
				if not HeadSwap.gone(site, hj):
					foot = (Hardware.slipped(frame, look.held) if crooked else frame) * Vector3(0, 0.02 - Hardware.low(type), 0.075)
					plan.append(Hardware.head.bind(lens, frame, type, look, site.head_lamps[hj][0], 0.0))
				if Renewal.at(site, hj) > Renewal.TODO:
					# On the side where the other one of the hanger is not.
					var other := Vector3.ZERO
					for hk: int in group:
						if hk != hj:
							other -= Vector3(d.heads[hk].h[0], 0, d.heads[hk].h[1])
					_beside(plan, lens, frame, hj, look, frame.basis.x * (-1.0 if frame.basis.x.dot(other) > 0.3 else 1.0))
				frames.append(frame)
				tall.append(top)
				head_at[hj] = frame.origin
				heads.append(frame.origin)
				_head_use(self, hj, frame, fwd)
			if group.all(func(h: int) -> bool: return HeadSwap.gone(site, h)):
				lens = null
			var side: Vector3 = (frames[0] as Transform3D).basis.z if group.size() == 1 else Vector3.ZERO
			if group.size() == 1:
				plan.append(Hardware.tube.bind(_look.body, [frames[0] * Vector3(0, tall[0] - Hardware.INTO, 0.075), on + side * 0.075], [0.022, 0.022], 8))
			else:
				plan.append(Hardware.cluster.bind(frames, tall, on, _look, 0.034, loose))
				foot = Vector3(on.x, site.at.y + HeadMounts.HEADS - tall.max() - Hardware.UNDER + 0.03, on.z) if loose.size() < group.size() else Vector3.INF
			var level: Basis = (frames[0] as Transform3D).basis
			plan.append(Hardware.box.bind("galv", Transform3D(level, on + side * 0.04), Vector3(0.05, 0.05, 0.06)))
			for x: float in [-0.03, 0.03]:
				plan.append(Hardware.box.bind("galv+", Transform3D(level, on + side * 0.04 + level * Vector3(x, 0.062, 0)), Vector3(0.008, 0.014, 0.008)))
			if tied and foot != Vector3.INF:
				var tie: Vector3 = down.call(on, float(q.u))
				plan.append(Hardware.strap.bind("black" if _look.body == "black" else "galv", foot, tie + side * 0.075 - Vector3(0, 0.055, 0), level.z))
				plan.append(Hardware.tether_clamp.bind(tie, level, side * 0.075))
			# Some of the cable hangs in a loop beside the hanger, and goes in from there.
			var ring: Array = []
			var thin_: Array = []
			var along := (b - a) / length
			for i in 9:
				var turn := TAU * i / 8.0
				ring.append(on + along * (0.17 + 0.11 * sin(turn)) + side * 0.02 + Vector3(0, -0.135 + 0.11 * cos(turn), 0))
				thin_.append(0.008)
			ring.append(on + side * 0.075 - Vector3(0, 0.22, 0))
			thin_.append(0.008)
			plan.append(Hardware.tube.bind("cable", ring, thin_, 5))
			var bounce: float = give.call(float(q.u))
			# Tied together they swing together, and least by the poles. A cluster is heavy, and slower.
			var slow := 1.0 if group.size() == 1 else 1.8
			var how := Vector4(bounce, Wind.TIED * bounce, beat, beat) if tied else Vector4(bounce, 1.0 if group.size() == 1 else 0.8, Wind.phase("%d swing %d" % [site.id, hi]), beat)
			parts.append([plan, lens, [on, DROP if tied else (on.y - site.at.y - HeadMounts.HEADS) * slow, how]])
		for i in site.sensors.size():
			var eye: Dictionary = site.sensors[i]
			if not eye.has("wire") or eye.wire[0] != wi:
				continue
			var u: float = eye.wire[1]
			var on: Vector3 = wire.call(u)
			var g: float = give.call(u)
			parts.append([_wire_eye(i, on, down.call(on, u) if tied else Vector3.INF), null, [on, DROP if tied else 1.6, Vector4(g, Wind.TIED * g if tied else 1.0, beat if tied else Wind.phase("%d eye %d" % [site.id, i]), beat)]])
			heads.append(eye.at)
		for ap: Dictionary in d.approaches:
			var spot := HeadMounts.sign_at(d, ap)
			if not spot.is_empty() and spot[0] == wi:
				var on: Vector3 = wire.call(spot[1])
				_wire_sign(on, Vector3(ap.heading[0], 0, ap.heading[1]), int(ap.leg), down.call(on, spot[1]) if tied else Vector3.INF, give.call(spot[1]), beat, heads)
		if tied and not heads.is_empty():
			var line: Array[Callable] = []
			var low: Array = []
			var thin: Array = []
			for i in 13:
				low.append(down.call(a.lerp(b, i / 12.0), length * i / 12.0))
				thin.append(0.004)
			line.append(Hardware.tube.bind("cable", low, thin, 5))
			var below := func(v: Vector3) -> Array:
				var u := clampf(((v - a) * Vector3(1, 0, 1)).dot((b - a) / length), 0.0, length)
				var g: float = give.call(u)
				return [wire.call(u), DROP, Vector4(g, Wind.TIED * g, beat, beat)]
			parts.append([line, null, below])
		await _breath()
		var root := Node3D.new()
		add_child(root)
		var part := "wire%d" % wi
		var made: Array[Callable] = []
		for q: Array in parts:
			made.append_array(q[0])
		if not _again(part, made):
			var out := []
			var lit := []
			if _hurry:
				_draw_span(parts, out, lit)
			else:
				_task = WorkerThreadPool.add_task(First.of("signal", _draw_span.bind(parts, out, lit)))
				_waits = true
				await _go_on
			_kept[part][1] = Hardware.mesh_of(out)
			if not lit.is_empty():
				var m := ArrayMesh.new()
				m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, lit, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT | (Wind.FORMAT if Wind.on else 0))
				_kept[part][2] = m
		var mi := MeshInstance3D.new()
		mi.mesh = _kept[part][1]
		root.add_child(mi)
		Wind.watch(mi, heads)
		await _breath()
		if _kept[part][2]:
			Wind.watch(_show_lenses(root, _kept[part][2]), heads)


## What watches the traffic from the wire at `on`: on a long light strap, which goes on down to the tether at `tie` if there is one.
func _wire_eye(i: int, on: Vector3, tie: Vector3) -> Array[Callable]:
	var plan: Array[Callable] = []
	var q: Dictionary = site.sensors[i]
	var way: Vector3 = q.out
	var f := Transform3D(Basis.looking_at(way.rotated(Vector3.UP, 0.62 if q.bad == "aim" else 0.0), Vector3.UP), q.at)
	var level := Basis.looking_at(way, Vector3.UP)
	f.basis = f.basis * Basis(Vector3.RIGHT, 0.22 if q.bad == "aim" else -0.16)
	var held := Vector3(on.x, q.at.y, on.z)
	if q.type != "motion":
		# A radar turns on a pipe that comes down from the wire as those of the heads do, and a strap goes on from its foot.
		var foot: Vector3 = held - Vector3(0, Sensors.PANEL[q.type] + 0.05, 0)
		plan.append(Hardware.tube.bind("galv", [foot, on + Vector3(0, 0.05, 0)], [0.022, 0.022], 8))
		plan.append(Hardware.box.bind("galv", Transform3D(level, on), Vector3(0.05, 0.05, 0.05)))
		if tie != Vector3.INF:
			plan.append(Hardware.box.bind("galv", Transform3D(level, foot + Vector3(0, 0.02, 0)), Vector3(0.027, 0.018, 0.027)))
			plan.append(Hardware.strap.bind("galv", foot + Vector3(0, 0.02, 0), tie - Vector3(0, 0.055, 0), way))
			plan.append(Hardware.tether_clamp.bind(tie, level, Vector3.ZERO))
		plan.append(Sensors.draw.bind(q, int(site.d.detection.make), f, held, "galv"))
		sensor_at[i] = {"at": q.at, "out": way}
		_sensor_use(self, i, q.at)
		return plan
	var end := tie - Vector3(0, 0.055, 0) if tie != Vector3.INF else held - Vector3(0, 0.25, 0)
	plan.append(Hardware.strap.bind("galv", on + Vector3(0, 0.05, 0), end, way))
	plan.append(Hardware.box.bind("galv", Transform3D(level, on), Vector3(0.032, 0.030, 0.022)))
	if tie != Vector3.INF:
		plan.append(Hardware.tether_clamp.bind(tie, level, Vector3.ZERO))
	plan.append(Hardware.box.bind("galv", Transform3D(level, held), Vector3(0.030, 0.040, 0.014)))
	plan.append(Sensors.draw.bind(q, int(site.d.detection.make), f, held, "galv"))
	# Its cable comes down from the wire in a loop, and goes in at the back.
	var out := level.x * 0.16
	plan.append(Hardware.tube.bind("cable", [on + level.x * 0.02 - Vector3(0, 0.02, 0), on + out - Vector3(0, 0.10, 0), on.lerp(held, 0.6) + out * 0.9, held + out - Vector3(0, 0.12, 0), held + level.x * 0.08 - Vector3(0, 0.17, 0), f * Vector3(0.02, -0.04, 0.10)], [0.007, 0.007, 0.007, 0.007, 0.007, 0.007], 5))
	sensor_at[i] = {"at": q.at, "out": way}
	_sensor_use(self, i, q.at)
	return plan


## NO TURN ON RED on a bracket under the wire, for whoever drives toward `fwd`. `tie`: where the tether is below it, if there is one,
## `give` and `beat`: how much of the bounce of the wire it takes, and when. `heads`: what somebody works on up there.
func _wire_sign(on: Vector3, fwd: Vector3, leg: int, tie: Vector3, give: float, beat: float, heads: PackedVector3Array) -> void:
	var n := Node3D.new()
	n.name = "Sign%d" % leg
	var kit := {}
	var low := HeadMounts.SIGN_UNDER + HeadMounts.SIGN.y
	Hardware.box(kit, "galv", Transform3D(Basis.IDENTITY, Vector3(0, -0.02, 0)), Vector3(0.04, 0.045, 0.03))
	for x: float in [-0.15, 0.15]:
		Hardware.box(kit, "galv", Transform3D(Basis.IDENTITY, Vector3(x, -low / 2.0 - 0.04, -0.012)), Vector3(0.012, low / 2.0 - 0.06, 0.003))
	Hardware.box(kit, "galv", Transform3D(Basis.IDENTITY, Vector3(0, -0.10, -0.012)), Vector3(0.165, 0.012, 0.004))
	if tie != Vector3.INF:
		Hardware.strap(kit, "galv", Vector3(0, -low + 0.20, -0.012), Vector3(0, tie.y - on.y - 0.055, -0.012), Vector3.BACK)
		Hardware.tether_clamp(kit, Vector3(0, tie.y - on.y, 0), Basis.IDENTITY, Vector3(0, 0, -0.012))
	var mi := MeshInstance3D.new()
	mi.mesh = Hardware.commit(kit)
	mi.visibility_range_end = 260.0
	n.add_child(mi)
	var face := SignBoard.sign_("R10-11a", HeadMounts.SIGN)
	face.position.y = -HeadMounts.SIGN_UNDER - HeadMounts.SIGN.y / 2.0
	n.add_child(face)
	n.transform = Transform3D(Basis.looking_at(fwd, Vector3.UP), on)
	add_child(n)
	if Wind.on:
		face.material_override = SignBoard.hanging()
		Wind.swing_on_wire(n, DROP if tie != Vector3.INF else 0.8, beat, heads, Wind.TIED * give if tie != Vector3.INF else 0.8, give)


const DROP := 2.0                        # of heads that are tied together, for how long they take to swing

## The meshes of a span: everything on it knows from where it hangs. The lenses are one list of arrays.
static func _draw_span(parts: Array[Array], out: Array, lit: Array) -> void:
	var lists := []
	for p: Array in parts:
		var kit := {}
		for c: Callable in p[0]:
			c.call(kit)
		var all := Hardware.surfaces(kit)
		lists.append(Wind.strung(all, p[2]) if p[2] is Callable else Wind.hung(all, p[2][0], p[2][1], p[2][2]))
		if p[1] == null:
			continue
		var a: Array = (p[1] as SurfaceTool).commit_to_arrays()
		if Wind.on:
			Wind.stamp(a, p[2][0], p[2][1], p[2][2])
		if lit.is_empty():
			lit.append_array(a)
		else:
			for i in a.size():
				if lit[i] != null:
					lit[i].append_array(a[i])
	out.append_array(Hardware.joined(lists))


## Shows what is lit now. Call after the site has ticked.
## A folding stop sign at the right of an approach, and the place for one while the signal is dark.
func _stop_boards() -> void:
	for i in site.approaches.size():
		var a: Dictionary = site.approaches[i]
		var h := Vector3(a.heading[0], 0, a.heading[1])
		var r := h.cross(Vector3.UP)
		var hi := 0.0
		for l: Dictionary in a.lanes:
			hi = maxf(hi, l.o)
		var n := Node3D.new()
		add_child(n)
		var at := Vector3(a.stop[0], a.stop[1], a.stop[2]) + r * (hi + 2.25) - h * 0.8
		_on_pavement(at, func() -> void:
			n.position = Vector3(at.x, GameState.truck.world.ground(at, site.at.y, site.at.y + 3.0) if GameState.truck else a.stop[1], at.z))
		n.basis = Basis.looking_at(h, Vector3.UP)
		var board := Node3D.new()
		n.add_child(board)
		var kit := {}
		for leg: Vector3 in [Vector3(-0.42, 0.02, 0.36), Vector3(0.42, 0.02, 0.36), Vector3(-0.42, 0.02, -0.36), Vector3(0.42, 0.02, -0.36)]:
			Hardware.tube(kit, "galv", [Vector3(0, 0.42, 0), leg], [0.013, 0.013], 8)
		Hardware.tube(kit, "galv", [Vector3(0, 0.36, 0), Vector3(0, 1.75, 0)], [0.016, 0.016], 8)
		for s: float in [-0.16, 0.16]:
			Hardware.box(kit, "w_orange", Transform3D(Basis.from_euler(Vector3(0, 0, s * 4.0)), Vector3(s, 1.92, 0)), Vector3(0.13, 0.10, 0.002))
		var mi := MeshInstance3D.new()
		mi.mesh = Hardware.commit(kit)
		board.add_child(mi)
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for k in 8:
			for q: Vector2 in [Vector2.ZERO, Vector2.from_angle((k + 1.5) * TAU / 8.0), Vector2.from_angle((k + 0.5) * TAU / 8.0)]:
				st.set_normal(Vector3(0, 0, 1))
				st.set_uv(Vector2(0.5 + q.x * 0.5, 0.5 - q.y * 0.5))
				st.add_vertex(Vector3(q.x * 0.41, 1.42 + q.y * 0.41, 0.02))
		var face := MeshInstance3D.new()
		face.mesh = st.commit()
		face.material_override = Mats.of("sign")
		board.add_child(face)
		var ghost := MeshInstance3D.new()
		var disc := CylinderMesh.new()
		disc.top_radius = 0.45
		disc.bottom_radius = 0.45
		disc.height = 0.01
		ghost.mesh = disc
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(1.0, 0.45, 0.05, 0.5)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		ghost.material_override = m
		ghost.position.y = 0.03
		ghost.visibility_range_end = 60.0
		n.add_child(ghost)
		var where := "%s %s" % [a.street, a.bound]
		var u := Usable.make(n, Vector3(0, 0.85, 0), Vector3(0.9, 1.7, 0.5), func() -> String: return "Stop sign, %s" % where if a.get("signed", false) else "%s has no stop sign" % where, func() -> void: GameState.stop_sign.emit(site, i, at), func() -> String: return "Pick up the sign" if a.get("signed", false) else "Set out a stop sign")
		u.reach = 3.2
		uses["stop:%d" % i] = u
		_boards.append([board, u, ghost])


func update() -> void:
	var dark := site.cab.mode == Cabinet.DARK
	if _boards.is_empty() and (dark or site.approaches.any(func(a: Dictionary) -> bool: return a.get("signed", false))):
		_stop_boards()
	for i in _boards.size():
		var out: bool = site.approaches[i].get("signed", false)
		_boards[i][0].visible = out
		_boards[i][2].visible = dark and not out and GameState.help > 0
		_boards[i][1].collision_layer = Usable.LAYER if out or dark else 0
	var changed := false
	# In a game for two the other one may have broken or mended it.
	if _calm != GameState.reduce_flashing or _losing != site.losing:
		_lamp_kinds()
	# Near by a bulb comes on and goes out smoothly, and farther off in the steps of the signal itself.
	var near := GameState.quality > 0 and is_inside_tree() and GameState.player != null and GameState.player.global_position.distance_squared_to(site.at) < 90.0 * 90.0
	if not near:
		_fades.clear()
	for i in mini(site.lamps.size(), MAX):
		if site.lamps[i].bad != _wrong[i]:
			_lamp_kinds()
		var v := 1.0 if site.lit(i) else 0.0
		var full := 0.3 if site.lamps[i].bad == "dim" else 1.0
		_lit[i] = v * full
		if is_bulb(i):
			if i in _fades:
				continue
			if v != _shine(i):
				if near:
					_fades.append(i)
					continue
				v = _warm(i, v > 0.0, 0.1)
		if _glow[i] != v * full:
			_glow[i] = v * full
			changed = true
	if not _fades.is_empty():
		set_process(true)
	if changed:
		_mat.set_shader_parameter("lit", _glow)
	changed = false
	for pj in _count_of:
		# The numbers are in the same module as the hand, and have its place.
		var i: int = site.ped_lamps[pj][0]
		var v := float(site.count_shown(pj))
		if i < MAX and _digits[i] != v:
			_digits[i] = v
			changed = true
	if changed:
		_mat.set_shader_parameter("digits", _digits)
	for q: Array in _pilots:
		var called := site.button_lit(q[2])
		if called != q[3]:
			q[3] = called
			(q[0] as MeshInstance3D).set_instance_shader_parameter("lamp", 1.0 if called else 0.0)


## Only while a bulb near the player is on its way up or down.
func _process(delta: float) -> void:
	for i: int in _fades.duplicate():
		var on := site.lit(i)
		var v := _warm(i, on, delta)
		if v == (1.0 if on else 0.0):
			_fades.erase(i)
		_glow[i] = v * (0.3 if site.lamps[i].bad == "dim" else 1.0)
	_mat.set_shader_parameter("lit", _glow)
	set_process(not _fades.is_empty())


## A bulb `dt` seconds on: how much light there is now. One that has come to rest starts from there the next time.
func _warm(i: int, on: bool, dt: float) -> float:
	_hot[i] = Filament.after(_hot[i], on, dt)
	var v := _shine(i)
	if v == (1.0 if on else 0.0):
		_hot[i] = 1.0 if on else Filament.COLD
	return v


func _shine(i: int) -> float:
	return Filament.light(_hot[i], [Filament.RED, Filament.YELLOW, Filament.GREEN][site.lamps[i].circuit % 3])


func is_bulb(i: int) -> bool:
	return i < MAX and int(_kind[i]) % 8 == LampKind.BULB


## Tells the lenses what is behind them. Call it when a lamp has been changed or goes bad in part.
func _lamp_kinds() -> void:
	_calm = GameState.reduce_flashing
	_losing = site.losing.duplicate()
	_wrong.clear()
	for i in mini(site.lamps.size(), MAX):
		_wrong.append(site.lamps[i].bad)
		_kind[i] = LampKind.code(site, i, _calm)
	_mat.set_shader_parameter("kind", _kind)


# ---------------------------------------------------------------- what the technician can do out here

func _head_use(root: Node3D, hi: int, frame: Transform3D, fwd: Vector3) -> void:
	var q: Dictionary = site.d.heads[hi]
	var rides := SignalSite.is_bike(q)
	var name_ := ("Bicycle signal, %s" if rides else ("Hybrid beacon, %s" if q.type == Hybrid.TYPE else "Signal head, %s")) % _bound(q)
	var tall := 0.80 if q.type == "fya4" else (0.44 if q.type == Hybrid.TYPE else 0.62)
	var u := Usable.make(root, frame * Vector3(0, 0, 0.09), Vector3(0.36 if q.type not in ["doghouse", Hybrid.TYPE] else 0.72, tall * 2.0, 0.17), name_)
	u.basis = frame.basis
	u.reach = 22.0
	uses["head:%d" % hi] = u
	if rides:
		# Low enough to work on from the walk.
		u.reach = 4.0
		(u.get_child(0) as CollisionShape3D).shape.size = Vector3(0.27, 0.84, 0.15) if q.type == "bike20" else Vector3(0.15, 0.46, 0.1)
	u.hint = func() -> String:
		if rides or not GameState.player.perch.is_empty():
			return ""
		return GameState.truck.up_hint(head_at[hi])
	u.act = func() -> void:
		if GameState.player.perch.is_empty() and not rides:
			if GameState.truck.can_reach(head_at[hi]):
				GameState.truck.raise(head_at[hi], -fwd, site)
			else:
				GameState.truck.fall_short(head_at[hi])
	if not rides and _swap_use(root, u, hi, frame, name_):
		return
	if not rides and _renew_use(root, u, hi, frame, name_):
		return
	if not rides and _strip_use(u, hi, name_):
		return
	if absf(site.turned.get(hi, 0.0)) > 0.01:
		u.label = name_ + ", turned out of line"
		u.second_hint = func() -> String: return "Aim it again" if not GameState.player.perch.is_empty() else ""
		u.hold = 1.5
		u.second = func() -> void:
			if GameState.player.perch.is_empty():
				return
			site.turned.erase(hi)
			GameState.deed.emit("aimed", site, hi)
			GameState.toast.emit("Head aimed down the approach and tightened.", "good")
			GameState.remake.emit(site)
		# The whole face is the head until it is straight. Its lenses would be in the way.
		return
	var spots := Hardware.layout(HeadSwap.type_at(site, hi))
	for s in spots.size():
		var i: int = site.head_lamps[hi][s]
		var m := Usable.make(root, frame * Vector3(-spots[s].x, spots[s].y, -0.03), Vector3(0.31, 0.31, 0.09) if not rides else Vector3(0.24, spots[0].y * 0.94, 0.09), "")
		m.basis = frame.basis
		m.reach = 2.2 if not rides else 2.8
		m.fallback = u
		_module(m, i)


## A new head next to the old one, on a strap from the same bracket: under a cover, until it has its wires.
func _beside(plan: Array[Callable], lens: SurfaceTool, frame: Transform3D, h: int, was: Dictionary, way: Vector3) -> void:
	var b: Dictionary = site.beside[h]
	var tall := 0.24 if h < 0 else Hardware.layout(b.type)[0].y + 0.19
	var wide := 0.25 if h < 0 else (0.62 if b.type == "doghouse" else 0.44)
	var to := way.normalized() * ((tall if absf(way.y) > 0.5 else wide) * 2.0 + 0.06)
	var on := Transform3D(frame.basis, frame.origin + to)
	var look := was.duplicate()
	for k: String in ["damage", "part", "door", "shade"]:
		look.erase(k)
	look.merge({"case": "faceted", "age": 0.0, "wear": 0.0, "body": b.body}, true)
	var steel: String = look.get("steel", "galv")
	plan.append(Hardware.tube.bind(steel, [frame * Vector3(0, 0, 0.1), on * Vector3(0, 0, 0.1)], [0.02, 0.02], 6))
	if h < 0:
		plan.append(Hardware.ped_head.bind(lens, on, b.body, site.ped_lamps[-1 - h][0], _look.walk, walk_points(site.id), steel, look))
	else:
		look.plate = b.plate
		plan.append(Hardware.head.bind(lens, on, b.type, look, site.head_lamps[h][0], 0.0))
	if b.stage < Renewal.OPEN:
		# A canvas bag over all of its face.
		var half := Vector3(0.255, 0.255, 0.13) if h < 0 else Vector3(0.49 if b.type == "doghouse" else 0.315, tall + 0.12, 0.17)
		plan.append(Hardware.box.bind("paint_tan", on * Transform3D(Basis.IDENTITY, Vector3(0, 0, -0.13)), half))


## An old head whose new one goes up beside it. False where there is none to come.
func _renew_use(root: Node3D, u: Usable, h: int, frame: Transform3D, name_: String) -> bool:
	if Renewal.writing == site.id and site.renew.is_empty() and h >= 0:
		u.second_hint = func() -> String: return "Write down what hangs over this approach" if Renewal.writing == site.id else ""
		u.second = func() -> void: _write_down(h)
		return false
	var st := Renewal.at(site, h)
	if st < 0:
		return false
	var up := func() -> bool: return h < 0 or not GameState.player.perch.is_empty()
	var odd := Renewal.misfit(site, h)
	u.label = name_ + ["", ", the new one beside it is covered", ", the new one beside it has its wires", ", old and new side by side"][st] + (", and they don't match the order" if odd else "")
	u.hold = 2.5
	if h >= 0:
		(u.get_child(0) as CollisionShape3D).shape.size += Vector3(0.1, 0.05, 0.0)
	var raise := u.act
	u.hint = func() -> String:
		if not up.call():
			return GameState.truck.up_hint(head_at[h])
		return "Take the old one down now" if st in [Renewal.HUNG, Renewal.PLUGGED] and not odd else ("Write down what kind it is" if st == Renewal.TODO else "")
	u.act = func() -> void:
		if not up.call():
			raise.call()
		elif st == Renewal.TODO:
			var r := HeadSwap.describe(HeadSwap.right(site, h))
			GameState.deed.emit("noted", site, r)
			GameState.toast.emit("You write down what goes here: %s." % r, "info")
		elif st < Renewal.OPEN and not odd:
			GameState.deed.emit("few_faces", site, h)
			GameState.toast.emit("Until the cover was off, nothing showed here. The old one should have stayed until the new one was lit.", "warn")
			_old_down(u, h)
	u.second_hint = func() -> String:
		if not up.call():
			return ""
		if odd:
			return "Take the wrong one down again"
		return ["Hang the new head beside it" if _spare() >= 0 else "Needs a new head from the truck", "Plug its wires in at the old one", "Take the cover off", "Take the old one down"][st]
	u.second = func() -> void:
		if not up.call():
			return
		if odd:
			Kit.give_back(HeadSwap.PARTS[site.beside[h].type])
			Renewal.take_back(site, h)
			GameState.toast.emit("That one goes back on the truck. Ask for the right one.", "info")
		elif st == Renewal.TODO:
			var i := _spare()
			if i < 0:
				GameState.toast.emit("You need a new head from the truck.", "warn")
				return
			var type: String = Kit.carried[i].type
			var q := HeadSwap.clean(Kit.carried[i].get("spec"), HeadSwap.type_of(type))
			var no := HeadSwap.refuses(site, h, q)
			if no != "":
				GameState.toast.emit(no, "warn")
				return
			Kit.chosen = i
			var got := Kit.draw(type)
			Renewal.hang(site, h, q)
			GameState.deed.emit("fitted", site, [type, Kit.PARTS[type][0], got])
			GameState.toast.emit("It hangs beside the old one, under its cover.", "good")
		elif st == Renewal.OPEN:
			_old_down(u, h)
			return
		else:
			site.beside[h].stage = st + 1
			GameState.toast.emit("Plugged in. Take the cover off and see if both show the same." if st == Renewal.HUNG else "Old and new show the same.", "good")
		_noise("unplug" if st == Renewal.HUNG else "wrench", u.global_position)
		GameState.remake.emit(site)
	return true


func _old_down(u: Usable, h: int) -> void:
	Renewal.swap(site, h)
	GameState.deed.emit("pulled", site, [HeadSwap.PARTS[HeadSwap.type_at(site, h)], "Signal head", {"old": true}])
	GameState.toast.emit("The old one is down, and the new one is on its bracket. Now aim it.", "good")
	_noise("wrench", u.global_position)
	GameState.remake.emit(site)


func _write_down(h: int) -> void:
	var leg := int(site.d.heads[h].leg)
	var n := {}
	for g: Array in Renewal.groups(site):
		if g[0] == leg:
			for k: int in g[1]:
				var t: String = Kit.low(HeadSwap.PARTS[HeadSwap.right(site, k).type])
				n[t] = int(n.get(t, 0)) + 1
	var said := "%s: %s" % [_bound(site.d.heads[h]), ", ".join(n.keys().map(func(t: String) -> String: return "%d %s%s" % [n[t], t, "" if n[t] == 1 else "s"]))]
	GameState.deed.emit("listed", site, leg)
	GameState.deed.emit("listed_as", site, said)
	GameState.toast.emit(said, "info")


## The plate of a head that is to get its reflective border. False where nothing is left to do up there.
func _strip_use(u: Usable, h: int, name_: String) -> bool:
	var st := Strips.at(site, h)
	if st < 0 or st == Strips.SEEN:
		return false
	var up := func() -> bool: return not GameState.player.perch.is_empty()
	u.label = name_ + ", " + Strips.label(site, h)
	u.hold = 1.2 if st != Strips.CLEAN else 2.5
	if st == Strips.ON:
		u.second_hint = func() -> String: return "" if up.call() else "Shine your light on the border"
		u.second = func() -> void:
			if up.call():
				return
			GameState.player.light(true)
			Strips.shine(site, h)
			GameState.deed.emit("shone", site, h)
			GameState.toast.emit("It shines back bright and even, all the way around.", "good")
			GameState.remake.emit(site)
		return false
	# The edge of the plate is what one points at. The lenses would be in the way.
	(u.get_child(0) as CollisionShape3D).shape.size += Vector3(0.25, 0.1, 0.0)
	var raise := u.act
	u.hint = func() -> String: return GameState.truck.up_hint(head_at[h]) if not up.call() else ("Put the strips on as it is" if st == Strips.TODO else "")
	u.act = func() -> void:
		if not up.call():
			raise.call()
		elif st == Strips.TODO:
			_lay(u, h)
	u.second_hint = func() -> String: return ["Wipe the plate clean", "Put the yellow strips on, all four sides", "Press the strips down and close the corners", "Pull the strips off again"][st] if up.call() else ""
	u.second = func() -> void:
		if not up.call():
			return
		if st == Strips.CLEAN:
			_lay(u, h)
			return
		GameState.deed.emit("strip", site, h)
		Strips.work(site, h)
		GameState.toast.emit(["Clean and dry. The strips will stick now.", "", "Straight, flat and closed at the corners.", "They're off. This time, wipe the plate first."][st], "info" if st != Strips.LAID else "good")
		_noise("wrench", u.global_position)
		GameState.remake.emit(site)
	return true


func _lay(u: Usable, h: int) -> void:
	var got := Kit.draw(Strips.PART)
	if got.is_empty():
		GameState.toast.emit("You need a set of strips from the truck.", "warn")
		return
	Strips.lay(site, h)
	GameState.deed.emit("fitted", site, [Strips.PART, Kit.PARTS[Strips.PART][0], got])
	if Strips.at(site, h) == Strips.LOOSE:
		GameState.toast.emit("They won't stick to the dirt. One is peeling off already.", "warn")
	_noise("unplug", u.global_position)
	GameState.remake.emit(site)


## A head that is broken, off its bracket or new and not done yet: what the next hand on it does. False where it is like any
## other. `h` as in HeadSwap.
func _swap_use(root: Node3D, u: Usable, h: int, frame: Transform3D, name_: String) -> bool:
	var left := HeadSwap.wrong(site, h)
	if not site.broken.has(h) and left.is_empty():
		return false
	var up := func() -> bool: return h < 0 or not GameState.player.perch.is_empty()
	var note := func() -> void:
		var r := HeadSwap.describe(HeadSwap.right(site, h))
		GameState.deed.emit("noted", site, r)
		GameState.toast.emit("You write down what goes here: %s." % r, "info")
	if h < 0:
		u.hint = "Write down what kind it is"
		u.act = note
	var stage: int = site.broken[h].stage if site.broken.has(h) else -1
	var again := HeadSwap.misfit(site, h)
	if stage == HeadSwap.HUNG:
		u.label = name_ + ", " + str(HeadSwap.HURT.get(site.broken[h].what, "wires off"))
	elif stage == HeadSwap.LOOSE:
		u.label = name_ + ", wires off"
	elif stage == HeadSwap.GONE:
		u.label = "Empty bracket"
	else:
		u.label = name_ + (", not the right one" if again else ", not aimed yet" if absf(HeadSwap.off(site, h)) > 0.01 else ", wires not right yet")
	u.hold = 2.5
	u.second_hint = func() -> String:
		if not up.call():
			return "Write down what kind it is"
		if stage == HeadSwap.HUNG or stage < 0 and again:
			return "Take its wires off"
		if stage == HeadSwap.LOOSE:
			return "Unbolt it and lower it to the truck"
		if stage == HeadSwap.GONE:
			return "Hang the new head" if _spare() >= 0 else "Needs a new head from the truck"
		return "Aim it and tighten the bolts" if absf(HeadSwap.off(site, h)) > 0.01 else ""
	u.second = func() -> void:
		if not up.call():
			note.call()
			return
		if stage == HeadSwap.HUNG or stage < 0 and again:
			_shock(h, u)
			HeadSwap.unwire(site, h)
			GameState.deed.emit("unwired", site, h)
		elif stage == HeadSwap.LOOSE:
			var part: String = HeadSwap.PARTS[HeadSwap.type_at(site, h)]
			if site.fresh.has(h):
				Kit.give_back(part)
				GameState.toast.emit("That one goes back on the truck. Ask for the right one.", "info")
			else:
				GameState.toast.emit("The old head is down on the truck.", "good")
			HeadSwap.lower(site, h)
			GameState.deed.emit("pulled", site, [part, "Signal head", {"broken": true}])
		elif stage == HeadSwap.GONE:
			var i := _spare()
			if i < 0:
				GameState.toast.emit("You need a new head from the truck.", "warn")
				return
			var type: String = Kit.carried[i].type
			var q := HeadSwap.clean(Kit.carried[i].get("spec"), HeadSwap.type_of(type))
			var no := HeadSwap.refuses(site, h, q)
			if no != "":
				GameState.toast.emit(no, "warn")
				return
			Kit.chosen = i
			var got := Kit.draw(type)
			HeadSwap.hang(site, h, q)
			GameState.deed.emit("fitted", site, [type, Kit.PARTS[type][0], got])
			GameState.toast.emit("It's on the bracket. Now its wires, then aim it.", "good")
		elif absf(HeadSwap.off(site, h)) > 0.01:
			HeadSwap.aim(site, h)
			GameState.deed.emit("aimed", site, h)
			GameState.toast.emit("Head aimed and tightened.", "good")
		else:
			return
		_noise("unplug" if stage == HeadSwap.HUNG else "wrench", u.global_position)
		GameState.remake.emit(site)
	if stage < 0 and not again and not site.fresh[h].wires.is_empty():
		_wire_use(root, u, h, frame)
	return true


## The new head among what is carried: the one in the hand first.
func _spare() -> int:
	var l := range(Kit.carried.size()).filter(func(i: int) -> bool: return Kit.carried[i].new and HeadSwap.type_of(Kit.carried[i].type) != "")
	return -1 if l.is_empty() else (Kit.chosen if Kit.chosen in l else l[0])


func _shock(h: int, u: Usable) -> void:
	if HeadSwap.live(site, h):
		GameState.deed.emit("live_wire", site, h)
		GameState.toast.emit("Those wires were live at 120 V. In the cabinet, switch to flash and lift them first.", "danger")
		_noise("zap", u.global_position)


## The lights of a new head, each with a place for its wire.
func _wire_use(root: Node3D, u: Usable, h: int, frame: Transform3D) -> void:
	var spots: Array[Vector2] = [Vector2(0, 0.11), Vector2(0, -0.11)]
	if h >= 0:
		spots = Hardware.layout(HeadSwap.type_at(site, h))
	for k in spots.size():
		var m := Usable.make(root, frame * Vector3(-spots[k].x, spots[k].y, -0.03), Vector3(0.31, 0.31, 0.09) if h >= 0 else Vector3(0.44, 0.2, 0.09), "")
		m.basis = frame.basis
		m.reach = 2.2 if h >= 0 else 3.0
		m.fallback = u
		m.hold = 1.0
		uses["mod:%d" % HeadSwap.lamps(site, h)[k]] = m
		var on := func() -> int: return site.fresh[h].wires[k] if site.fresh.has(h) and k < site.fresh[h].wires.size() else -1
		m.label = func() -> String:
			var at: String = "Light %d from the top" % (k + 1) if h >= 0 else ["Terminal for the hand", "Terminal for the walking person"][k]
			return at + (", no wire yet" if on.call() < 0 else ", on the %s wire" % HeadSwap.wire(site, h, on.call()))
		m.hint = func() -> String: return "Pick another wire" if on.call() < 0 and HeadSwap.spare_wires(site, h).size() > 1 else ""
		m.act = func() -> void:
			if on.call() < 0:
				HeadSwap.next_wire(site, h)
		m.second_hint = func() -> String: return "Take that wire off" if on.call() >= 0 else ("Join the %s wire" % HeadSwap.wire(site, h, HeadSwap.held(site, h)) if HeadSwap.held(site, h) >= 0 else "")
		m.second = func() -> void:
			if not site.fresh.has(h) or k >= site.fresh[h].wires.size():
				return
			_shock(h, m)
			if on.call() >= 0:
				HeadSwap.take_off(site, h, k)
				GameState.deed.emit("unjoined", site, h)
			else:
				HeadSwap.join(site, h, k)
				GameState.deed.emit("joined", site, h)
			_noise("unplug", m.global_position)
			update()
			if site.fresh[h].wires.is_empty():
				GameState.remake.emit(site)


## Where something is, for the walk-through: a name from `uses`, "pole:<n>", or "near" for the nearest head.
func point(id: String) -> Variant:
	if id.begins_with("pole:"):
		return poles[int(id)].global_position + Vector3(0, 1.0, 0)
	if id == "near":
		var from := GameState.player.global_position
		var best := head_at[0]
		for h in head_at:
			if h.distance_to(from) < best.distance_to(from):
				best = h
		return best
	var u: Variant = uses.get(id)
	if u != null and is_instance_valid(u) and id.begins_with("head:"):
		# The rim above the lenses: the lenses themselves are things of their own.
		var s: Vector3 = ((u as Usable).get_child(0) as CollisionShape3D).shape.size
		return (u as Usable).to_global(Vector3(0, s.y / 2.0 - 0.06, 0))
	return (u as Usable).global_position if u != null and is_instance_valid(u) and (u as Usable).is_inside_tree() else null


func _bound(q: Dictionary) -> String:
	for a: Dictionary in site.approaches:
		if int(a.leg) == int(q.leg):
			return "%s %s" % [a.street, a.bound]
	return ""


## An LED module: pulled and fitted like a part in the cabinet.
func _module(m: Usable, i: int) -> void:
	var type := site.part_of(i)
	var name_: String = Kit.PARTS[type][0]
	m.part = type
	uses["mod:%d" % i] = m
	# A bulb comes out with its mirror and its lens, and goes in the scrap. An LED takes the place of all three.
	var old := func() -> bool: return LampKind.of(site, i) == LampKind.BULB
	m.hold = 2.2 if old.call() else 1.2
	# The hand and the walking person are one module: either can fail, and both are changed.
	var twin: int = i + 1 if site.lamps[i].head < 0 else -1
	if twin >= 0:
		uses["mod:%d" % twin] = m
	m.label = func() -> String: return (name_ if not is_bulb(i) else name_.replace("LED module", "bulb and lens").replace("LED", "bulb")) + ({"out": ", removed", "dead": ", dark" if GameState.help >= 2 else "", "dim": ", dim", "few": ", some LEDs out", "part": ", partly dark"}.get(site.lamps[i].bad, "") if twin < 0 or site.lamps[i].bad == site.lamps[twin].bad else "")
	m.second_hint = func() -> String:
		if site.lamps[i].bad == "out":
			return ("Connect its two wires and fit the %s" if old.call() else "Fit the %s") % Kit.low(type) if Kit.has(type) else "Needs %s from the truck" % Kit.a(type)
		return "Take out the bulb, mirror and lens" if old.call() else "Take the module out"
	m.second = func() -> void:
		var l := site.lamps[i]
		if l.bad == "out":
			var got := Kit.draw(type)
			if got.is_empty():
				GameState.toast.emit("You need %s from the truck." % Kit.a(type), "warn")
				return
			l.bad = str(got.bad.get("lamp", ""))
			if twin >= 0:
				site.lamps[twin].bad = str(got.bad.get("person", l.bad))
			# What comes from the truck is an LED, also where a bulb was.
			# One that was only taken out and goes back in is what it was.
			if got.new or old.call():
				for k: int in [i, twin] if twin >= 0 else [i]:
					site.leds[k] = true
			m.hold = 1.2
			_lamp_kinds()
			GameState.deed.emit("fitted", site, [type, name_, got])
		else:
			var bad := {} if l.bad == "" else {"lamp": l.bad}
			if twin >= 0 and site.lamps[twin].bad != l.bad:
				bad = {"lamp": l.bad, "person": site.lamps[twin].bad}
			if old.call():
				bad.bulb = true
			elif not Kit.take_out(type, bad):
				GameState.toast.emit("Your hands are full. Put something back in the truck first.", "warn")
				return
			l.bad = "out"
			if twin >= 0:
				site.lamps[twin].bad = "out"
			GameState.deed.emit("pulled", site, [type, name_, bad])
		_noise("unplug" if site.lamps[i].bad == "out" else "wrench", m.global_position)
		update()


## The detector for fire engines on the arm. From the bucket it can be changed.
## A device that watches the traffic, on its pole or arm.
func _sensor(root: Node3D, plan: Array[Callable], i: int, r: float) -> void:
	var q: Dictionary = site.sensors[i]
	var at: Vector3 = q.at - root.position
	var way: Vector3 = q.out
	# One that has been knocked looks past the road.
	var f := Transform3D(Basis.looking_at(way.rotated(Vector3.UP, 0.62 if q.bad == "aim" else 0.0), Vector3.UP), at)
	if q.bad == "aim":
		f.basis = f.basis * Basis(Vector3.RIGHT, 0.22)
	var foot: Vector3 = (q.foot as Vector3) - root.position if q.has("foot") else at * Vector3(0, 1, 0) + (at * Vector3(1, 0, 1)).normalized() * (r + 0.01)
	if q.type == "fisheye":
		# Over the pipes of the pedestrian heads.
		foot.y = maxf(at.y - 2.3, 3.12)
		if site.d.style == "ornamental":
			# Clear of the globe on top of the pole.
			var off: Vector3 = way * 0.42
			plan.append(Hardware.tube.bind(_key, [Vector3(0, foot.y + 0.08, 0), off + Vector3(0, foot.y + 0.08, 0)], [0.03, 0.03], 8))
			foot += off
	plan.append(Sensors.draw.bind(q, int(site.d.detection.make), f, foot, _key))
	sensor_at[i] = {"at": q.at, "out": way}
	_sensor_use(root, i, at)


func _sensor_use(root: Node3D, i: int, at: Vector3) -> void:
	var q: Dictionary = site.sensors[i]
	var part: String = Sensors.TYPES[q.type][1]
	var u := Usable.make(root, at, Vector3(0.44, 0.44, 0.44), q.name)
	uses["sensor:%d" % i] = u
	u.reach = 22.0
	u.part = part
	u.hint = func() -> String:
		if not GameState.player.perch.is_empty():
			return ""
		return GameState.truck.up_hint(q.at)
	u.act = func() -> void:
		if GameState.player.perch.is_empty():
			if GameState.truck.can_reach(q.at):
				GameState.truck.raise(q.at, q.out, site)
			else:
				GameState.truck.fall_short(q.at)
	u.hold = 1.8
	var glass: bool = q.type in Sensors.PICTURE
	u.second_hint = func() -> String:
		if GameState.player.perch.is_empty():
			return ""
		if Kit.has(part):
			return "Put in the new %s" % Kit.low(part)
		if q.type == "puck":
			return "Check the plug and tighten the bolts"
		return "Clean the glass and set the aim" if glass else "Set the aim and tighten it"
	u.second = func() -> void:
		if GameState.player.perch.is_empty():
			return
		if GameState.player.perch.at.distance_to(q.at) > 4.0:
			GameState.toast.emit("You can't reach it from here. Move the bucket closer.", "warn")
			return
		if Kit.has(part):
			var got := Kit.draw(part)
			GameState.deed.emit("pulled", site, [part, q.name, {"dead": true} if q.bad == "dead" else {}])
			if q.bad in ["dead", "dirty", "aim"]:
				q.bad = ""
			GameState.deed.emit("fitted", site, [part, q.name, got])
			GameState.toast.emit("New hub mounted and plugged in." if q.type == "puck" else "New one mounted, aimed and plugged in.", "good")
		else:
			var was: String = q.bad
			if q.bad in ["dirty", "aim"]:
				q.bad = ""
			GameState.deed.emit("aimed", site, "sensor:%d" % i)
			GameState.toast.emit("Plug and bolts are tight." if q.type == "puck" else "Aim set and bolts tight." if not glass else "Glass wiped, aim set, bolts tight.", "good" if was != "dead" else "info")
		_noise("wrench", u.global_position)
		GameState.remake.emit(site)


## The lids of the wireless sensors, set in the lanes.
func _pucks() -> void:
	for i in site.ctl.detectors.size():
		var det: Dictionary = site.ctl.detectors[i]
		var u := Usable.make(self, Vector3.ZERO, Vector3(0.7, 0.24, 0.7), "Wireless sensor %d, in the lane" % (i + 1))
		uses["puck:%d" % i] = u
		_on_pavement(det_point(det, 0.0, 0.5), func() -> void:
			puck_at[i] = det_point(det, 0.0, 0.5 if det.mode == "pulse" else 0.55)
			u.position = puck_at[i])
		u.reach = 3.0
		u.hold = 3.0
		u.part = "det_puck"
		u.second_hint = func() -> String: return "Core it out and set a new one" if Kit.has("det_puck") else "Needs %s from the truck" % Kit.a("det_puck")
		u.second = func() -> void:
			var got := Kit.draw("det_puck")
			if got.is_empty():
				GameState.toast.emit("You need %s from the truck." % Kit.a("det_puck"), "warn")
				return
			if not GameState.truck.cones or not GameState.truck.can_reach(puck_at[i]):
				GameState.deed.emit("no_cones", site, null)
				GameState.toast.emit("You knelt in a live lane with no cones and no truck behind you.", "danger")
			GameState.deed.emit("pulled", site, ["det_puck", "Wireless sensor", {"flat": true} if det.get("flat", false) else {}])
			det.flat = false
			GameState.deed.emit("fitted", site, ["det_puck", "Wireless sensor", got])
			GameState.toast.emit("New sensor set in epoxy. It's connected to the hub.", "good")
			_noise("wrench", u.global_position)


## A point of a detector's zone on the road: across the lane from its middle, and along it from the stop line's end.
func det_point(det: Dictionary, across: float, along: float, shift := Vector2.ZERO) -> Vector3:
	var a: Dictionary = site.approaches[det.approach]
	var h := Vector3(a.heading[0], 0, a.heading[1])
	var o := 0.0
	for l: Dictionary in a.lanes:
		if int(l.id) == int(det.lane):
			o = l.o
	var p := Vector3(a.stop[0], a.stop[1], a.stop[2]) + h.cross(Vector3.UP) * (o + across + shift.y) + h * (float(det.at) + float(det.len) * along + shift.x)
	if is_inside_tree():
		var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3(0, 9, 0), p - Vector3(0, 9, 0), 1))
		if not hit.is_empty():
			p.y = hit.position.y
	return p


func _evp_use(root: Node3D, q: int, at: Transform3D) -> void:
	var u := Usable.make(root, at * Vector3(0, 0.12, 0), Vector3(0.3, 0.34, 0.34), "Preemption detector, phase %d" % q)
	uses["evp:%d" % q] = u
	u.reach = 5.0
	u.hold = 1.5
	u.part = "evp_detector"
	u.second_hint = func() -> String:
		if GameState.player.perch.is_empty():
			return "Needs the bucket"
		return "Put in a new detector" if Kit.has("evp_detector") else "Needs %s from the truck" % Kit.a("evp_detector")
	u.second = func() -> void:
		if GameState.player.perch.is_empty():
			GameState.toast.emit("That's twenty feet up. Go up in the bucket.", "warn")
			return
		var got := Kit.draw("evp_detector")
		if got.is_empty():
			GameState.toast.emit("You need %s from the truck." % Kit.a("evp_detector"), "warn")
			return
		GameState.deed.emit("pulled", site, ["evp_detector", "Preemption detector", {"stuck": true} if site.evp_bad.has(q) else {}])
		site.evp_bad.erase(q)
		site.evp_seen.erase(q)
		GameState.deed.emit("fitted", site, ["evp_detector", "Preemption detector", got])
		_noise("wrench", u.global_position)


## The head on an arm that is closest to its detector: where the bucket goes for it.
func evp_head(q: int) -> int:
	var pi: int = site.evp[q]
	var best := -1
	var least := 1e9
	for hi in site.d.heads.size():
		var h: Dictionary = site.d.heads[hi]
		if h.mount == "arm" and int(h.pole) == pi and int(site.d.poles[pi].arms[int(h.arm)].phase) == q:
			var off: float = absf(float(h.u) - site.d.poles[pi].arms[int(h.arm)].len * 0.8)
			if off < least:
				least = off
				best = hi
	return best


func _ped_use(root: Node3D, pj: int, frame: Transform3D) -> void:
	if site.beside.has(-1 - pj):
		var b := Usable.make(root, frame * Vector3(0, 0, 0.09), Vector3(0.49, 0.48, 0.2), "")
		b.basis = frame.basis
		b.reach = 3.0
		uses["ped:%d" % pj] = b
		_renew_use(root, b, -1 - pj, frame, "Walk signal")
		return
	if site.broken.has(-1 - pj) or not HeadSwap.wrong(site, -1 - pj).is_empty():
		var u := Usable.make(root, frame * Vector3(0, 0, 0.09), Vector3(0.49, 0.48, 0.2), "")
		u.basis = frame.basis
		u.reach = 3.0
		uses["ped:%d" % pj] = u
		_swap_use(root, u, -1 - pj, frame, "Walk signal")
		return
	var m := Usable.make(root, frame * Vector3(0, 0, 0.07), Vector3(0.49, 0.48, 0.25), "")
	m.basis = frame.basis
	m.reach = 3.0
	_module(m, site.ped_lamps[pj][0])


func _button_use(root: Node3D, pj: int, b: Transform3D, kind: Dictionary) -> void:
	var speaks: bool = kind.kind in PushButtons.SPEAKS
	var u := Usable.make(root, b * Vector3(0, 0, -0.03), Vector3(0.15, 0.26, 0.10), func() -> String:
		if not speaks:
			return "Pedestrian push button"
		return "Accessible push button" + (", buzzing for the walk" if site.button_says(pj) == "walk" else ""), func() -> void:
		site.press_button(pj)
		GameState.deed.emit("pressed", site, pj)
		_noise("click", button_at[pj]), "Wave your hand" if kind.touchless else "Press")
	uses["button:%d" % pj] = u
	u.basis = b.basis
	u.reach = 1.9
	u.hold = 1.5
	u.info.point = "button:%d" % pj
	u.info.reading = func() -> String: return SignalSite.dc(site.button_volts(pj))
	# What the hands would do: with the meter out, take its wire off or put it back; else mend the wire or change the button.
	var work := func() -> String:
		var broken: bool = site.stuck_button.get(pj, "") == "wire"
		if Kit.tool == "meter":
			return "on" if site.unhooked.has(pj) else "off"
		if broken and Kit.has("splice") and (Kit.in_hand() == "splice" or not Kit.has("push_button")):
			return "splice"
		if Kit.has("push_button"):
			return "change"
		return "on" if site.unhooked.has(pj) else ""
	u.second_hint = func() -> String:
		match work.call():
			"on": return "Hook its wire back up"
			"off": return "Take its wire off"
			"splice": return "Mend the wire"
			"change": return "Replace the button"
		if not site.stuck_button.has(pj) or GameState.help < 2:
			return ""
		return "Needs a splice kit from the truck" if site.stuck_button[pj] == "wire" else "Needs a push button from the truck"
	u.second = func() -> void:
		match work.call():
			"on":
				site.unhooked.erase(pj)
				GameState.deed.emit("hooked", site, pj)
				GameState.toast.emit("The button's wire is back on.", "info")
				_noise("click", button_at[pj])
			"off":
				site.unhooked[pj] = true
				GameState.deed.emit("unhooked", site, pj)
				GameState.toast.emit("The wire is off this button. The meter now reads what the rest of the circuit does.", "info")
				_noise("unplug", button_at[pj])
			"splice":
				Kit.draw("splice")
				site.stuck_button.erase(pj)
				site.unhooked.erase(pj)
				GameState.deed.emit("spliced", site, pj)
				GameState.toast.emit("Wire mended and sealed. Press the button and look for the call at the controller.", "good")
				_noise("wrench", button_at[pj])
			"change":
				var was: String = site.stuck_button.get(pj, "")
				var got := Kit.draw("push_button")
				GameState.deed.emit("pulled", site, ["push_button", "Push button", {"button": was} if was in ["dead", "stuck"] else {}])
				if was != "wire":
					site.stuck_button.erase(pj)
				site.unhooked.erase(pj)
				GameState.deed.emit("fitted", site, ["push_button", "Push button", got])
				GameState.toast.emit("New button installed. Press it and look for the call at the controller.", "good")
				_noise("wrench", button_at[pj])
			_:
				GameState.toast.emit("You need a push button from the truck.", "warn")


static var _lid: ArrayMesh

## The pull box in the sidewalk where a pole's wires are joined, on the side away from the road. One mesh for all.
func _pull_box(root: Node3D, pi: int) -> void:
	if _lid == null:
		var kit := {}
		Hardware.box(kit, "concrete", Transform3D.IDENTITY, Vector3(0.36, 0.022, 0.24))
		Hardware.box(kit, "conduit", Transform3D(Basis.IDENTITY, Vector3(0, 0.004, 0)), Vector3(0.31, 0.022, 0.19))
		for x: float in [-0.25, 0.25]:
			Hardware.box(kit, "dull", Transform3D(Basis.IDENTITY, Vector3(x, 0.0265, 0)), Vector3(0.022, 0.0005, 0.008))
		_lid = Hardware.commit(kit)
	var away := -_inward(site.d.poles[pi])
	away.y = 0.0
	var at := away.normalized() * 0.95
	var n := Node3D.new()
	n.transform = Transform3D(Basis.looking_at(away, Vector3.UP), at)
	root.add_child(n)
	var foot := root.position.y
	_on_pavement(root.position + at, func() -> void:
		if GameState.truck and GameState.truck.world:
			n.position.y = GameState.truck.world.ground(root.position + at, foot, foot + 1.5) - foot)
	var mi := MeshInstance3D.new()
	mi.mesh = _lid
	mi.visibility_range_end = 60.0
	n.add_child(mi)
	SignArt.text(n, "TRAFFIC SIGNAL", 0.034, Color(0.12, 0.12, 0.12), Vector3(0, 0.0275, 0.0), 0.5).rotation = Vector3(-PI / 2.0, PI, 0)
	_splices(Usable.make(n, Vector3(0, 0.06, 0), Vector3(0.72, 0.14, 0.48), "Pull box"), pi)


## What lies or stands on the pavement and may not be at its height yet: where it is, what puts it there, and whether the
## street has been there for one look.
var loose: Array = []

## Puts something on the pavement. A signal may be drawn before the street under it is there, and what a ray meets then is
## nothing, or the rough ground below. So it is put there again when the street has come, and once more at the next look,
## when that is solid for certain.
func _on_pavement(at: Vector3, place: Callable) -> void:
	place.call()
	if GameState.truck and GameState.truck.world:
		loose.append([at, place, false])


func set_down() -> void:
	for q: Array in loose.duplicate():
		if GameState.truck.world.in_place(q[0], 40.0):
			q[1].call()
			if q[2]:
				loose.erase(q)
			q[2] = true


func _handhole(root: Node3D, pi: int, r: float) -> void:
	if site.d.poles[pi].kind != "mast":
		return
	_splices(Usable.make(root, Vector3(0, 0.62, -r - 0.02), Vector3(0.20, 0.26, 0.09), "Handhole"), pi)


func _splices(u: Usable, pi: int) -> void:
	uses["handhole:%d" % pi] = u
	u.reach = 1.9
	u.hint = "Look inside"
	u.act = func() -> void:
		if site.bad_splice == pi:
			GameState.toast.emit("The splice is wet and green. Two conductors have rubbed through and are touching.", "warn")
			GameState.deed.emit("found", site, "splice")
		else:
			GameState.toast.emit("The splices are dry and tight.", "info")
	u.hold = 2.0
	u.second_hint = func() -> String:
		if site.bad_splice != pi or GameState.help < 1 and not Kit.has("splice"):
			return ""
		return "Redo the splice" if Kit.has("splice") else "Needs a splice kit from the truck"
	u.second = func() -> void:
		if site.bad_splice != pi:
			return
		if Kit.draw("splice").is_empty():
			GameState.toast.emit("You need a splice kit from the truck.", "warn")
			return
		if site.pole_live(pi):
			GameState.deed.emit("live_wire", site, pi)
			GameState.toast.emit("Those conductors were live. Shut off the circuit before you open a splice.", "danger")
			_noise("zap", u.global_position)
		site.splice()
		GameState.deed.emit("spliced", site, pi)
		GameState.toast.emit("Splice redone and sealed.", "good")


func _fallen_use(root: Node3D, pi: int) -> void:
	var u := Usable.make(root, Vector3(0, 2.2, 0), Vector3(0.7, 4.4, 0.7), "Knocked-down pole")
	uses["fallen:%d" % pi] = u
	u.reach = 3.2
	u.hold = 4.0
	u.hint = "Its wires may be live"
	u.second_hint = "Cut the wires and clear it away"
	u.second = func() -> void:
		if site.pole_live(pi):
			GameState.deed.emit("live_wire", site, pi)
			GameState.toast.emit("You cut into live wires. Turn the signal breaker off first, or lift its field wires.", "danger")
			_noise("zap", root.global_position)
		site.cut_loose(pi)
		site.fallen[pi].stage = 2
		GameState.deed.emit("cleared", site, pi)
		GameState.remake.emit(site)


func _stump(root: Node3D, pi: int) -> void:
	var kit := {}
	Hardware.tube(kit, "concrete", [Vector3(0, -0.5, 0), Vector3(0, 0.035, 0)], [0.47, 0.47], 20)
	for s: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
		Hardware.tube(kit, "galv", [Vector3(s.x * 0.23, 0, s.y * 0.23), Vector3(s.x * 0.23, 0.18, s.y * 0.23)], [0.018, 0.018], 6)
	Hardware.tube(kit, "conduit", [Vector3(0, 0, 0), Vector3(0, 0.12, 0)], [0.05, 0.05], 14)
	var mi := MeshInstance3D.new()
	mi.mesh = Hardware.commit(kit)
	root.add_child(mi)
	var u := Usable.make(root, Vector3(0, 0.4, 0), Vector3(0.95, 0.9, 0.95), "Pole foundation, bolts good")
	uses["stump:%d" % pi] = u
	u.reach = 3.2
	u.hold = 5.0
	u.second_hint = func() -> String: return GameState.truck.boom_hint(root.global_position, "Set the new pole with the boom")
	u.second = func() -> void:
		if not GameState.truck.can_reach(root.global_position):
			GameState.bucket_wanted.emit(site.d.name, root.global_position)
			return
		if site.cab.mode != Cabinet.DARK and site.cab.breaker.signal and not GameState.truck.cones:
			GameState.deed.emit("no_cones", site, null)
		site.stand_up(pi)
		Kit.spent += 3800.0
		GameState.deed.emit("pole_set", site, pi)
		GameState.toast.emit("Pole set, plumbed and wired. Reconnect any field wires you lifted.", "good")
		GameState.remake.emit(site)


func _noise(what: String, at: Vector3) -> void:
	var a := AudioStreamPlayer3D.new()
	a.stream = Sounds.small(what)
	a.unit_size = 4.0
	a.finished.connect(a.queue_free)
	add_child(a)
	a.global_position = at
	a.play()
