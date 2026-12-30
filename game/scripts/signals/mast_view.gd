class_name MastView
extends RefCounted
## What is seen and done at a signal that gets new mast arms: marks on the ground, holes, new concrete, STOP signs, the crane.
## All of it goes by the state of the site, so a view can be built again at any step. See MastWork.

const CAGE := 0.36


## All that isn't a pole, after the poles.
static func rest(v: SiteView) -> void:
	var s := v.site
	if s.crane.size() == 4:
		_crane(v)
	if MastWork.surveying != s.id and s.masts.is_empty():
		return
	for pi: int in MastWork.masts(s):
		if not pi in MastWork.up(s):
			_spot(v, pi)
		if MastWork.at(s, pi) >= MastWork.BARE or pi in MastWork.up(s):
			# Where the old one was cut off and filled up.
			var kit := {}
			Hardware.tube(kit, "concrete", [Vector3(0, -0.3, 0), Vector3(0, 0.012, 0)], [0.55, 0.55], 20)
			_put(v, kit, MastWork.was(s.d.poles[pi]), Basis.IDENTITY)
		elif MastWork.at(s, pi) == MastWork.CUT:
			_footing(v, pi)
		if MastWork.at(s, pi) >= MastWork.SIGNED and MastWork.at(s, pi) < MastWork.WIRED:
			_stop_sign(v, pi)


static func _put(v: SiteView, kit: Dictionary, at: Vector3, b: Basis) -> Node3D:
	var n := Node3D.new()
	n.transform = Transform3D(b, at)
	v.add_child(n)
	if not kit.is_empty():
		var mi := MeshInstance3D.new()
		mi.mesh = Hardware.commit(kit)
		mi.visibility_range_end = 150.0
		n.add_child(mi)
	v._on_pavement(at, func() -> void:
		if GameState.truck and GameState.truck.world and is_instance_valid(n):
			n.position.y = GameState.truck.world.ground(at, at.y, at.y + 1.5))
	return n


## Where a new pole goes: paint, a hole, or concrete with its bolts. It lies with -Z along the arm.
static func _spot(v: SiteView, pi: int) -> void:
	var s := v.site
	var p: Dictionary = s.d.poles[pi]
	var st := MastWork.at(s, pi)
	if st >= MastWork.STOOD:
		return
	var kit := {}
	var b := Basis.looking_at(MastWork.dir(p), Vector3.UP)
	if s.masts.get("stage", 0) == MastWork.POURED or st == MastWork.FULL:
		_concrete(kit, st < MastWork.OLD)
	elif st >= MastWork.HOLE:
		_hole(kit, st >= MastWork.TURNED)
	elif not s.masts.is_empty() or MastWork.marked.has([s.id, pi]):
		_paint(kit, s.id * 7 + pi, not s.masts.is_empty())
	var n := _put(v, kit, MastWork.place(p), b)
	var u := Usable.make(n, Vector3(0, 0.3, 0), Vector3(1.0, 0.7, 1.0), "Place for the new pole")
	u.reach = 3.2
	v.uses["spot:%d" % pi] = u
	if st >= MastWork.HOLE and st <= MastWork.FULL:
		_dig(v, u, pi)
	elif MastWork.surveying == s.id and s.masts.is_empty():
		_survey(v, u, pi)
	elif st < MastWork.OLD:
		u.label = "New foundation, its concrete is hard" if s.masts.get("wait", 0) == 0 and s.masts.stage == MastWork.POURED else "New foundation, its concrete is still curing" if s.masts.stage == MastWork.POURED else "Marks for a new foundation"
	else:
		u.queue_free()
		v.uses.erase("spot:%d" % pi)


## White for the hole, and the colors of the owners of what lies near it: red for electric, orange for telephone, yellow for gas.
static func _paint(kit: Dictionary, seed_: int, called: bool) -> void:
	for i in 12:
		var a := TAU * i / 12.0
		Hardware.box(kit, "white", Transform3D(Basis(Vector3.UP, -a), Vector3(cos(a) * 0.5, 0.012, sin(a) * 0.5)), Vector3(0.022, 0.002, 0.07))
	for r: float in [PI / 4.0, -PI / 4.0]:
		Hardware.box(kit, "white", Transform3D(Basis(Vector3.UP, r), Vector3(0, 0.012, 0)), Vector3(0.02, 0.002, 0.2))
	if not called:
		return
	for i in 2:
		var key: String = ["red", "w_orange", "border"][(seed_ + i) % 3]
		var b := Basis(Vector3.UP, 0.25 * ((seed_ >> i) % 3 - 1))
		for k in 4:
			Hardware.box(kit, key, Transform3D(b, b * Vector3((1.0 + 0.25 * i) * (1 if i else -1), 0.012, -1.2 + k * 0.8)), Vector3(0.025, 0.002, 0.2))


