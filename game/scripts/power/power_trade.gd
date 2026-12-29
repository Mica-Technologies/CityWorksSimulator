class_name PowerTrade
extends Crew
## The line technician's work at the power company: street lights, fuses, transformers, wires on the road, buried
## cable and the substations. A job is a list of acts, each done to a thing in the street with one of the
## three tools; PowerJobs lists them. What must come first, what is dangerous before it, what the report asks
## for and what the walk-through says all come from that one list.
##
## An act: {id, on, tool, do, hint, why, know, needs, safe, harm, read, part, check, skip, fx, say}. `tool` is
## look, hands, hold, stick, meter or call. `needs` must be done first or nothing happens. `safe` must be done
## first or it hurts, and `harm` says how; `bare` says it for the gloves alone, which then come last in `safe`.

const GRAB := 2.7                   # how far the hands reach
const POKE := 3.6                   # and the hot stick
const SHOCK := 40

var jobs := PowerJobs.new()
var lockers: Array[Usable] = []
var things := {}                    # id: Usable
var root: Node3D                    # what the job in hand put in the street
var pieces := {}
var swapped := {}                   # street lights that are LED now: light: head
var moved := {}                     # street lights on another pole: light: pole
var _undo: Array[Callable] = []     # puts back what a job changed, when it is over
var _later: Array = []              # [seconds left, Callable]
var _built := false
var _stick: Node3D
var _tip := Vector3.ZERO
var _read_t := 0.0


func _init() -> void:
	id = "power"
	title = "Power company"
	icon = "bolt"
	group = "Utilities"
	company = Maps.agency("power", "The power company")
	blurb = "Lines, transformers and street lights, overhead and under the street."
	pitch = "You're a line technician at %s. Figure out how much is dark and why, open it, tag it, test it and ground it before you touch it, then bring the lights back. The street lights are yours too." % company
	home = Maps.at("power")
	levels = ["Groundhand", "Apprentice", "Line technician", "Lead technician", "Troubleshooter"]
	steps = [0, 4, 10, 18, 30]
	parts = PowerKit.PARTS
	tools = PowerKit.TOOLS
	vehicle = "truck"
	works_within = [Truck.REACH - 2.5, Truck.REACH - 0.5]          # the bucket; some of the work hangs a little beside its place
	opinion = "What customers think"
	grant = "From the company for next week"
	remembers = "people remember"
	guide = PowerKit.GUIDE
	helper = PowerCoach.new()
	jobs.t = self
	jobs.loops.jobs = jobs
	parts = parts.merged(StreetLed.PARTS)
	guide = guide + [StreetLed.GUIDE]
	helper.tells = helper.tells.merged(StreetLed.TELLS)
	if PowerLoops.here():
		parts = parts.merged(PowerLoops.PARTS)
		guide = guide + [PowerLoops.GUIDE]
		helper.tells = helper.tells.merged(PowerLoops.TELLS)
	if DesertFaults.here():
		parts = parts.merged(DesertFaults.PARTS)
		guide = guide + [DesertFaults.GUIDE]
		helper.tells = helper.tells.merged(DesertFaults.TELLS)
	if HighLine.here():
		parts = parts.merged(HighLine.PARTS)
		guide = guide + [HighLine.GUIDE]
		helper.tells = helper.tells.merged(HighLine.TELLS)


func grid() -> PowerGrid:
	return game.main.world.grid


func _wire() -> void:
	GameState.deed.connect(func(what: String, _site: Variant, _info: Variant) -> void:
		if mine() and what == "no_cones":
			blame(8, "Went up with no cones out"))


func kinds() -> Dictionary:
	var all: Dictionary = PowerKit.KINDS.merged(StreetLed.KINDS)
	if PowerLoops.here():
		all = all.merged(PowerLoops.KINDS)
	if HighLine.here():
		all = all.merged(HighLine.KINDS)
	return all.merged(DesertFaults.KINDS).merged(DesertFaults.TOLD, true) if DesertFaults.here() else all


func alike(kind: String) -> Array:
	if PowerLoops.KINDS.has(kind):
		return PowerLoops.KINDS.keys()
	for g: Array in PowerKit.ALIKE:
		if kind in g:
			return g
	return []


func urgent() -> Array:
	return ["squirrel", "tree"] + (["wire_down", "pole_hit"] if level() >= 3 else []) + ((["loop"] if level() >= 1 else []) + (["car_pad"] if level() >= 3 else []) if PowerLoops.here() else []) + (["balloon"] + (["pole_fire"] if level() >= 2 else []) if DesertFaults.here() else []) + (["high_line"] if HighLine.here() and level() >= 3 else [])


