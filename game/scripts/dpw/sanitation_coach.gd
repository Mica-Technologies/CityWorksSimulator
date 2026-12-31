class_name SanitationCoach
extends CrewCoach
## The walk-through for the sanitation crew: from the state of the truck and the round, the one next thing to do.

const LESSONS := {
	"sa_round": ["Your first route", "Carts, the tipper, the packer, and what can't go in.", "trash"],
	"sa_station": ["The transfer station", "Scale, tipping floor, tailgate and blade.", "haul"],
	"sa_arm": ["The side loader", "One person and a joystick, on a recycling route.", "recycling"],
	"sa_bulky": ["Sofas and fridges", "Stickers, dragging, and things that spring back.", "bulky"],
	"sa_front": ["The front loader", "Forks into the pockets, over the cab, and down again.", "dumpsters"],
	"sa_jam": ["A stuck packer", "Reverse, stop, and clear it by hand.", "jam"],
	"sa_latch": ["Under the tailgate", "The safety bar, and a hook that won't close.", "latch"],
	"sa_hose": ["A burst hose", "The valve, the oil and a new hose.", "hose"],
	"sa_fire": ["Fire in the hopper", "Smoke, an open place, and 911.", "hot"],
}
const TELLS := {
	"jam": "The needle was at the top and nothing moved. The pump was fine, so something was blocking it.",
	"latch": "The tailgate was all the way down but the hook was still open. Something white was hanging out of it.",
	"slow": "It moved, but at half speed, and the pressure topped out at 1700. The filter's needle was in the red.",
	"hose": "Oil on the ground, a tank half empty, and a hose in two pieces.",
	"stow": "ARM OUT on the dash with the arm folded in. The arm was fine, so it had to be the switch.",
	"air": "The needle fell with everything switched off. Soap bubbled at only one fitting.",
}


func _init() -> void:
	lessons = LESSONS
	tells = TELLS


func san() -> Sanitation:
	return crew as Sanitation


func _make() -> void:
	var c := san()
	if not c.suited():
		_add("truck", false, ["use"], "Take a truck that can do this job.", "The trucks are parked behind the shop. The Trucks page on the tablet says what each one is for.", "", c._rigs[_fitting()].global_position + Vector3(0, 1.6, 0) if c._rigs.has(_fitting()) else c.spot(_job).at)
		return
	match c.phase():
		"yard": _repair(c.trouble() if _job.kind != "haul" else "latch")
		"route": _route()
		"fire": _fire()
		"station": _station()
	if _plan.all(func(q: Dictionary) -> bool: return q.done):
		_closing()
		_report()


func _fitting() -> String:
	for k: String in Sanitation.YARD:
		if san().fits(_job.kind, k) and san().may(k):
			return k
	return ""


## How a lever or button is worked from where the player is.
func _key(what: String, way := 0) -> String:
	for k: Array in TrashTruck.KEYS + TrashTruck.KEYS_SIDE + TrashTruck.KEYS_FRONT:
		if k[1] == what and (way == 0 or k[2] == way):
			return Keys.title(k[0])
	return ""


func how() -> String:
	if not step.is_empty() and step.act[0] == "key":
		return "%s%s in the cab%s" % ["Hold " if step.act.size() > 2 and step.act[2] != 0 else "", _key(step.act[1], step.act[2] if step.act.size() > 2 else 0), ", or the button at the back" if step.act[1] in ["pto", "pack", "reverse", "stop"] and san().truck.p.type == "rear" else ""]
	return super()


func _at(v: Vector3) -> Vector3:
	return san().truck.to_global(v)


func _pump(on_: bool, why := "") -> void:
	var k := san().truck.packer
	if on_:
		_add("release", not k.stop, ["key", "stop"], "Pull the red button out.", "Nothing moves while it's in.")
	_add("pump_on" if on_ else "pump_off", k.pto == on_, ["key", "pto"], "Switch the pump %s." % ("on" if on_ else "off"), why)