static func _bolts(kit: Dictionary, turn: float, caps: bool) -> void:
	var b := Basis(Vector3.UP, turn)
	for q: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
		var at := b * Vector3(q.x * 0.23, 0, q.y * 0.23)
		Hardware.tube(kit, "galv", [at, at + Vector3(0, 0.18, 0)], [0.018, 0.018], 6)
		if caps:
			Hardware.tube(kit, "w_orange", [at + Vector3(0, 0.12, 0), at + Vector3(0, 0.20, 0)], [0.032, 0.028], 8)


static func _hole(kit: Dictionary, turned: bool) -> void:
	Hardware.tube(kit, "dark", [Vector3(0, -0.02, 0), Vector3(0, 0.014, 0)], [0.47, 0.47], 24)
	# The rim of a paper tube, and the cage of steel bars in it.
	for i in 24:
		var a := TAU * i / 24.0
		Hardware.box(kit, "paint_tan", Transform3D(Basis(Vector3.UP, -a), Vector3(cos(a) * 0.48, 0.05, sin(a) * 0.48)), Vector3(0.008, 0.06, 0.066))
	var ring := []
	var rs := []
	for i in 17:
		ring.append(Vector3(cos(TAU * i / 16.0) * CAGE, 0.06, sin(TAU * i / 16.0) * CAGE))
		rs.append(0.007)
	Hardware.tube(kit, "w_brown", ring, rs, 5)
	for i in 8:
		var a := TAU * i / 8.0
		var at := Vector3(cos(a) * CAGE, 0, sin(a) * CAGE)
		Hardware.tube(kit, "w_brown", [at, at + Vector3(0, 0.11, 0)], [0.012, 0.012], 6)
	# The wooden template that holds the bolts, on two boards across the hole.
	var turn := 0.0 if turned else 0.33
	var b := Basis(Vector3.UP, turn)
	for x: float in [-0.23, 0.23]:
		Hardware.box(kit, "wood", Transform3D(b, b * Vector3(x, 0.125, 0)), Vector3(0.05, 0.02, 0.72))
	for z: float in [-0.23, 0.23]:
		Hardware.box(kit, "wood", Transform3D(b, b * Vector3(0, 0.155, z)), Vector3(0.36, 0.012, 0.05))
	_bolts(kit, turn, false)


## The old foundation with its bolts burned off. It is broken out with a jackhammer.
static func _footing(v: SiteView, pi: int) -> void:
	var s := v.site
	var kit := {}
	Hardware.tube(kit, "concrete", [Vector3(0, -0.3, 0), Vector3(0, 0.02, 0)], [0.55, 0.55], 24)
	for q: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
		Hardware.tube(kit, "w_brown", [Vector3(q.x * 0.2, 0, q.y * 0.2), Vector3(q.x * 0.2, 0.034, q.y * 0.2)], [0.018, 0.018], 6)
	var n := _put(v, kit, MastWork.was(s.d.poles[pi]), Basis.IDENTITY)
	var b := BreakUp.make(Vector2(0.55, 0.55), "concrete", true)
	var key := [s.id, pi]
	b.broken = float(MastWork.chipped.get(key, 0.0))
	b.position.y = 0.022
	n.add_child(b)
	var u := Usable.make(n, Vector3(0, 0.12, 0), Vector3(1.1, 0.35, 1.1), "Foundation of the old pole")
	u.reach = 3.2
	u.hold = 9.0
	u.second_hint = SAY[MastWork.CUT]
	u.info.done = b.broken
	u.second = func() -> void:
		if MastWork.at(s, pi) == MastWork.CUT:
			MastWork.chipped.erase(key)
			_did(s, pi, MastWork.CUT)
	PowerTool.give(u, "jackhammer", {"body": b, "when": func() -> bool: return MastWork.at(s, pi) == MastWork.CUT, "keep": func(k: float) -> void: MastWork.chipped[key] = k})
	v.uses["mast:%d" % pi] = u