func outfit() -> void:
	if lockers.is_empty():
		lockers = game.truck.be_line_truck()
		for u: Usable in lockers:
			_offer(u, "locker")
	_lay_changes()


## The hood, the gloves and the arc suit are hot to work in.
func burden() -> float:
	return 1.35 if not active.is_empty() and did_act("ppe") else 1.0


func hints() -> Array:
	return [[Keys.title("tablet"), game.devices.at_hand()], [Keys.title("torch"), "light"], [Keys.fill("{zoom}"), "look closely"]]


# ---------------------------------------------------------------- places

func _find_place(j: Dictionary) -> void:
	jobs.place(j)


## The next place of the job: the calls with more than one pole to them send you from one to the other.
func spot(j: Dictionary) -> Dictionary:
	var at: Vector3 = j.get("at", Vector3.ZERO)
	if is_same(j, active):
		var a := next()
		if not a.is_empty() and j.get("where", {}).has(a.on):
			at = j.where[a.on]
	return {"name": j.get("spot", ""), "at": at}


func marks() -> Array:
	var out := []
	for s: Dictionary in grid().subs:
		out.append([Vector3(s.p[0], s.p[1], s.p[2]), s.name, Color("e0a01e")])
	return out


func card_line(_j: Dictionary) -> String:
	if active.is_empty():
		return ""
	if active.kind == "light_street":
		return StreetLed.line(self)
	var n: int = active.get("dark", 0)
	return ("One customer without power" if n == 1 else "%d customers without power" % n) if n > 0 and not active.info.get("back", false) else ("Everybody has power" if n > 0 else "")


# ---------------------------------------------------------------- the list of acts

func acts() -> Array:
	return active.get("acts", [])


func did_act(a: String) -> bool:
	return active.info.get("did", {}).has(a)


func act_of(a: String) -> Dictionary:
	for q: Dictionary in acts():
		if q.id == a:
			return q
	return {}


## Whether an act may be left out as things stand: `maybe` is true, or something that says so.
func _may_skip(q: Dictionary) -> bool:
	var m: Variant = q.get("maybe", false)
	return m.call() if m is Callable else bool(m)


## The first act not done yet.
func next() -> Dictionary:
	for q: Dictionary in acts():
		if not did_act(q.id) and not _may_skip(q):
			return q
	return {}


## What can be done to a thing now with a kind of tool.
func _act_at(on: String, sorts: Array) -> Dictionary:
	if active.is_empty():
		return {}
	var first := {}
	for q: Dictionary in acts():
		if q.on == on and q.tool in sorts and not did_act(q.id):
			if first.is_empty():
				first = q
			if q.get("needs", []).all(did_act):
				return q
	return first


func in_hand() -> String:
	return {"hands": "hands", "keys": "stick", "meter": "meter"}[Kit.tool]


func do(a: Dictionary) -> void:
	for n: String in a.get("needs", []):
		if not did_act(n):
			GameState.toast.emit("Not yet. First, %s" % _low(act_of(n).get("do", "")), "warn")
			return
	for n: String in a.get("safe", []):
		if not did_act(n):
			var h: Array = a.get("harm", [SHOCK, "Touched a live line"])
			# Without the gloves is one mistake, and before it was proven dead another.
			if n == "ppe":
				h = a.get("bare", h)
			blame(h[0], h[1])
			if int(h[0]) >= 25:
				game.player.stun(1.6)
				return
			break
	var part: String = a.get("part", "")
	if part != "":
		if not Kit.has(part):
			GameState.toast.emit("You need %s. It's in the truck's bins." % Kit.a(part), "warn")
			return
		Kit.draw(part)
	active.info.get_or_add("did", {})[a.id] = true
	active.info.read = a.on if a.tool == "meter" else ""
	if a.has("fx"):
		a.fx.call()
	if a.has("say"):
		GameState.toast.emit(a.say, "good" if a.tool != "look" else "info")
	changed.emit()
	_look()


static func _low(s: String) -> String:
	return s.left(1).to_lower() + s.substr(1)


func checks() -> Array:
	var out := []
	for q: Dictionary in acts():
		if q.has("check") and (did_act(q.id) or not _may_skip(q)):
			out.append([q.check, did_act(q.id)])
	return out


## The work itself: what the report does not insist on, but a careful technician does.
func _craft(notes: Array) -> int:
	var n := 40
	for q: Dictionary in acts():
		if q.has("skip") and not did_act(q.id) and not _may_skip(q):
			n -= int(q.skip[0])
			notes.append([-int(q.skip[0]), q.skip[1]])
	return n


