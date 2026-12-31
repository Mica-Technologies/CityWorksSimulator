class_name PavingCoach
extends CrewCoach
## The walk-through of the paving company's work.

var t: PavingTrade:
	get: return crew as PavingTrade


func _init() -> void:
	lessons = {
		"paving_hole": ["A pothole, done right", "Square edges, tack, hot mix, and the plate.", "pothole"],
		"paving_lane": ["Pave a lane", "Sweeper, tack truck, paver, roller: one after the other.", "overlay"],
		"paving_mill": ["Mill and fill", "The same, after the old surface comes off.", "mill_fill"],
		"paving_screed": ["A burner with no flame", "Follow the 12 volts.", "screed_fuse"],
	}
	tells = {
		"screed_fuse": "12 volts before the fuse but none after it.",
		"screed_igniter": "12 volts at the igniter, but no spark.",
	}


func how() -> String:
	if not step.is_empty():
		match step.act[0]:
			"gauge": return "{meter} for the thermometer, point at it, {use}"
			"look": return "{meter} for the thermometer, point at it"
			"test": return "{meter} for the gauge, point at the mat, {work}"
			"hands": return "{hands} for your hands, point at it, {use}"
			"hold": return "{hands} for your hands, point at it, hold {work}"
			"second": return "Point at it, {work}"
			"switch": return "{work}"
			"off": return "{down}"
			"jobs": return "{tablet}, Jobs"
			"go", "roll": return "Hold {forward}" if step.act[0] == "go" else "{drive} to drive, {steer} to change sides"
	return super()


func _cones() -> void:
	_add("cones", game.truck.cones, ["use"], "Put the signs and cones out.", "Flaggers come along and let cars by one way at a time." if t.big() else "Signs for both directions, then the taper. Drivers go around you for as long as they're up.", "", game.truck._rear)


func _on(k: String, over: bool) -> void:
	var r: Rig = t.rigs.get(k)
	_add("on_" + k, over or t.riding != null and t.riding == r, ["hands"], "Climb on the %s." % (Rig.SPEC[k][0] as String).to_lower(), "", "", r.global_position + Vector3(0, 1.2, 0) if r else null)