## Nobody drives off with a cart up in the air. A tipper that was stopped halfway only comes down with the red button out
## and the pump on.
func _tipper_down() -> void:
	var k := san().truck.packer
	if k.type != "rear" or k.tip <= 0.05 or san().truck.driver != null:
		return
	_add("tip_stop", not k.stop, ["key", "stop"], "Pull the red button out.", "The tipper is still up, and nothing moves while the button is in.")
	_add("tip_pump", k.pto, ["key", "pto"], "Switch the pump on.", "The tipper needs it to come down.")
	_add("tip_down", false, ["wait", "It comes down by itself"], "Wait for the tipper to come down.", "", "", _at(san().truck.hopper_mid()))


# ---------------------------------------------------------------- the round

func _route() -> void:
	var c := san()
	var t := c.truck
	var r := c.route
	var k := t.packer
	var broke: String = _job.info.get("broke", "")
	if broke != "" and (k.faults.has(broke) or (broke == "hose" and k.oil < 0.8)):
		_repair(broke)
		return
	if k.faults.has("jam"):
		_repair("jam")
		return
	var h := TrashHands.of(game.player)
	if (k.hopper_full() > 0.55 or k.cycle == "pack") and h.item == null and h.cart == null and t.cart == null and t.p.type == "rear":
		_pump(true, "It pumps the oil that moves the plates.")
		_add("pack", k.cycle == "pack", ["key", "pack"], "Run the packer.", "The hopper is more than half full. Stand clear of the plates.", "", _at(t.hopper_mid()))
		_add("packing", false, ["wait", "Watch it work"], "Let the cycle finish.", "Bags burst and wood breaks. The needle shows how hard it's pushing.", "", _at(t.hopper_mid()))
		return
	var s := r.next()
	var far := Vector2(t.global_position.x - s.at.x, t.global_position.z - s.at.z).length()
	if t.driver == null and not h.busy() and far > 24.0:
		_tipper_down()
		_add("in", false, ["use"], "Get in and drive to %s." % s.address, "", "", _at(Vector3(float(TrashModels.places(t.p).side) * 1.4, 1.5, -float(t.p.l) + 1.2)))
		return
	if t.p.type != "rear" and t.driver != null and h.item == null and h.cart == null and _full(k):
		return
	match t.p.type:
		"rear": _by_hand(s, far, h)
		"side": _by_arm(s, h)
		"front": _by_forks(s)


## The other two are packed from the cab: before the next one is picked up, or with it hanging over a full hopper.
func _full(k: Packer) -> bool:
	var t := san().truck
	var box: Node3D = t.dumpster if t.dumpster else t.cart
	var hangs: bool = is_instance_valid(box) and not box.things.is_empty()
	# The side loader sweeps by itself, and its driver goes on meanwhile.
	if box and not hangs or not (k.cycle == "pack" and t.p.type == "front" or k.no_room(k.coming if hangs else 0.0)):
		return false
	_pump(true, "It pumps the oil that moves the plate.")
	if t.dumpster:
		_add("up", k.arms > 0.92, ["key", "arms", 1], "Arms up, all the way.", "Look up first. Wires are what these trucks snag.")
	_add("pack", k.cycle == "pack", ["key", "pack"], "Run the packer before you tip any more in.", "The hopper is full. Another load would come over the edge.")
	_add("packing", false, ["wait", "Watch it work"], "Let the cycle finish.", "The plate pushes it all into the body.")
	return true