# ---------------------------------------------------------------- calls and the job page

func calls() -> Array:
	var out := []
	for q: Dictionary in acts():
		if q.tool == "call" and not did_act(q.id) and q.get("needs", []).all(did_act) and (not q.has("only") or q.only.call()):
			out.append(q)
	return out


func actions(_j: Dictionary) -> Array:
	var out := []
	for q: Dictionary in calls().slice(0, 1):
		out.append([q.hint, _call.bind(q), true])
	if too_far():
		out.append(["Move the truck there", func() -> void:
			game.windows.close()
			game.reach(spot(active).name, things[next().on].global_position, true), true])
	return out


func _call(q: Dictionary) -> void:
	do(q)
	pages.again()


func people() -> Array:
	var out := []
	for q: Dictionary in calls():
		out.append([q.hint, company + " operations" if not q.has("who") else q.who, _call.bind(q)])
	return out


## The next thing is up in the air and the truck stands out of reach of it.
func too_far() -> bool:
	var a := next()
	if a.is_empty() or not things.has(a.on) or not things[a.on].info.high:
		return false
	return not game.truck.can_reach(things[a.on].global_position)


## A map can have a kind of work and still no place for it, and there is nothing to begin then.
func take(j: Dictionary) -> void:
	if spot(j).name == "":
		open.erase(j)
		GameState.toast.emit("There's nowhere to do that right now. Pick another job.", "warn")
		return
	super(j)


# ---------------------------------------------------------------- things in the street

func _set_the_scene() -> void:
	things.clear()
	pieces.clear()
	_later.clear()
	_undo.clear()
	_built = false
	root = Node3D.new()
	add_child(root)
	active.where = {}
	active.acts = []
	jobs.begin(active)


## Everything of the job that stands in the street is put up when the street itself is there.
func _look() -> void:
	if not _built and far(active) < 260.0 and game.main.world.settled():
		_built = true
		jobs.build(active)
	if things.is_empty():
		return
	for k: String in things:
		var u: Usable = things[k]
		u.hold = 1.6 if not _act_at(k, ["hold"]).is_empty() else 0.0
		# Only what something can be done to now is there to be pointed at, and what was measured last.
		u.collision_layer = Usable.LAYER if k == active.info.get("read", "") or acts().any(func(q: Dictionary) -> bool: return q.on == k and not did_act(q.id) and q.get("needs", []).all(did_act)) else 0


func set_up() -> bool:
	return not active.is_empty() and not acts().is_empty()


func _clear_the_scene() -> void:
	# The newest first: what was changed twice goes back to what it was before either.
	while not _undo.is_empty():
		_undo.pop_back().call()
	_later.clear()
	if game.truck.raised:
		game.truck.lower()
	if _in_vault():
		_up_top()
	things.clear()
	pieces.clear()
	if root:
		root.queue_free()
		root = null
	grid().set_out("job")


# ---------------------------------------------------------------- a job half done

func built() -> bool:
	return _built


func pack_job() -> Dictionary:
	return _as_it_stands()


## The list of acts comes out the same for the same job, so what each has changed is done over in the order it was done.
## Whoever was down in the vault stands beside it, and climbs down again.
func unpack_job(d: Dictionary) -> bool:
	unpack_far(d)
	var did: Dictionary = active.info.get("did", {})
	if active.has("room") and did.has("down") and not did.has("up"):
		did.erase("down")
	var kept: Array = active.deeds.duplicate(true)
	var m := minutes
	for k: String in did.keys():
		var a := act_of(k)
		if a.is_empty():
			return false
		if a.has("fx") and not (active.has("room") and k in ["down", "up"]):
			a.fx.call()
		while not _later.is_empty():
			_later.pop_front()[1].call()
	active.deeds = kept
	minutes = m
	return true


func undo(f: Callable) -> void:
	_undo.append(f)


func later(seconds: float, f: Callable) -> void:
	_later.append([seconds, f])


## A thing that acts are done to. `frame` is where it is, front to -Z; `high` is up in the air.
func thing(name_: String, label: Variant, frame: Transform3D, size: Vector3, high := false, more := {}) -> Usable:
	var u := Usable.make(root, Vector3.ZERO, size, label)
	u.global_transform = frame
	u.info = {"high": high, "out": -frame.basis.z, "near": more.get("near", 0.0)}
	u.info.merge(more, true)
	things[name_] = u
	_offer(u, name_)
	return u


