class_name TrashMate
extends Node
## Two on one garbage truck. Whoever has the round says what stands at the stops near by; another player who walks up to
## it can load it, look under a lid, tag what cannot go in and take an empty cart back. They ask, and the one with the
## round does it: carts, truck and marks are only ever changed on that computer, and everybody sees it from there.
##
## It does nothing while nobody else is in the company.

const REACH := 14.0                  # metres from the hopper within which something is carried to it
const SEE := 30.0                    # and from the player within which there is something to point at
const MOST := 60                     # things of one round at a time
const WHATS := ["load", "tag", "back"]

var crew: Sanitation
var rows := {}                       # "2" -> [[number, "cart", "item" or "empty", its name, what is wrong with it, where], ...]
var asks := {}                       # "2:number" -> [what, who asks, why not]
var _own := []
var _things := {}                    # number -> the thing itself, of this player's own round
var _flights: Array[Dictionary] = []
var _spots := {}                     # "2:number" -> Usable
var _looked := {}                    # "2:number" -> true: the lid has been up
var _t := 0.0


func tables() -> Array:
	return [["trash.round", _rounds, _hear, false, Callable(), func(k: Variant, v: Variant) -> bool: return Fit.word(k, 20) and (v == null or sound(v))],
		["trash.ask", func() -> Dictionary: return asks, _asked, false, Callable(), func(k: Variant, v: Variant) -> bool: return Fit.word(k, 60) and (v == null or v is Array and v.size() == 3 and (v[0] is String and v[0] in WHATS + ["no"]) and v[1] is int and Fit.word(v[2], 200))]]


static func sound(v: Variant) -> bool:
	return v is Array and v.size() <= MOST and v.all(func(q: Variant) -> bool:
		return q is Array and q.size() == 5 and q[0] is int and q[1] is String and q[1] in ["cart", "item", "empty"] and Fit.word(q[2], 80) and Fit.word(q[3], 80) and Wire.spot(q[4]))


func _rounds() -> Dictionary:
	var out := rows.duplicate()
	if not _own.is_empty():
		out[str(Party.me())] = _own
	return out


func _hear(k: Variant, v: Variant) -> void:
	if k == str(Party.me()):
		return
	if v == null:
		rows.erase(k)
	else:
		rows[k] = v
	_t = 0.0


func _asked(k: Variant, v: Variant) -> void:
	if v == null:
		asks.erase(k)
	else:
		asks[k] = v


func _process(delta: float) -> void:
	if not Party.on or Party.mates.is_empty():
		if not (_own.is_empty() and rows.is_empty() and asks.is_empty() and _spots.is_empty()):
			_own = []
			_things = {}
			rows = {}
			asks = {}
			_put_away([])
		return
	_answers()
	_t -= delta
	if _t > 0.0:
		return
	_t = 0.25
	_list()
	_point()


# ---------------------------------------------------------------- the one with the round

## What there is to do at the stops that are up.
func _list() -> void:
	var was := {}
	for q: Array in _own:
		was[q[0]] = q[4]
	_own = []
	_things = {}
	if not crew.mine() or crew.active.is_empty() or not is_instance_valid(crew.route):
		return
	var r := crew.route
	var h := TrashHands.of(crew.game.player)
	var list := []
	for s in r.stops:
		if s.up and not s.done:
			for e: Dictionary in s.elems:
				if is_instance_valid(e.node) and (e.got == "" or e.what == "cart" and e.got == "take" and not r.put_back(s, e.node)):
					list.append(e.node)
	list.append_array(r.litter(crew.truck.global_position, SEE))
	for n: Node3D in list:
		if _own.size() >= MOST or n == h.item or n == h.cart or n.has_meta("flies") or not (n is TrashItem or n is TrashCart and not n.hung):
			continue
		var k := n.get_instance_id()
		_things[k] = n
		var wrong: String = n.wrong() if n is TrashCart else (n.kind if TrashItem.KINDS[n.kind].has("no") else "")
		var kg: float = n.weight() if n is TrashCart else n.kg
		var name_: String = n.words() + ("" if n is TrashCart and n.empty else ", %.0f lb" % (kg * TransferStation.LB))
		if n is TrashItem and TrashItem.KINDS[n.kind].get("bulky", false):
			name_ += ", sticker paid" if n.sticker else ", no sticker"
		var at := n.global_position.snapped(Vector3.ONE * 0.1)
		if was.has(k) and at.distance_to(was[k]) < 0.4:
			at = was[k]                      # a bag that only settles is not told again
		_own.append([k, "item" if n is TrashItem else ("empty" if n.empty else "cart"), name_, TrashItem.KINDS[wrong].name.to_lower() if wrong != "" else "", at])


## What others have asked for, and what they were told.
func _answers() -> void:
	var me := str(Party.me())
	for k: String in asks.keys():
		var v: Array = asks[k]
		if k.get_slice(":", 0) == me and v[0] != "no":
			var no := do_(v[0], int(k.get_slice(":", 1)))
			if no == "":
				asks.erase(k)
			else:
				asks[k] = ["no", v[1], no]
		elif v[0] == "no" and v[1] == Party.me():
			GameState.toast.emit(v[2], "warn")
			asks.erase(k)
		elif v[0] == "no" and k.get_slice(":", 0) == me and not Party.who.has(v[1]):
			asks.erase(k)


## Does what a mate asks. What is wrong comes back in words.
func do_(what: String, k: int) -> String:
	var n: Variant = _things.get(k)
	var t := crew.truck
	if not is_instance_valid(n) or not is_instance_valid(crew.route) or n.is_queued_for_deletion() or n.has_meta("flies"):
		return "That's taken care of already."
	var h := TrashHands.of(crew.game.player)
	if n == h.item or n == h.cart or n is TrashCart and n.hung:
		return "Somebody has that one already."
	if n.tagged:
		return "It has a tag on it. It stays here."
	if what == "tag":
		h.tag_it(n)
		return ""
	if what == "back":
		if not n is TrashCart or not n.empty:
			return "That one isn't empty yet."
		var s: Dictionary = n.stop
		var e: Dictionary = n.get_meta("elem", {})
		var at: Vector3 = s.at + s.t * float(e.get("along", 0.0)) + s.r * float(e.get("across", 0.0))
		at.y = crew.game.main.world.ground(at, s.at.y)
		var to := Transform3D(Basis(Vector3.UP, atan2(s.r.x, s.r.z)), at)
		_fly(n, func() -> Transform3D: return to, func() -> void: n.hang(false))
		return ""
	if absf(t.speed) > 0.3:
		return "The truck is still moving."
	if Vector2(n.global_position.x - t.to_global(t.hopper_mid()).x, n.global_position.z - t.to_global(t.hopper_mid()).z).length() > REACH:
		return "The truck is too far away for that."
	if n is TrashItem:
		if t.p.type == "front":
			return "Nothing is loaded into this truck by hand."
		if n.kg > TrashHands.PULL:
			return "That's too heavy for one person."
		if t.moving_plates():
			return "The plates are moving. Wait for them to stop."
		if t.packer.no_room(Packer.loose(n.kind, n.size)):
			return Packer.HOPPER_FULL
		_fly(n, func() -> Transform3D: return Transform3D(n.global_basis, t.to_global(t.hopper_mid() + Vector3(0, 0.5, 0.9 if t.p.type == "rear" else 0.0))), func() -> void:
			if t.moving_plates() or t.packer.no_room(Packer.loose(n.kind, n.size)):
				n.freeze = false         # it changed on the way: it drops behind the truck, and can be picked up again
			else:
				t.toss(n))
		return ""
	if t.p.type != "rear":
		return "This truck takes its carts from the cab."
	if n.empty:
		return "That one is empty."
	if t.cart or _flights.any(func(f: Dictionary) -> bool: return f.node is TrashCart and not f.node.empty):
		return "Another cart is on the tipper."
	t.packer.coming = 0.0
	var no := t.packer.why_not("tip")
	if no != "":
		return no
	_fly(n, func() -> Transform3D: return t.rig.tipper.global_transform * Transform3D(Basis.IDENTITY, Vector3(0, -0.6, 0.6)), func() -> void:
		n.hang(false)
		if t.cart:
			return
		t.hook(n)
		t._tell(t.packer.press("tip")))
	return ""