static func _did(s: SignalSite, pi: int, st: int) -> void:
	MastWork.step(s, pi)
	GameState.deed.emit("mast", s, [pi, st])
	GameState.toast.emit(DONE[st], "good")
	GameState.remake.emit(s)


static func _concrete(kit: Dictionary, caps: bool) -> void:
	Hardware.tube(kit, "concrete", [Vector3(0, -0.5, 0), Vector3(0, 0.035, 0)], [0.47, 0.47], 24)
	Hardware.tube(kit, "conduit", [Vector3(0, 0, 0), Vector3(0, 0.12, 0)], [0.05, 0.05], 14)
	_bolts(kit, 0.0, caps)


## A STOP sign on a stand, at the right of the lanes that have no signal for now. Its bottom is a foot or more off the ground, as the
## Manual allows for a portable one.
static func _stop_sign(v: SiteView, pi: int) -> void:
	var s := v.site
	for a: Dictionary in s.d.approaches:
		if int(a.phase) != int(s.d.poles[pi].arms[0].phase):
			continue
		var h := Vector3(a.heading[0], 0, a.heading[1]).normalized()
		var right := h.cross(Vector3.UP)
		var o := 0.0
		for l: Dictionary in a.lanes:
			o = maxf(o, float(l.o))
		var at := Vector3(a.stop[0], a.stop[1], a.stop[2]) + right * (o + 2.5)
		var kit := {}
		for e: float in [-1.0, 1.0]:
			Hardware.tube(kit, "galv", [Vector3(e * 0.5, 0.02, 0.45), Vector3(0, 0.45, 0)], [0.014, 0.014], 6)
			Hardware.tube(kit, "galv", [Vector3(e * 0.5, 0.02, -0.45), Vector3(0, 0.45, 0)], [0.014, 0.014], 6)
		Hardware.tube(kit, "galv", [Vector3(0, 0.40, 0), Vector3(0, 1.70, 0)], [0.018, 0.018], 6)
		# It looks back at the drivers.
		var n := _put(v, kit, at, Basis.looking_at(-h, Vector3.UP))
		var f := SignBoard.sign_("R1-1", Vector2(0.762, 0.762), 0.1)
		f.position = Vector3(0, 1.35, -0.025)
		f.rotation.y = PI
		n.add_child(f)
		return


# ---------------------------------------------------------------- the survey and the foundations

static func _survey(v: SiteView, u: Usable, pi: int) -> void:
	var s := v.site
	u.hold = 1.5
	if MastWork.marked.has([s.id, pi]):
		u.label = "Place for the new pole, marked in white"
		return
	u.second_hint = "Mark the new foundation"
	u.second = func() -> void:
		if MastWork.surveying != s.id:
			return
		MastWork.marked[[s.id, pi]] = true
		GameState.deed.emit("marked", s, pi)
		GameState.toast.emit("Marked in white, four feet behind the old pole. The utilities get two full working days to mark what lies under it.", "good")
		GameState.remake.emit(s)


## The old pole while a signal is surveyed.
static func measure(v: SiteView, u: Usable, pi: int) -> void:
	var s := v.site
	var p: Dictionary = s.d.poles[pi]
	u.label = "Mast arm for %s" % MastWork.corner(s, pi)
	u.hold = 2.0
	u.second_hint = func() -> String: return "Check it and measure the arm" if MastWork.surveying == s.id else ""
	u.second = func() -> void:
		if MastWork.surveying != s.id:
			return
		var g: PowerGrid = GameState.truck.world.grid if GameState.truck and GameState.truck.world else null
		var near := not MastWork.wires(g, p).is_empty()
		GameState.deed.emit("surveyed", s, pi)
		GameState.toast.emit("%s The new arm has to be %s long.%s" % [["There's rust under the paint at the weld.", "A thin crack runs along the weld of the arm.", "The base plate is thin with rust."][(s.id + pi) % 3], feet(MastWork.reach(p)),
			" Power lines pass within ten feet. The power company will cover them before the crane comes." if near else " Nothing hangs over it."], "warn" if near else "info")


static func feet(x: float) -> String:
	var n := ceili(x * 12.0 - 0.01)
	return "%d ft %d in" % [n / 12, n % 12]