func _offer(u: Usable, on_: String) -> void:
	u.info.high = u.info.get("high", false)
	u.reach = 30.0 if u.info.high or u.info.get("far", false) else GRAB
	u.hint = _hint.bind(u, on_)
	u.act = _press.bind(u, on_)
	u.second = _work_at.bind(u, on_)
	u.second_hint = func() -> String:
		var a := _act_at(on_, ["hold"])
		return a.hint if not a.is_empty() and _close(u, "hold") else ""
	u.info.reading = _reading.bind(u, on_)


func _close(u: Usable, tool_: String) -> bool:
	var d := game.player.cam.global_position.distance_to(u.global_position)
	# Straight down, the bucket itself is in the way.
	if u.info.high and u.global_position.y < game.player.cam.global_position.y - 0.95:
		return false
	if u.info.has("under") and u.global_position.y < game.player.cam.global_position.y or u.info.get("over", false) and u.global_position.y > game.player.cam.global_position.y + 0.1:
		return false
	return d < float(u.info.get("arm", POKE if tool_ == "stick" else GRAB)) + 0.3


func _hint(u: Usable, on_: String) -> String:
	if active.is_empty():
		return ""
	var look := _act_at(on_, ["look"])
	if not look.is_empty() and look.get("needs", []).all(did_act):
		return look.hint
	var a := _act_at(on_, [in_hand()])
	if a.is_empty() or not _close(u, in_hand()):
		if u.info.high and not _act_at(on_, ["hands", "hold", "stick", "meter"]).is_empty() and not _close(u, in_hand()):
			if game.player.perch.is_empty():
				return "Go up in the bucket" if game.truck.can_reach(u.global_position) else "The truck is too far away for the boom"
			return "Take the bucket there"
	if not a.is_empty() and a.get("needs", []).all(did_act):
		return a.hint if in_hand() != "meter" else ""
	for q: Array in [["stick", 1], ["meter", 2], ["hands", 0]]:
		var b := _act_at(on_, [q[0]])
		if not b.is_empty() and q[0] != in_hand() and b.get("needs", []).all(did_act):
			return "%s (%s)" % [b.hint, _low(tools[q[1]])]
	return ""


func _press(u: Usable, on_: String) -> void:
	if active.is_empty():
		return
	var look := _act_at(on_, ["look"])
	if not look.is_empty() and look.get("needs", []).all(did_act):
		do(look)
		return
	if u.info.high and not _close(u, in_hand()):
		if game.truck.can_reach(u.global_position):
			game.truck.bring(u.global_position - Vector3(0, u.info.get("under", 0.0), 0), u.info.out)
		else:
			GameState.toast.emit("The boom reaches 40 feet. Drive the truck closer, or have it moved from the Jobs page.", "warn")
		return
	var a := _act_at(on_, [in_hand()])
	if in_hand() == "meter" or a.is_empty():
		return
	do(a)


func _work_at(u: Usable, on_: String) -> void:
	var a := _act_at(on_, ["hold"])
	if a.is_empty():
		return
	if not _close(u, "hold"):
		GameState.toast.emit("You're too far away. Get closer first.", "warn")
		return
	do(a)


## What the meter shows there: the newest measurement that has been taken, or the one to take now.
func _reading(u: Usable, on_: String) -> String:
	if active.is_empty() or not _close(u, "meter"):
		return ""
	var a := _act_at(on_, ["meter"])
	if not a.is_empty() and a.get("needs", []).all(did_act):
		_read_t += get_process_delta_time()
		if _read_t > 0.25:
			_read_t = 0.0
			do(a)
		return a.read
	var last := ""
	for q: Dictionary in acts():
		if q.on == on_ and q.tool == "meter" and did_act(q.id):
			last = q.read
	return last if last != "" else ("Nothing to read here yet" if not a.is_empty() else "")


# ---------------------------------------------------------------- what the jobs build with

func piece(name_: String, make_: Callable, frame: Transform3D) -> MeshInstance3D:
	gone(name_)
	var kit := {}
	make_.call(kit)
	var mi := MeshInstance3D.new()
	mi.mesh = GearCloseup.finish(kit)
	root.add_child(mi)
	mi.global_transform = frame
	pieces[name_] = mi
	return mi


func gone(name_: String) -> void:
	if pieces.has(name_) and is_instance_valid(pieces[name_]):
		pieces[name_].queue_free()
	pieces.erase(name_)


## Takes something of the builder's out of the street until the job is over.
func hide_(prefab: String, at: Vector3) -> void:
	var w: World = game.main.world
	w.set_shown(prefab, at, false)
	undo(func() -> void: w.set_shown(prefab, at, true))


func ground(p: Vector3) -> Vector3:
	p.y = game.main.world.ground(p, p.y, p.y + 2.5)
	return p