func _by_hand(s: Dictionary, far: float, h: TrashHands) -> void:
	var c := san()
	var t := c.truck
	var k := t.packer
	if t.driver != null:
		_add("near", far < 16.0 and absf(t.speed) < 0.4 and t.to_local(s.at).z > 1.0, ["drive_on", "{drive} drive, {steer} steer, {jump} brakes"], "Drive to %s and stop just past what's at the curb." % s.address, "The hopper is at the back. The shorter the walk, the sooner you're home.", "", s.at + Vector3(0, 1.2, 0))
		_add("out", false, ["press", "{use}  get out"], "Get out.")
		return
	if h.cart:
		var e: Dictionary = h.cart.get_meta("elem", {})
		if e.get("want", "") != "take" or h.cart.empty:
			_add("back", false, ["press", "Walk it there, {use}  let go"], "Put the cart back by the curb.", "On its wheels, clear of the driveway and the road.", "", s.at + Vector3(0, 0.6, 0))
			return
		_pump(true, "The pump's oil drives the tipper.")
		_add("hook", false, ["use"], "Roll the cart to the back of the truck and hook it on.", "It goes up, empties and comes back down on its own.", "", _at(Vector3(0, 0.9, float(t.rig.q.sill.x) + 0.2)))
		return
	if h.item:
		_add("throw", false, ["use"], "Take it to the hopper and heave it in.", "Over 57 lb you drag it. It's easier on your back.", "", _at(t.hopper_mid()))
		return
	if t.cart:
		_add("tip", false, ["wait", "Stand clear"], "Wait for the cart.", "", "", _at(Vector3(0, 1.2, float(t.rig.q.sill.x) + 0.6)))
		return
	for i: TrashItem in c.route.litter(s.at, 14.0):
		if i.stop == s:
			_add("spill", false, ["use"], "Pick up what fell beside the truck.", "What you leave in the street is what people remember.", "", i)
			return
	for e: Dictionary in s.elems:
		if not is_instance_valid(e.node):
			continue
		var n: Node3D = e.node
		if e.want == "tag" and e.got == "":
			if e.what == "cart" and n.lid_at < 0.4:
				_add("lid", false, ["press", "Point at it, {mop}"], "Look under the lid.", "Once it's in the hopper, it's too late.", "", n)
			else:
				var why: String = "There's a trash bag in with the %s, and it spoils the load." % ("recycling" if n.stream == "recycling" else "yard waste") if e.what == "cart" and n.stream != "trash" and TrashItem.KINDS[n.wrong()].get("no", "") == "" else str(TrashItem.KINDS[n.wrong() if e.what == "cart" else e.what].get("no", "It has no sticker, and bulky items need one."))
				_add("tag", false, ["hold"], "Tie a tag on it and leave it.", why, "", n)
			return
		if e.want == "take" and e.got == "":
			if e.what == "cart":
				if n.lid_at < 0.4 and not _seen.has(n) and not n.overfull:
					_add("lid", false, ["press", "Point at it, {mop}"], "Look under the lid first.", "Tanks, batteries and paint can't go in the packer.", "", n)
					return
				_add("take", false, ["use"], "Take the cart by its handle.", "This one is clean.", "", n)
			else:
				_add("pick", false, ["use"], "Pick up the %s." % n.words().to_lower(), "", "", n)
			return
		if e.what == "cart" and e.got == "take" and not c.route.put_back(s, n):
			_add("return", false, ["use"], "Take the empty cart back to the curb.", "", "", n)
			return
	_add("judge", false, ["wait", ""], "That finishes this house.", "", "", s.at + Vector3(0, 1.0, 0))


func _watch() -> void:
	for n in get_tree().get_nodes_in_group("carts"):
		if n is TrashCart and n.lid_at > 0.6:
			_seen[n] = true