func _make() -> void:
	var i: Dictionary = crew.active.info
	if not t.at_job:
		_drive()
		_add("near", false, ["wait", ""], "Go to where the work is.", "", "", crew.active.at)
		return
	match crew.active.kind:
		"overlay", "mill_fill": _lane(i)
		"pothole", "trench": _hole(i)
		"crack":
			_cones()
			var kettle: Vector3 = (t.things.kettle_use as Node3D).global_position
			var n: int = i.cracks.filter(func(c: Dictionary) -> bool: return c.sealed).size()
			_fetch("crack_seal", i.get("melted", false) or n == 5, "One block does all five cracks.")
			_add("melt", i.get("melted", false) or n == 5, ["second"], "Put the block in the kettle.", "It has to melt before it can go in a crack.", "", kettle)
			_add("light", i.lit or n == 5, ["hands"], "Light the burner of the sealer kettle.", "It takes a while to heat. Blow the cracks out while you wait.", "", kettle)
			for k in 5:
				_add("blow%d" % k, i.cracks[k].blown, ["hold"], "Blow the crack out.", "Sealer only sticks to clean, dry stone.", "", i.cracks[k].at + Vector3(0, 0.1, 0))
			_add("hot", n == 5 or float(i.kettle) >= 370.0, ["wait", "Watch the kettle"], "Wait until it's at 380°F.", "", "", kettle)
			for k in 5:
				if i.cracks[k].get("wide", false):
					_fetch("hot_mix", i.cracks[k].sealed, "This one is over an inch wide. Sealer would just run down into it.")
					_add("mix%d" % k, i.cracks[k].sealed, ["hold"], "Fill the wide one with hot mix.", "", "", i.cracks[k].at + Vector3(0, 0.1, 0))
			for k in 5:
				_add("fill%d" % k, i.cracks[k].sealed, ["hold"], "Fill the crack.", "The wand feeds the hot sealer from the kettle." if k == 0 else "", "", i.cracks[k].at + Vector3(0, 0.1, 0))
			_add("off", not i.lit, ["hands"], "Shut the burner off.", "", "", kettle)
		"manhole":
			var s: Dictionary = i.step
			var at: Vector3 = i.at + Vector3(0, 0.1, 0)
			var right: String = ["riser_10", "riser_15", "riser_20"][int(float(i.low) * 2.0) - 2]
			_cones()
			_add("measure", s.has("measured") or s.has("raised"), ["gauge"], "Lay the straightedge across and measure.", "The riser has to match to within a quarter inch.", "", at)
			_add("free", s.has("free"), ["hold"], "Saw around the frame and dig it free.", "", "", at)
			_fetch(right, s.has("raised"), "It sits %s low." % t._inches(i.low))
			_add("raise", s.has("raised"), ["hold"], "Set the riser.", "", "", at)
			_fetch("hot_mix", s.has("packed"))
			_add("pack", s.has("packed"), ["hold"], "Pack hot mix around the frame.", "", "", at)
			_add("check", s.has("checked"), ["gauge"], "Lay the straightedge across again.", "", "", at)
		"screed_fuse", "screed_igniter":
			var s: Dictionary = i.step
			var fuse: bool = crew.active.kind == "screed_fuse"
			var got := s.has("new_fuse") or s.has("new_igniter")
			var sw: Vector3 = (t.things.burner as Node3D).global_position
			_add("read_fuse", s.has("read_fuse"), ["gauge"], "Check the voltage on both sides of the burner's fuse.", tells.screed_fuse if fuse else "It passes: the fuse is good.", "", (t.things.fuse as Node3D).global_position)
			if not fuse:
				_add("on", i.lit or got or s.get("read_igniter", false), ["hands"], "Turn the burner on.", "The igniter only gets its 12 volts while the burner is on.", "", sw)
				_add("read_ign", s.get("read_igniter", false) or got, ["gauge"], "Check the voltage at the igniter.", tells.screed_igniter, "", (t.things.igniter as Node3D).global_position)
				_add("safe", not i.lit or got, ["hands"], "Turn it off before you touch it.", "", "", sw)
			_fetch("screed_fuse" if fuse else "igniter", got)
			_add("change", got, ["hold"], "Change the %s." % ("fuse" if fuse else "igniter"), "", "", (t.things.fuse if fuse else t.things.igniter).global_position)
			_add("try", i.lit or float(i.heat) > 150.0, ["hands"], "Turn the burner on.", "", "", sw)
			_add("warm", float(i.heat) > 150.0, ["wait", "Watch the heat"], "Make sure the screed gets hot.", "", "", sw)
			_add("off", not i.lit, ["hands"], "Turn it back off.", "", "", sw)
	_report()


func _hole(i: Dictionary) -> void:
	var s: Dictionary = i.step
	var at: Vector3 = i.at + Vector3(0, 0.12, 0)
	var next := t._hole_next()
	_cones()
	var h := t.hole()
	_add("cut", s.has("cut"), ["hold"], h.cut + ".", "A patch with thin, ragged edges breaks up from the edges in.", "", at)
	if h.has("base"):
		_add("dig", s.has("dig"), ["hold"], "Dig out the mud.", "That's why it keeps coming back. A patch on mud goes down with it.", "", at)
		_add("stone", s.has("stone"), ["hold"], "Tamp in crushed stone.", "It drains, and it carries the patch.", "", at)
	_add("clean", s.has("clean"), ["hold"], h.clean + ".", "", "", at)
	if h.has("leak"):
		_add("call", s.has("call"), ["jobs"], "Call the water department.", "It's filling up again from below, so a pipe is leaking. Nothing you put in there would hold.")
		_add("steel", s.has("steel"), ["hold"], "Lay the steel plate over it.", "It keeps wheels out of the hole until the pipe is fixed.", "", at)
		return
	_fetch("tack_can", s.has("tack"))
	_add("tack", s.has("tack"), ["hold"], "Brush tack on the bottom and the sides.", "", "", at)
	for k in int(h.lifts):
		var past: bool = int(i.lift) > k + 1 or s.has("tight") or int(i.lift) == k + 1 and not s.has("filled")
		_fetch("hot_mix", past or int(i.lift) > k)
		_add("fill%d" % k, past or int(i.lift) > k, ["hold"], "Shovel in the hot mix.", "You can't get more than three inches tight at once." if k == 0 else "", "", at)
		_add("tamp%d" % k, past, ["hold"], "Go over it with the plate until it's tight.", "Do it while it's over 175°F.", "", at)
	_fetch("joint_seal", s.has("seal"))
	_add("seal", s.has("seal") or next == "", ["hold"], "Seal the joint all around.", "That's where water would get in.", "", at)