## The hot stick is in the hand, and not part of it.
func scenery() -> Array:
	return [root] if is_instance_valid(root) else []


# ---------------------------------------------------------------- lights changed for good

func _more() -> Dictionary:
	var a := {}
	var b := {}
	for i: int in swapped:
		a[str(i)] = swapped[i]
	for i: int in moved:
		b[str(i)] = moved[i]
	return {"swapped": a, "moved": b}


func _bring_back(d: Dictionary) -> void:
	for i: String in d.get("swapped", {}):
		swapped[int(i)] = int(d.swapped[i])
	for i: String in d.get("moved", {}):
		moved[int(i)] = int(d.moved[i])
	_lay_changes()


func _lay_changes() -> void:
	for i: int in swapped:
		if i < grid().n_lights:
			grid().set_head(i, swapped[i])
			grid().set_fault(i, PowerGrid.OK)
	for i: int in moved:
		if i < grid().n_lights:
			move_light(i, moved[i])


func move_light(i: int, pole: int) -> void:
	var g := grid()
	var was := g.light_foot(i)
	if was.distance_to(g.pole_at(pole)) < 1.0:
		return
	game.main.world.set_shown("line_arm", was, false)
	g.put_up("line_arm", Transform3D(Basis.looking_at(g.pole_front(pole), Vector3.UP), g.pole_at(pole)))
	g.move_light(i, pole)


# ---------------------------------------------------------------- every frame

func _work(delta: float) -> void:
	for q: Array in _later.duplicate():
		q[0] -= delta
		if q[0] <= 0.0:
			_later.erase(q)
			q[1].call()
	if active.get("kind") == "light_street":
		StreetLed.along(self)
	_hold(delta)


## Down into a vault and up again.
func down_to(at: Vector3, look: Vector3) -> void:
	var p := game.player
	p.global_position = at
	p.velocity = Vector3.ZERO
	p.face(atan2(-look.x, -look.z))


## Down in the room of the job, which goes away with it.
func _in_vault() -> bool:
	if not active.has("room"):
		return false
	var p: Vector3 = (active.room as Transform3D).affine_inverse() * game.player.global_position
	return absf(p.x) < 3.4 and absf(p.z) < 2.0 and p.y > -1.0 and p.y < 3.2


func _up_top() -> void:
	var at := ground(active.at + Vector3(0, 1.5, 0)) if not active.is_empty() else game.truck.global_position + game.truck.global_basis.x * 2.2
	down_to(at + Vector3(1.6, 0.1, 0), Vector3.LEFT)


## The hot stick in the hand, its hook on what is pointed at.
func _hold(delta: float) -> void:
	var pl := game.player
	var show_ := Kit.tool == "keys" and pl.truck == null and pl.bike == null and pl.close_up == null and pl.cam.current and not game.windows.busy()
	if _stick == null:
		if not show_:
			return
		_stick = _make_stick()
		add_child(_stick)
	if show_ and not _stick.visible:
		_tip = Vector3.ZERO
	_stick.visible = show_
	if not show_:
		return
	var b := pl.cam.global_basis
	var hand := pl.cam.global_position + b.x * 0.32 - b.y * 0.40 - b.z * 0.40
	var want := hand - b.z * 1.5 + b.y * 0.75 - b.x * 0.10
	if pl.target and is_instance_valid(pl.target) and pl.target.info.has("high") and hand.distance_to(pl.target.global_position) < POKE:
		want = pl.target.global_position + pl.target.info.get("out", Vector3.ZERO) * 0.12
	_tip = want if _tip == Vector3.ZERO else _tip.lerp(want, 1.0 - exp(-12.0 * delta))
	var way := _tip - hand
	var y := way.normalized()
	var side := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	_stick.global_transform = Transform3D(Basis(side, y, side.cross(y)), _tip)


static func _make_stick() -> Node3D:
	var kit := {}
	Hardware.tube(kit, "yellow", [Vector3(0, -2.6, 0), Vector3(0, -0.1, 0)], [0.017, 0.015], 12)
	for y: float in [-0.9, -1.8]:
		Hardware.tube(kit, "charcoal", [Vector3(0, y - 0.03, 0), Vector3(0, y + 0.03, 0)], [0.022, 0.022], 12)
	Hardware.tube(kit, "bare", [Vector3(0, -0.12, 0), Vector3(0, -0.02, 0), Vector3(0.03, 0.02, 0), Vector3(0.05, 0.0, 0)], [0.012, 0.010, 0.008, 0.006], 8)
	var mi := MeshInstance3D.new()
	mi.mesh = Hardware.commit(kit)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi
