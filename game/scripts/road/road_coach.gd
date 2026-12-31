class_name RoadCoach
extends CrewCoach
## The walk-through for the road crew: from what stands in the street and how far the work is, the one next thing to do.

const LESSONS := {
	"ro_hole": ["Your first pothole", "Close the lane, blow, tack, fill, press, and open it back up.", "pothole"],
	"ro_junk": ["Something in the road", "The truck behind you, the board on, and clear the lane.", "debris"],
	"ro_sign": ["A stop sign down", "Pull the stub, drive a post, hang the sign.", "signdown"],
	"ro_cracks": ["Cracks", "Blow them out and close them before winter.", "cracks"],
	"ro_walk": ["A crosswalk", "The template, the gun, and wet paint.", "crosswalk"],
	"ro_word": ["A word on the road", "Four letters, eight feet tall.", "stencil"],
	"ro_line": ["The center line", "The striper, and how to walk behind it.", "centre"],
	"ro_lanes": ["Lane lines", "A lane closed on a wide road, and dashes on dashes.", "lanes"],
	"ro_loop": ["A loop", "Saw, blow, wire, seal.", "loopcut"],
}


func _init() -> void:
	lessons = LESSONS


func road() -> RoadCrew:
	return crew as RoadCrew


func how() -> String:
	if not step.is_empty():
		match step.act[0]:
			"put": return "Look at the outline, {use} when it turns green" if step.id.begins_with("set") else "Look at the ring, {use}"
			"work": return "Hold {work}"
			"push": return "Push it along, hold {work}"
			"hang": return "Look at it, {use}"
	return super()


func _place(k: String) -> Vector3:
	if RoadHands.SCRAP.has(k):
		return road().truck.to_global(Vector3(-1.10, 1.62, -0.99))
	return road().truck.to_global(RoadTruck.grip(k).get_center())


static func a(k: String) -> String:
	return {"striper": "the line striper", "saw": "the saw", "plate": "the plate compactor", "shovel": "the shovel", "blower": "the blower", "tack": "the tack sprayer", "sealer": "the sealant wand", "gun": "the paint gun", "wire": "the loop wire", "face": "a new sign face", "driver": "the post driver", "template": "the template", "post": "a new post", "cone": "the cones", "onelane": "the ONE LANE ROAD signs", "flagger": "the flagger signs", "merge": "the lane ends sign", "ahead": "the ROAD WORK AHEAD signs", "right": "the RIGHT LANE CLOSED sign", "scrap": "the broken sign", "scrap_face": "the old sign", "scrap_tire": "the piece of tire", "scrap_ladder": "the ladder", "scrap_board": "the boards"}.get(k, k)


## Gets a tool into the hands, by way of the truck. True when it is there.
func _hold(k: String, why := "") -> bool:
	var h := road().hands
	if h.held == k:
		return true
	if h.held != "":
		_back()
		return false
	for n in h.lying:
		if is_instance_valid(n) and n.get_meta("what") == k:
			_add("up_" + k, false, ["use"], "Pick up %s." % a(k), "", "", n.global_position + Vector3(0, 0.2, 0))
			return false
	_add("get_" + k, false, ["use"], "Take %s from the truck." % a(k), why, "", _place(k))
	return false


func _back() -> void:
	var k := road().hands.held
	_add("put_" + k, false, ["use"], "Put %s back on the truck." % a(k) if not RoadHands.SCRAP.has(k) else "Put %s on the scrap rack." % a(k), "", "", _place(k))


func _make() -> void:
	var c := road()
	var h := c.hands
	var t := c.truck
	var off := away(16.0, "wheel") if t.driver != null else away(45.0)
	var by := off and by_zone(c.zone)
	if t.driver != null and by:
		_add("out", false, ["press", "{use}  get out"], "Stop by the next mark, off to the side, and get out.")
		return
	if off and not by or not is_instance_valid(c._scene):
		_add("drive", false, ["drive"], "Drive to %s." % crew.spot(_job).name, "{map} shows the way. \"Skip the drive\" on the Jobs page takes you there and parks you in a good spot.", "", crew.spot(_job).at)
		return
	if c.active.kind == "debris" and not c.work_done() and not c.covers():
		_add("drive", false, ["drive"], "Stop in the lane, short of what's lying there.", "The truck belongs between you and the traffic.", "", c.parking()[0])
		return
	if t.driver != null:
		_add("out", false, ["press", "{use}  get out"], "Stop just past the work and get out." if c.active.kind != "debris" else "Get out.")
		return
	if c.work_done():
		_tidy()
		return
	var need := c.board()
	_add("board", t.mode == need, ["use"], "Turn the arrow board to %s." % ("caution" if need == "caution" else "a left arrow"), "One lane each way: an arrow would send people into oncoming traffic. Caution is four corners." if need == "caution" else "It tells them which way to go around you.", "", t.to_global(Vector3(-1.16, 1.32, 2.40)))
	if c.zone and not c.active.info.has("out"):
		_set_out()
		return
	match c.active.kind:
		"pothole", "potholes": _holes()
		"cracks", "loopcut": _slots()
		"crosswalk", "stencil": _panels()
		"centre", "lanes": _strips()
		"signdown": _sign(h)
		"debris": _debris()


# ---------------------------------------------------------------- the work zone

func _set_out() -> void:
	var z := road().zone
	# What stands where it should not comes first: it is what the truck's rack is short of.
	if not z.loose.is_empty() and road().hands.held == "":
		_add("loose", false, ["use"], "Pick this one up. It isn't where it belongs.", z.advice(z.loose[0]) + ".", "", z.loose[0].global_position + Vector3(0, 0.4, 0))
		return
	var signs := z.missing("sign")
	var left := signs if not signs.is_empty() else z.missing()
	if not left.is_empty():
		var m: Dictionary = left[0]
		for q: Dictionary in left:
			if q.kind == road().hands.held:
				m = q
				break
		var k: String = m.kind
		if not _hold(k, "Signs go out first: drivers need to know before they get there." if k != "cone" else "Six at a time."):
			return
		var why := "The slanted row closes the lane little by little." if k == "cone" else ("%s apart on this street, and facing the cars." % ZonePlan.feet(ZonePlan.apart(z.g.mph, z.g.rural)) + far_off(m.at))
		_add("set_" + k, false, ["put"], "Set a cone on its mark. %d to go." % left.size() if k == "cone" else "Stand the %s sign on its mark." % ZoneModels.short(k), why, "", m.at + Vector3(0, 0.3, 0))
		return
	if road().hands.held != "":
		_back()


func _tidy() -> void:
	var c := road()
	var h := c.hands
	if h.held != "" and not (RoadTruck.HOLDS.has(h.held) and h.count < h.most(h.held) and c.zone and c.zone._all().any(func(n: Node3D) -> bool: return n.get_meta("kind") == h.held)):
		_back()
		return
	for n in h.lying:
		_add("up_" + str(n.get_meta("what")), false, ["use"], "Pick up %s." % a(n.get_meta("what")), "Don't leave anything on the road.", "", n.global_position + Vector3(0, 0.2, 0))
		return
	if c.zone:
		if c.wet() > 0.0:
			_add("dry", false, ["wait", "Wait"], "Wait until the paint is dry.", "Fast-drying paint takes about a minute. Before that, the first tire would track it down the street.")
			return
		for k: String in ["cone", "ahead", "right", "onelane", "flagger", "merge"]:
			var best := nearest(k, c.zone._all().filter(func(n: Node3D) -> bool: return n.get_meta("kind") == k))
			if best:
				_add("in_" + k, false, ["use"], "Pick up the cones." if k == "cone" else "Pick up the signs.", "Cones first, signs last. That way drivers are warned until you're gone." if k == "cone" else "", "", best.global_position + Vector3(0, 0.45 if k == "cone" else 1.2, 0))
				return
	_report("The road is open and everything is on the truck.")


# ---------------------------------------------------------------- the work

func _holes() -> void:
	var c := road()
	for p in c.patches:
		if p.done():
			continue
		if p.total() <= 0.0:
			if p.clumps():
				if _hold("shovel"):
					_add("dig", false, ["work"], "Dig out what's left of the old patch.", "It never stuck, and nothing will stick to it.", "", p.worst(p.dirt, true))
				return
			if p.clean() < 0.95:
				if _hold("blower"):
					_add("blow", false, ["work"], "Blow the stones and the water out of the hole.", "Asphalt doesn't stick to dirt.", "", p.worst(p.dirt, true))
				return
			if p.tacked() < 0.80:
				if _hold("tack"):
					_add("tack", false, ["work"], "Spray tack on the bottom and the sides.", "It's the glue between old and new.", "", p.worst(p.tack, false))
				return
		var most := p.layer() > 0.042
		if p.full() < 1.03 and not most:
			if not _hold("shovel"):
				return
			if c.hands.load_ <= 0.0:
				_add("scoop", false, ["use"], "Fill the shovel at the chute.", "", "", c.truck.to_global(Vector3(0, 1.22, 3.30)))
			else:
				_add("drop", false, ["work"], "Throw it where the hole is deepest.", "Fill in layers. This one can be two inches thick.", "", p.lowest())
			return
		if p.pressed() < 0.94 or p.layer() > 0.012:
			if _hold("plate", "This layer is thick enough. Press it before the next."):
				_add("press", false, ["push"], "Run the plate over it until it's smooth and dark.", "It's %d F. Below 185 it won't press tight." % int(p.heat * 1.8 + 32.0), "", p.unpressed())
			return
		if _hold("shovel"):
			_add("scoop" if c.hands.load_ <= 0.0 else "drop", false, ["use"] if c.hands.load_ <= 0.0 else ["work"], "It's still low. Add a little more.", "", "", c.truck.to_global(Vector3(0, 1.22, 3.30)) if c.hands.load_ <= 0.0 else p.lowest())
		return


func _debris() -> void:
	var c := road()
	var n := c.next_piece()
	var k: String = RoadCrew.LITTER[c.form()][0]
	if k == "gravel":
		if _hold("blower") and n:
			_add("blow", false, ["work"], "Blow the gravel off to the side.", "Loose stone under a tire is like ice.", "", n.global_position)
		return
	var h := c.hands
	if h.held != "" and (h.held != k or n == null or k != "scrap_board"):
		_back()
		return
	for q in h.lying:
		_add("up_" + str(q.get_meta("what")), false, ["use"], "Pick up %s." % a(q.get_meta("what")), "", "", q.global_position + Vector3(0, 0.2, 0))
		return
	if n:
		_add("up_litter", false, ["use"], "Pick up %s." % {"scrap_board": "the boards", "scrap_ladder": "the ladder"}.get(k, "the pieces of tire"), "Mind the nails." if k == "scrap_board" else "Look for cars before you step out, even with the truck there.", "", n.global_position + Vector3(0, 0.1, 0))


func _slots() -> void:
	for s in road().slots:
		var n := s.next(road().hands.head if road().hands.head != Vector3.INF else game.player.global_position)
		if n.is_empty():
			continue
		if _hold(n[0]):
			var loop: bool = s.stages == RoadSlot.LOOP
			_add("slot_" + str(n[0]), false, ["push"] if n[0] == "saw" else ["work"], {"saw": "Saw along the chalk line.", "blower": "Blow the slurry out of the slot." if loop else "Blow the cracks out.", "wire": "Lay the wire in the slot.", "sealer": "Fill the slot." if loop else "Run the wand along the crack."}[n[0]],
				{"saw": "Go slowly. Let the blade do the work.", "blower": "Sealant sticks to clean, dry asphalt.", "wire": "Three turns around the square, then out to the curb.", "sealer": "Keep it level with the road. Any extra makes a bump."}[n[0]], "", n[1])
		return