func _lane(i: Dictionary) -> void:
	_cones()
	var over := {}
	for k: String in t.phases():
		over[k] = t.done(k)
	for k: String in t.phases():
		var r: Rig = t.rigs.get(k)
		if k == "paver":
			_paver(i, r, over[k])
			continue
		_on(k, over[k])
		if k == "roller":
			_add("wet", over[k] or r != null and r.on, ["switch"], "Turn the drum water on.", "A dry drum picks up the mat.")
			var sides := _sides()
			_add("roll", over[k] and sides.x >= 3.0 and sides.y >= 3.0 or i.tests.size() > 0, ["roll"], "Roll the %s side: 3 passes, now %.0f. Then the other." % ["left" if sides.x < 3.0 else "right", floorf(sides.x if sides.x < 3.0 else sides.y)], "While it's over 220°F every pass counts double. Under 175 it's too late.")
		else:
			var word := {"mill": ["Lower the drum.", "Two inches come off."], "broom": ["Start the broom.", "Tack on dust sticks to the dust."], "tack": ["Open the spray bar.", "It's the glue."]}
			_add("work_" + k, over[k] or r != null and r.on, ["switch"], word[k][0], word[k][1])
			_add("go_" + k, over[k], ["go"], "Drive to the end of the strip.", "")
		_add("off_" + k, t.riding == null or t.riding != r, ["off"], "Climb down.", "")
	_add("tests", i.tests.size() >= 3, ["test"], "Test the mat in three places, well apart. %d done." % i.tests.size(), "Between 92 and 97 percent.", "", t.lay.spot([5.0, 17.0, 29.0][mini(i.tests.size(), 2)], 0.3) + Vector3(0, 0.05, 0))


func _paver(i: Dictionary, r: Rig, over: bool) -> void:
	var at: Variant = r.global_position if r else null
	var fed: bool = over or r != null and r.mix > 0.0
	_add("burn", over or r != null and r.burner, ["hands"], "Light the screed's burners.", "A cold screed drags and tears the mat.", "", r.get_meta("screed") if r else null)
	_add("call", fed or t._dump != null, ["second"], "Radio the plant for a load.", "It only holds its heat for an hour.", "", at + Vector3(0, 1.2, 0) if at != null else null)
	var u: Variant = t._dump.get_meta("usable") if t._dump else null
	if t._dump != null and not fed and not i.has("load_heat"):
		_add("gone", false, ["wait", ""], "Let the truck pull away.", "Then radio the plant for another load.", "", u)
	_add("come", fed or t._dump != null and absf(t._dump_s - t._dump_to) < 0.1, ["wait", ""], "Wait for the truck.", "", "", u)
	_add("feel", fed or i.has("read_load"), ["look"], "Put the thermometer into the load.", "It should be 285 to 325°F.", "", u)
	var cold: bool = float(i.get("load_heat", 300.0)) < 250.0
	_add("back", fed or not cold, ["second"], "It's too cold. Send it back.", "It would never get tight.", "", u)
	_add("wave", fed, ["hands"], "Wave it back to the paver.", "", "", u)
	_add("break", over or t.lay.cured >= 0.95 or t.did("began") > 0, ["wait", ""], "Wait until the tack turns black.", "Brown means it's still wet, and the mat would slide on it.")
	_add("heat", over or r != null and r.screed >= 260.0, ["wait", ""], "Wait until the screed is hot.", "")
	_on("paver", over)
	_add("work_paver", over or r != null and r.on, ["switch"], "Set the screed down and start the augers.", "")
	_add("go_paver", over, ["go"], "Pave to the end, slowly and without stopping.", "Speed tears the mat. A stop leaves a bump.")
	_add("off_paver", t.riding == null or t.riding != r, ["off"], "Climb down.", "")


## How many passes each side of the mat has had, on average: left, right.
func _sides() -> Vector2:
	var l := t.lay
	var out := Vector2.ZERO
	for c in l.passes.size():
		if c % Lay.M < Lay.M / 2:
			out.x += l.passes[c]
		else:
			out.y += l.passes[c]
	return out / (l.passes.size() / 2.0) + Vector2(0.03, 0.03)