func _by_arm(s: Dictionary, h: TrashHands) -> void:
	var c := san()
	var t := c.truck
	var k := t.packer
	if t.cart:
		var e: Dictionary = t.cart.get_meta("elem", {})
		if e.get("got", "") == "":
			_add("in_bit", k.out < 0.12 or k.up > 0.05, ["key", "out", -1], "Bring the arm in.", "Up beside the body, not out over the curb.")
			_add("lift", false, ["key", "up", 1], "Lift until it empties.", "Watch the screen for anything that shouldn't be there.")
		else:
			_add("lower", k.up < 0.06, ["key", "up", -1], "Lower it.")
			_add("reach", k.out > maxf(0.18, t.reached_at - 0.04), ["key", "out", 1], "Reach out to where it was.")
			_add("let", false, ["key", "grip", -1], "Open the belts.", "It should stand by the curb, not in the road.")
		return
	if h.cart and (h.cart.empty or h.cart.get_meta("elem", {}).get("want", "") != "take"):
		_add("back", false, ["press", "Walk it there, {use}  let go"], "Put the cart back by the curb.", "On its wheels, clear of the driveway and the road.", "", s.at + s.t * float(s.get("slid", 0.0)) + Vector3(0, 0.6, 0))
		return
	if h.item:
		_add("throw", false, ["use"], "Throw it over the side into the hopper.", "", "", _at(Vector3(float(t.p.w) + 0.02, 1.9, k.ram_from() + 0.4)))
		return
	for i: TrashItem in c.route.litter(s.at + s.t * float(s.get("slid", 0.0)), 14.0):
		if i.stop == s and i.still > 0.3:
			_add("out", t.driver == null, ["press", "{use}  get out"], "Get out. Something fell beside the cart.")
			_add("spill", false, ["use"], "Pick up what fell in the street.", "An overfull cart always drops something. What you leave behind is what people remember.", "", i)
			return
	var next_ := {}
	for e: Dictionary in s.elems:
		if e.want == "take" and e.got == "" and is_instance_valid(e.node):
			next_ = e
		elif e.want == "tag" and e.got == "" and is_instance_valid(e.node):
			_add("tag", false, ["hold"], "This cart has something in it that doesn't belong. Get out and tag it.", str(TrashItem.KINDS[e.node.wrong()].get("no", "It spoils the load.")) if e.node.wrong() != "" else "", "", e.node)
			return
		elif e.what == "cart" and e.got == "take" and is_instance_valid(e.node) and not c.route.put_back(s, e.node):
			_add("out", t.driver == null, ["press", "{use}  get out"], "Get out.")
			_add("return", false, ["use"], "The cart is in the road or on its side. Get out and set it by the curb.", "", "", e.node)
			return
	if next_.is_empty() and not c.route.waiting(s).is_empty():
		_add("near", false, ["drive_on", "{drive} drive, {steer} steer, {jump} brakes"], "Drive to %s." % s.address, "", "", s.at)
		return
	var at: Vector3 = next_.node.global_position if not next_.is_empty() else s.at
	var q := t.to_local(at)
	if h.cart:
		_add("set", false, ["press", "{use}  let go"], "Stand it at the curb, clear of the car.", "Leave room for the truck to pull up behind the car.", "", c.route.clear_of_car(s, t) + Vector3(0, 0.6, 0) if s.has("car") else null)
		return
	if not next_.is_empty() and c.route.shut_in(s, next_.node):
		if t.driver != null:
			_add("near", Vector2(q.x, q.z).length() < 14.0 and absf(t.speed) < 0.2, ["drive_on", "{drive} drive, {steer} steer, {jump} brakes"], "Drive to %s." % s.address, "", "", at + Vector3(0, 1.0, 0))
			_add("out", false, ["press", "{use}  get out"], "Get out. A car is parked in front of the cart.")
			return
		if Vector2(q.x, q.z).length() < 24.0:
			_add("car", false, ["use"], "Roll the cart along the curb, clear of the parked car.", "The arm can't reach through a car.", "", next_.node)
			return
	if t.driver == null:
		_add("in", false, ["use"], "Get in.", "", "", _at(Vector3(1.4, 1.5, -float(t.p.l) + 1.2)))
		return
	if next_.is_empty():
		_add("arm_home", k.out < 0.06, ["key", "out", -1], "Bring the arm in.")
		_add("clean", false, ["wait", "Check the curb"], "Make sure nothing is left lying here.")
		return
	_pump(true, "The pump's oil drives the arm.")
	var level := absf(q.z + 1.65) < 0.45
	_add("arm_in", level or k.out < 0.06, ["key", "out", -1], "Bring the arm in before you move.", "The next cart is farther along.")
	_add("line", (level and q.x > 1.6 and q.x < 4.2 and absf(t.speed) < 0.2), ["drive_on", "Stop with the cart level with the arm, about three feet away"], "Pull up beside the cart at %s." % s.address, "", "", at + Vector3(0, 1.0, 0))
	_add("belts", k.grip < 0.3 or k.out > 0.05, ["key", "grip", -1], "Open the belts.")
	var need := clampf((q.x - 1.68) / 2.4, 0.13, 1.0)
	_add("arm_out", k.out > need - 0.06, ["key", "out", 1], "Reach out until the belts are around the cart.", "Go too far and you'll knock it over.")
	_add("grip", false, ["key", "grip", 1], "Close the belts.")


func _by_forks(s: Dictionary) -> void:
	var t := san().truck
	var k := t.packer
	var e: Dictionary = s.elems[0]
	if not is_instance_valid(e.node):
		_add("near", false, ["drive_on", ""], "Drive to %s." % s.address, "", "", s.at)
		return
	var d: TrashDumpster = e.node
	if t.driver == null:
		_add("in", false, ["use"], "Get in.", "", "", _at(Vector3(-1.4, 1.5, -float(t.p.l) + 1.2)))
		return
	_pump(true, "The pump's oil drives the arms.")
	if t.dumpster:
		if not d.things.is_empty():
			_add("up", k.arms > 0.92, ["key", "arms", 1], "Arms up, all the way.", "Look up first. Wires are what these trucks snag.")
			_add("tip_back", false, ["key", "forks", 1], "Tip the forks back over the hopper.")
		else:
			_add("level", absf(k.forks) < 0.06 or k.arms > 0.5, ["key", "forks", -1], "Bring the forks level.")
			_add("down", false, ["key", "arms", -1], "Set it down where you found it.")
		return
	if e.got == "take":
		_add("clear", false, ["press", "{back}  back away"], "Back away from it.")
		return
	_add("low", k.arms < 0.03, ["key", "arms", -1], "Arms down.")
	_add("flat", absf(k.forks) < 0.06, ["key", "forks", 1 if k.forks < 0.0 else -1], "Forks level.")
	_add("creep", d.fits(t.rig.forks.global_transform), ["drive_on", "Creep up to it dead straight, slower than a walk"], "Put the forks into the pockets at %s." % s.address, "", "", d.global_position + Vector3(0, 0.8, 0))
	_add("lift", false, ["key", "arms", 1], "Arms up.")


# ---------------------------------------------------------------- the station

func _station() -> void:
	var c := san()
	var t := c.truck
	var st := c.station
	var k := t.packer
	if st == null:
		return
	var in_ := t.driver != null
	# One that still hangs there goes back to the curb first.
	if is_instance_valid(t.dumpster):
		_add("level", absf(k.forks) < 0.06 or k.arms > 0.5, ["key", "forks", -1], "Bring the forks level.")
		_add("down", false, ["key", "arms", -1], "The body is full. Set the dumpster down where you found it.", "You can tip the rest when you come back.")
		return
	if is_instance_valid(t.cart) and t.p.type == "side":
		_add("lower", k.up < 0.06, ["key", "up", -1], "The body is full. Lower the cart.")
		_add("let", false, ["key", "grip", -1], "Open the belts.", "It should stand by the curb, not in the road.")
		return
	_add("arm_home", t.p.type != "side" or k.out < 0.06, ["key", "out", -1], "Bring the arm in.")
	var q := st.to_local(t.global_position)
	if st.gross == 0.0:
		_tipper_down()
		_add("in", in_, ["use"], "Get in. The load goes to the transfer station.", "The body is full. The other stops can wait until it's empty." if c.route and not c.route.finished() else "", "", _at(Vector3(float(TrashModels.places(t.p).side) * 1.4, 1.5, -float(t.p.l) + 1.2)))
		_add("scale", st.on_scale(), ["drive_on", "All wheels on the plate, then stop"], "Drive onto the scale.", "The city pays by the difference between full and empty. Drive in between the yellow rails.", "", st.place("scale").origin + Vector3(0, 0.5, 0))
		_add("weigh", false, ["wait", "{jump} holds the brake"], "Stand still until it beeps.")
		return
	if k.load_kg() > Sanitation.EMPTY:
		_add("bay", q.z < TransferStation.FRONT + 5.0 and (st.global_basis.inverse() * -t.global_basis.z).z > 0.9 and absf(t.speed) < 0.3 or k.gate > 0.1, ["drive_on", "Go past the door, then back in straight. {back} backs up"], "Back in at a door.", "The spotter waves you in. Stop with the tail inside.", "", st.to_global(Vector3(TransferStation.DOORS[1], 0.5, TransferStation.FRONT)))
		_pump(true, "The pump's oil drives the tailgate and the blade.")
		_add("key", k.key, ["key", "key"], "Turn the tailgate key.")
		_add("gate", k.gate > 0.9, ["key", "gate", 1], "Raise the tailgate.", "Nobody stands behind it from here on.")
		_add("eject", false, ["key", "eject", 1], "Push the load out.", "Pull forward a little when it stops falling.")
		return
	if k.faults.has("latch") and k.gate > 0.88:
		_repair("latch")
		return
	_closing()
	_add("leave", st.on_scale(), ["drive_on", "Over the plate, facing the street"], "Go back over the scale to weigh out.", "", "", st.place("scale").origin + Vector3(0, 0.5, 0))
	_add("weigh2", false, ["wait", "{jump} holds the brake"], "Stand still until it beeps.")


func _closing() -> void:
	var k := san().truck.packer
	if san().closed_up() and k.eject < 0.02:
		return
	_pump(true)
	_add("blade", k.eject < 0.02, ["key", "eject", -1], "Bring the blade back.", "Otherwise the packer has no room to push into.")
	_add("bar_off", not san().repair.bar, ["use"], "Fold the safety bar away.", "", "", san().repair.prop)
	_add("key2", k.key or k.locked, ["key", "key"], "Turn the tailgate key.")
	_add("gate_down", k.gate <= 0.0, ["key", "gate", -1], "Lower the tailgate.", "Listen for the hooks.")
	_add("lock", k.locked, ["wait", ""], "Wait for the lock.")


# ---------------------------------------------------------------- fire, and repairs

func _fire() -> void:
	var c := san()
	var t := c.truck
	var k := t.packer
	var i: Dictionary = _job.info
	if not i.has("dump"):
		_add("stop_pack", k.cycle == "", ["key", "stop"], "Stop the packer.", "Every stroke fans the fire.")
		_tipper_down()
		_add("in", t.driver != null, ["use"], "Get in.", "", "", _at(Vector3(float(TrashModels.places(t.p).side) * 1.4, 1.5, -float(t.p.l) + 1.2)))
		_add("open", c.clear_place(_at(Vector3(0, 0, float(t.p.l) + 1.5))) and absf(t.speed) < 0.3, ["drive_on", "No house, tree or wire within a few truck widths"], "Drive to an open place and stop.", "You're about to dump the fire on the ground.")
		_pump(true)
		_add("key", k.key, ["key", "key"], "Turn the tailgate key.")
		_add("gate", k.gate > 0.88, ["key", "gate", 1], "Raise the tailgate.")
		_add("eject", false, ["key", "eject", 1], "Push the load out.")
		return
	if k.kg >= Sanitation.EMPTY:
		_add("in", t.driver != null, ["use"], "Get in.", "", "", _at(Vector3(float(TrashModels.places(t.p).side) * 1.4, 1.5, -float(t.p.l) + 1.2)))
		_pump(true)
	_add("rest", k.kg < Sanitation.EMPTY, ["key", "eject", 1], "Push the rest out.", "Whatever stays in the body keeps burning in there.")
	_add("call", i.has("called"), ["report"], "Call 911 from the Jobs page.")
	_add("away", t.global_position.distance_to(i.dump) > 16.0, ["drive_on", "{forward}, and slowly: the tailgate is up"], "Pull the truck well away from the pile.")
	_add("engine", i.has("fire_out"), ["wait", ""], "Wait for %s to put it out." % Maps.yours("Engine"), "", "", i.dump)


func _repair(what: String) -> void:
	var c := san()
	var t := c.truck
	var k := t.packer
	var r := c.repair
	var hurt: bool = k.faults.has(what)
	_add("out", t.driver == null or not hurt or what in ["jam", "stop"], ["press", "{use}  get out"], "Get out and look at it.")
	match what:
		"jam":
			var free: bool = k.faults.get("jam", "") == "free"
			if hurt:
				if not free:
					_pump(true)
				_add("rev", free, ["key", "reverse"], "Reverse the packer.", "It has to let go of what it's jammed on.", "", _at(t.hopper_mid()))
				_add("stop", k.stop, ["key", "stop"], "Press STOP.", "Now nothing can move while your hands are in there.")
				_add("out2", t.driver == null, ["press", "{use}  get out"], "Get out.")
				_add("pull", false, ["use"], "Point at the hopper with empty hands and pull it straight.", "", "", t._hopper_u)
		"stop":
			_add("rel", not k.stop, ["key", "stop"], "Pull the red button out.", "The pump runs and nothing is stuck. Somebody pushed STOP and forgot about it.", "", _at(t.hopper_mid()))
		"low":
			if hurt:
				_add("look", _seen.has("tank") or _seen.has("look"), ["read"], "The oil tank is nearly empty.", "The hose is whole and the ground is dry, so it only needs topping up.", "", r.tank)
				_pump(false)
				_fetch("oil")
				_add("fill", false, ["use"], "Fill the tank.", "", "", r.tank)
		"slow":
			if hurt:
				_add("look", _seen.has("filter") or _seen.has("look"), ["read"], "The oil filter's needle is in the red.", "The oil can't get through. The pump has to fight it, and the packer only gets what's left.", "", r.filter)
				_pump(false)
				_fetch("oil_filter")
				_add("fit", false, ["use"], "Change the filter.", "", "", r.filter)
		"hose":
			_pump(k.pto and not hurt, "Oil at that pressure goes right through skin.")
			if hurt:
				_add("valve", r.shut, ["use"], "Shut the valve at the tank.", "Or the whole tank runs out on the ground.", "", r.valve)
			_fetch("absorbent", r.soaked)
			_add("soak", r.soaked, ["use"], "Spread the absorbent on the oil.", "Otherwise it runs into the next storm drain, and nothing cleans it after that.", "", r.pool)
			if hurt:
				_fetch("hose")
				_add("fit", false, ["use"], "Put on the new hose.", "", "", r.hose)
			_add("valve2", not r.shut, ["use"], "Reopen the valve.", "Run a pump dry and you'll be buying a new one.", "", r.valve)
			_fetch("oil", k.oil > 0.8)
			_add("fill", k.oil > 0.8, ["use"], "Fill the tank.", "", "", r.tank)
		"latch":
			if hurt:
				_pump(true)
				_add("key", k.key, ["key", "key"], "Turn the tailgate key.")
				_add("gate", k.gate > 0.88, ["key", "gate", 1], "Raise the tailgate.")
				_add("out2", t.driver == null, ["press", "{use}  get out"], "Get out.")
				_add("bar", r.bar, ["use"], "Swing the safety bar under it.", "People have died under tailgates held up only by oil pressure.", "", r.prop)
				_add("clear", false, ["use"], "Pull the bag out of the hook.", "", "", r.hook)
		"stow":
			if hurt:
				_pump(false, "The arm can move while it's running.")
				_add("wipe", false, ["use"], "Wipe the arm's switch clean.", "The truck won't drive while it thinks the arm is out.", "", r.switch)
		"air":
			if hurt:
				_add("soap", r.soaped.has(r.bad), ["second"], "Spray each air fitting with soap.", "Leaking air makes bubbles. You'd never see or hear a small leak.", "", _dry(r))
				_fetch("air_fitting")
				_add("fit", false, ["use"], "Change the fitting that bubbles.", "Use your hands: {hands}.", "", r.fittings[r.bad])
			_add("wait", k.air > 100.0, ["wait", ""], "Watch the needle climb past 100.")
	if _plan.any(func(q: Dictionary) -> bool: return not q.done):
		return
	_closing()
	if what in ["jam", "slow", "hose", "stop", "low"] and _job.kind in Sanitation.REPAIRS:
		_pump(k.cycles <= int(_job.info.cycles))
		if k.cycles <= int(_job.info.cycles):
			_add("run", k.cycle == "pack", ["key", "pack"], "Run one whole cycle.", "If you haven't tried it, it isn't fixed.", "", _at(t.hopper_mid()))
			_add("running", false, ["wait", ""], "Watch it go around.")
	if _job.kind in Sanitation.REPAIRS:
		_add("pump_off2", not k.pto, ["key", "pto"], "Switch the pump off.")


func _dry(r: TruckRepair) -> Node3D:
	for i in r.fittings.size():
		if not r.soaped.has(i):
			return r.fittings[i]
	return r.fittings[r.bad]