func _panels() -> void:
	var c := road()
	var laid: RoadPanel = null
	var next_: RoadPanel = null
	for p in c.panels:
		if p.laid:
			laid = p
		if next_ == null and p.covered() <= 0.965:
			next_ = p
	if next_ == null:
		if laid:
			if c.hands.held != "":
				_back()
				return
			_add("lift", false, ["put"], "Lift the template off.", "Straight up, or it smears.", "", laid.global_position)
		return
	if laid == null:
		if _hold("template"):
			_add("lay", false, ["put"], "Lay it on the chalk marks.", "", "", next_.global_position)
		return
	if not _hold("gun"):
		return
	if laid != next_:
		_add("shift", false, ["put"], "Move the template to the next one.", "You drag it over with your foot.", "", next_.global_position)
		return
	_add("spray", false, ["work"], "Sweep the gun over the opening until it's white.", "Use even strokes. Stop when the road doesn't show through.", "", next_.bare())


func _strips() -> void:
	var c := road()
	for s in c.strips:
		var at := s.next_bare() if RoadCrew.right_paint(s) else 0.0
		if at < 0.0:
			continue
		if c.hands.paint != s.wants:
			if c.hands.held != "":
				_back()
				return
			_add("fill", false, ["press", "Point at the striper, hold {work}"], "Fill the striper with %s." % s.wants, "Yellow separates the two directions. White separates lanes going the same way.", "", _place("striper"))
			return
		if _hold("striper"):
			_add("stripe", false, ["push"], "Paint along the old line at an even walk." if s.dash <= 0.0 else "Paint this dash, and let go at the end.", "About as fast as you'd walk a dog. The pointer shows where the paint goes.", "", s.at(at)[0] + Vector3(0, 0.03, 0))
		return


func _sign(h: RoadHands) -> void:
	var c := road()
	var g := c.sign_
	if g.stub == null and g.can_stand() and h.held == "post":
		pass
	elif not g.gone:
		if h.held != "":
			_back()
			return
		for n in h.lying:
			if RoadHands.SCRAP.has(n.get_meta("what")):
				_add("up_scrap", false, ["use"], "Pick up the broken sign.", "", "", n.global_position + Vector3(0, 0.2, 0))
				return
		if g.form == "tagged":
			_add("wreck", false, ["use"], "Unbolt the old sign and take it down.", "The paint has ruined it: it won't shine back at night anymore.", "", g.fallen.global_position if g.fallen else g.global_position)
			return
		_add("wreck", false, ["use"], "Pick up the broken sign.", "It's worth something as scrap, and somebody will take it home if you leave it.", "", g.fallen.global_position if g.fallen else g.global_position)
		return
	if g.stub:
		if h.held != "":
			_back()
			return
		_add("stub", false, ["hold"], "Pull the stub out of the ground.", "", "", g.stub)
		return
	if g.post == null:
		if _hold("post"):
			_add("stand", false, ["put"], "Stand the new post in the hole.", "", "", g.global_position)
		return
	if not g.driven():
		if _hold("driver"):
			_add("strike", false, ["work"], "Drive the post down to its mark.", "Thirty inches into the ground, or the wind will take it.", "", g.global_position + Vector3(0, 0.3, 0))
		return
	if g.loose:
		if h.held != "":
			_back()
			return
		_add("turn", false, ["hold"], "Turn the sign back to face the drivers.", "One bolt is gone and the other is loose.", "", g.loose)
		return
	if g.plate == null:
		if _hold("face"):
			_add("hang", false, ["hang"], "Stand where the drivers come from and hang the sign.", "It should face you when you hang it.", "", g.global_position + Vector3(0, 0.1, 0))
		return
	if h.held != "":
		_back()
		return
	_add("bolt", false, ["hold"], "Put a bolt in and tighten it.", "Use two of them, or it turns in the wind.", "", g.bolt())