## Carried there: along the ground for a cart, in an arc for what is thrown.
func _fly(n: Node3D, to: Callable, then: Callable) -> void:
	n.set_meta("flies", true)
	if n is TrashCart:
		n.hang(true)
	else:
		n.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
		n.freeze = true
	var far := n.global_position.distance_to((to.call() as Transform3D).origin)
	_flights.append({"node": n, "from": n.global_transform.orthonormalized(), "to": to, "then": then, "t": 0.0, "for": clampf(far / (3.0 if n is TrashCart else 4.5), 0.4, 4.5)})


func _physics_process(delta: float) -> void:
	if _flights.is_empty():
		return
	for f: Dictionary in _flights.duplicate():
		if not is_instance_valid(f.node) or not is_instance_valid(crew.truck):
			_flights.erase(f)
			continue
		f.t = minf(1.0, f.t + delta / f["for"])
		var at := (f.from as Transform3D).interpolate_with((f.to.call() as Transform3D).orthonormalized(), smoothstep(0.0, 1.0, f.t))
		if f.node is TrashItem:
			at.origin.y += sin(f.t * PI) * 0.8
		f.node.global_transform = at
		if f.t >= 1.0:
			_flights.erase(f)
			f.node.remove_meta("flies")
			f.then.call()


# ---------------------------------------------------------------- the one who helps

func ask(what: String, k: String) -> void:
	if TrashHands.of(crew.game.player).busy():
		GameState.toast.emit("Your hands are full.", "warn")
	elif not asks.has(k):
		asks[k] = [what, Party.me(), ""]


## Something to point at for each thing of another's round that is near.
func _point() -> void:
	var near := []
	var me := crew.game.player.global_position
	for id: String in rows:
		for q: Array in rows[id]:
			if me.distance_to(q[4]) > SEE:
				continue
			var k := "%s:%d" % [id, q[0]]
			near.append(k)
			var u: Usable = _spots.get(k)
			if u and u.info.way != q[1]:
				u.queue_free()
				u = null
			if u == null:
				u = _spot(k, id, q)
				_spots[k] = u
			u.info.q = q
			u.global_position = q[4] + Vector3(0, 0.55 if q[1] != "item" else 0.0, 0)
	_put_away(near)


func _put_away(but: Array) -> void:
	for k: String in _spots.keys():
		if k not in but:
			if is_instance_valid(_spots[k]):
				_spots[k].queue_free()
			_spots.erase(k)
			_looked.erase(k)


func _spot(k: String, id: String, q: Array) -> Usable:
	var whose := func() -> String: return str(Party.who.get(int(id), {}).get("name", "your partner"))
	var wait := func(text: String) -> String: return "One moment" if asks.has(k) else text
	var cart: bool = q[1] != "item"
	var u := Usable.make(crew.game.main, q[4], Vector3(0.7, 1.15, 0.8) if cart else Vector3(0.7, 0.7, 0.7), "")
	u.info = {"way": q[1], "q": q}
	u.label = func() -> String: return u.info.q[2] + (" (%s inside)" % u.info.q[3] if cart and _looked.has(k) and u.info.q[3] != "" else "")
	if q[1] == "empty":
		u.act = ask.bind("back", k)
		u.hint = func() -> String: return wait.call("Take it back to the curb")
		return u
	u.act = ask.bind("load", k)
	u.hint = func() -> String: return wait.call(("Tip it into %s's truck" if cart else "Throw it into %s's truck") % whose.call())
	u.second = func() -> void:
		if cart and not _looked.has(k):
			_looked[k] = true
			GameState.toast.emit("Tossed in: %s." % u.info.q[3] if u.info.q[3] != "" else "Nothing in there that doesn't belong.", "warn" if u.info.q[3] != "" else "good")
		else:
			ask("tag", k)
	u.second_hint = func() -> String: return "Look under the lid" if cart and not _looked.has(k) else "Tag it and leave it"
	return u