static func _dig(v: SiteView, u: Usable, pi: int) -> void:
	var s := v.site
	var st := MastWork.at(s, pi)
	u.label = ["Hole for the new pole", "Hole, %.1f feet deep" % MastWork.depth(s, pi), "Hole, 12 feet deep, its bolts out of line", "Hole, its bolts in line with the arm", "New concrete, still wet"][st]
	u.hold = 2.5
	u.second_hint = ["Measure how deep it is", "Turn the bolts in line with the arm", "Turn the bolts in line with the arm", "Have the concrete poured", ""][st]
	if st == MastWork.SHALLOW:
		u.hint = "Send the crew back to digging"
		u.act = func() -> void:
			if MastWork.at(s, pi) != MastWork.SHALLOW:
				return
			s.raising[pi] = MastWork.MEASURED
			GameState.deed.emit("deeper", s, pi)
			GameState.toast.emit("The drill takes out another two and a half feet. Now it's 12.", "good")
			GameState.remake.emit(s)
	u.second = func() -> void:
		if MastWork.at(s, pi) != st:
			return
		match st:
			MastWork.HOLE:
				var short := MastWork.short(s) == pi
				s.raising[pi] = MastWork.SHALLOW if short else MastWork.MEASURED
				GameState.toast.emit("%.1f feet. The plan wants 12." % (9.5 if short else 12.0) if short else "12 feet, as the plan wants. The cage stands clear of the sides all around.", "warn" if short else "good")
				GameState.deed.emit("measured", s, pi)
			MastWork.SHALLOW, MastWork.MEASURED:
				if st == MastWork.SHALLOW:
					GameState.deed.emit("shallow", s, pi)
					GameState.toast.emit("The inspector stops you there: the hole is two and a half feet short. The crew digs the rest first.", "danger")
				s.raising[pi] = MastWork.TURNED
				if st == MastWork.MEASURED:
					GameState.toast.emit("The bolts are square to the arm. Once they're in concrete, nobody can turn them.", "good")
				v._noise("wrench", u.global_position)
			MastWork.TURNED:
				s.raising[pi] = MastWork.FULL
				GameState.deed.emit("poured", s, pi)
				GameState.toast.emit("It's full, and smooth on top. Caps go on the bolts.", "good")
			_:
				return
		GameState.remake.emit(s)


# ---------------------------------------------------------------- a corner

const SAY := {
	MastWork.OLD: "Have STOP signs put out for this approach", MastWork.SIGNED: "Take the wires of the arm apart", MastWork.LOOSE: "Have the crane take the arm down", MastWork.NO_ARM: "Have the crane take the pole down",
	MastWork.CUT: "Break out the old foundation",
	MastWork.BARE: "Have the crane set the new pole", MastWork.STOOD: "Tighten the nuts, corner to corner", MastWork.TIGHT: "Have the crane hang the new arm", MastWork.HUNG: "Join the wires of the new arm"}
const DONE := {
	MastWork.OLD: "STOP signs stand where drivers will look for the signal.", MastWork.SIGNED: "Every wire of this arm is off and has a cap.", MastWork.LOOSE: "The old arm is on the bed of the truck.", MastWork.NO_ARM: "The old pole is down, and its bolts are cut off. Its foundation still has to go.",
	MastWork.CUT: "The old foundation is broken out down past the sidewalk. The crew fills the hole.",
	MastWork.BARE: "It stands on its bolts. The crew levels it with the nuts underneath.", MastWork.STOOD: "All of them are tight, and the pole is plumb.", MastWork.TIGHT: "The arm is up, with its new heads, the street name sign and the wires. Now join them at the foot of the pole.", MastWork.HUNG: "Every wire is joined to its own color. Now aim the new heads."}


## One place to do all of a corner at: the foot of the pole that stands, or the new bolts.
static func corner(v: SiteView, parent: Node3D, at: Vector3, pi: int) -> void:
	var s := v.site
	var st := MastWork.at(s, pi)
	var nuts := st == MastWork.STOOD
	if nuts:
		at.y = 0.55
	var u := Usable.make(parent, at, Vector3(0.95, 1.1 if nuts else 0.9, 0.95), {MastWork.BARE: "New foundation, its concrete is hard", MastWork.STOOD: "New pole, its nuts are loose", MastWork.TIGHT: "New pole", MastWork.HUNG: "New mast arm, not wired yet", MastWork.WIRED: "New mast arm"}.get(st, "Old mast arm for %s" % MastWork.corner(s, pi)))
	v.uses["mast:%d" % pi] = u
	u.reach = 3.2
	u.hold = 6.0 if nuts else 5.0 if st in [MastWork.SIGNED, MastWork.HUNG] else 2.0
	if nuts:
		# Across the plate each time, so the pole stays plumb.
		var b := Basis.looking_at(MastWork.dir(s.d.poles[pi]), Vector3.UP)
		var l := [Vector2(1, 1), Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1)].map(func(q: Vector2) -> Vector3: return b * Vector3(q.x * 0.23, 0, q.y * 0.23) + Vector3(0, 0.17 - at.y, 0))
		PowerTool.give(u, "impact", {"nuts": l, "way": Vector3.UP, "when": func() -> bool: return MastWork.at(s, pi) == st})
	if not SAY.has(st):
		return
	var lifts := st in [MastWork.LOOSE, MastWork.NO_ARM, MastWork.BARE, MastWork.TIGHT]
	u.second_hint = func() -> String:
		if lifts and v.crane == null:
			return "Bring the truck closer and set out the cones. The crane parks beside it" if GameState.truck.cones == false else "The crane has no place to stand here"
		return "" if lifts and v.crane.busy else SAY[st]
	u.second = func() -> void:
		if MastWork.at(s, pi) != st or lifts and (v.crane == null or v.crane.busy):
			return
		if st in [MastWork.SIGNED, MastWork.HUNG]:
			if MastWork.live(s, pi):
				GameState.deed.emit("live_wire", s, pi)
				GameState.toast.emit("Those wires were live at 120 V. In the cabinet, switch to flash and lift them first.", "danger")
				v._noise("zap", u.global_position)
			else:
				v._noise("unplug", u.global_position)
		var then := func() -> void:
			if MastWork.at(s, pi) != st:
				return
			if st == MastWork.SIGNED:
				MastWork.unplug(s, pi)
				GameState.deed.emit("mast", s, [pi, st])
				GameState.toast.emit(DONE[st], "good")
				GameState.remake.emit(s)
			else:
				_did(s, pi, st)
		if lifts and not GameState.automated:
			_lift(v, pi, st, then)
		else:
			then.call()


# ---------------------------------------------------------------- the crane and what it carries

static func _key(s: SignalSite, new: bool) -> String:
	return str(s.masts.get("finish", "galv")) if new else {"black": "black"}.get(s.d.style, "galv")


## A pole that hangs by its upper part, or an arm by its middle with its heads in bags.
static func _load(s: SignalSite, pi: int, arm: bool, new: bool) -> Node3D:
	var p: Dictionary = s.d.poles[pi]
	var a: Dictionary = p.arms[0]
	var more: float = (MastWork.BACK if new else 0.0) - float(p.get("back", 0.0))
	var long: float = a.len + more
	var kit := {}
	var by := Vector3(0, float(p.get("h", 7.4)) * 0.7, 0)
	var r := clampf(0.13 + long * 0.0045, 0.15, 0.21)
	if arm:
		by = MastWork.dir(p) * long * 0.45 + Vector3(0, a.y, 0)
		Hardware.arm(kit, _key(s, new), MastWork.dir(p), long, a.y, r * 0.85, s.d.style == "black")
		for h: int in MastWork.heads(s, pi):
			var q: Dictionary = s.d.heads[h]
			var f := Transform3D(Basis.looking_at(-Vector3(q.h[0], 0, q.h[1]), Vector3.UP), MastWork.dir(p) * (float(q.u) + more) + Vector3(0, a.y, 0) - Vector3(q.h[0], 0, q.h[1]) * 0.3)
			Hardware.box(kit, "paint_tan" if new else "dull", f, Vector3(0.31, 0.62, 0.16))
	else:
		Hardware.tube(kit, _key(s, new), [Vector3.ZERO, Vector3(0, float(p.get("h", 7.4)), 0)], [r, r * 0.72], 18)
		Hardware.box(kit, _key(s, new), Transform3D(Basis.IDENTITY, Vector3(0, 0.02, 0)), Vector3(r + 0.12, 0.022, r + 0.12))
	var n := Node3D.new()
	var mi := MeshInstance3D.new()
	mi.mesh = Hardware.commit(kit)
	mi.position = -by
	n.add_child(mi)
	n.set_meta("by", by)
	return n


## How a load lies on the bed: along the truck, its thick end at the back.
static func _lying(v: SiteView, pi: int, arm: bool, new: bool) -> Transform3D:
	var side := (0.35 if arm else 0.8) * (1.0 if new else -1.0)
	var t := v.crane.bed(side)
	var back := t.basis.z
	if arm:
		var d := MastWork.dir(v.site.d.poles[pi])
		# From along the arm to along the truck, with the heads lying flat.
		var from := Basis.looking_at(d, Vector3.UP)
		return Transform3D(Basis.looking_at(-back, t.basis.x) * from.inverse(), t.origin + Vector3(0, 0.25, 0) - back * 0.6)
	return Transform3D(Basis(t.basis.x, -back, t.basis.y), t.origin - back * 1.5)


static func _lift(v: SiteView, pi: int, st: int, then: Callable) -> void:
	var s := v.site
	var arm := st in [MastWork.LOOSE, MastWork.TIGHT]
	var new := st in [MastWork.BARE, MastWork.TIGHT]
	var load_ := _load(s, pi, arm, new)
	var foot := MastWork.place(s.d.poles[pi]) if new else MastWork.was(s.d.poles[pi])
	var up := Transform3D(Basis.IDENTITY, foot + Vector3(load_.get_meta("by")))
	var down := _lying(v, pi, arm, new)
	if new:
		v.crane.find_child("bed_%s" % ("arm" if arm else "pole"), false, false).hide()
	else:
		v.poles[pi].hide()
		if arm:
			# The pole goes on standing without it.
			var stays := _load(s, pi, false, false)
			stays.position = foot + Vector3(stays.get_meta("by"))
			v.add_child(stays)
	v._noise("wrench", foot)
	v.crane.carry(load_, down if new else up, up if new else down, then)


## The covers the power company has put over its wires where the crane swings.
static func _covers(v: SiteView, pi: int) -> void:
	var g: PowerGrid = GameState.truck.world.grid if GameState.truck and GameState.truck.world else null
	var p: Dictionary = v.site.d.poles[pi]
	var mid := MastWork.place(p) + MastWork.dir(p) * 3.0
	var kit := {}
	for q: Array in MastWork.wires(g, p):
		for w: Array in g.lines(q[0], q[1]):
			# As much of it as is near: a sleeve for every five feet.
			var n := maxi(2, int(w[0].distance_to(w[1]) / 1.5))
			var pts := []
			for i in n + 1:
				var at := PowerGrid._hung(w[0], w[1], w[2], float(i) / n)
				if Vector2(at.x - mid.x, at.z - mid.z).length() < 9.0:
					pts.append(at)
			if pts.size() > 1:
				Hardware.tube(kit, "w_orange", pts, pts.map(func(_a: Vector3) -> float: return 0.045), 8)
				for i in range(1, pts.size() - 1):
					Hardware.tube(kit, "w_orange", [pts[i] - (pts[i + 1] - pts[i]).normalized() * 0.09, pts[i] + (pts[i + 1] - pts[i]).normalized() * 0.09], [0.062, 0.062], 8)
	if kit.is_empty():
		return
	var mi := MeshInstance3D.new()
	mi.mesh = Hardware.commit(kit)
	mi.visibility_range_end = 250.0
	v.add_child(mi)


static func _crane(v: SiteView) -> void:
	var s := v.site
	v.crane = CraneTruck.make(s.crane)
	v.add_child(v.crane)
	var pi := -1
	for k: int in s.raising:
		pi = k
	if pi < 0:
		return
	_covers(v, pi)
	var st := MastWork.at(s, pi)
	for q: Array in [["bed_pole", false, true, st < MastWork.STOOD], ["bed_arm", true, true, st < MastWork.HUNG], ["old_pole", false, false, st >= MastWork.CUT], ["old_arm", true, false, st >= MastWork.NO_ARM]]:
		if q[3]:
			var n := _load(s, pi, q[1], q[2])
			n.name = q[0]
			n.top_level = true
			v.crane.add_child(n)
			n.global_transform = _lying(v, pi, q[1], q[2])
	var d := MastWork.dir(s.d.poles[pi])
	var at := MastWork.place(s.d.poles[pi])
	for i in 2:
		var stand := at - d * 0.9 + d.cross(Vector3.UP) * (1.3 if i else -1.3)
		stand.y = GameState.truck.world.ground(stand, at.y, at.y + 1.5) if GameState.truck and GameState.truck.world else at.y
		v.crane.hand(stand, at - stand, s.id * 13 + i)
