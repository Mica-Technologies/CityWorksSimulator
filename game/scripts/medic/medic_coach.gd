class_name MedicCoach
extends CrewCoach
## The walk-through of the ambulance crew's work. The same steps for every call, in the order the standing orders
## give them; what each patient needs comes from MedicKit.

var t: MedicTrade:
	get: return crew as MedicTrade


func _init() -> void:
	lessons = MedicKit.LESSONS
	tells = MedicKit.TELLS


func how() -> String:
	if not step.is_empty():
		match step.act[0]:
			"hands": return "{hands} for your hands, point at it, {use}"
			"hold": return "{hands} for your hands, point at it, hold {work}"
			"care": return "{keys} for the bag, point at the patient, {use}, then \"%s\"" % step.act[1]
			"screen": return "{meter} for the monitor, point at the patient, {use}, then \"%s\"" % step.act[1]
	return super()


func _near(names: Array) -> Node3D:
	var best: Node3D = null
	var at := game.player.global_position
	for n: String in names:
		var u: Node3D = t._lockers.get(n)
		if u and (best == null or u.global_position.distance_to(at) < best.global_position.distance_to(at)):
			best = u
	return best


func _zone(z: String) -> Variant:
	return t.body.zones[z] if t.body else null


func _treat(k: String, why := "") -> void:
	var q: Array = MedicKit.TREAT[k]
	_add("give_" + k, t.patient.has(k), ["care", q[0]], "%s." % q[0], why if why != "" else "Standing orders: %s." % str(q[5]).left(1).to_lower() + str(q[5]).substr(1), "", _zone("chest"))


func _measure(k: String, done: bool, id := "") -> void:
	_add("measure_" + k + id, done, ["screen", MedicKit.MEASURE[k][0]], "%s." % MedicKit.MEASURE[k][0], "", "", _zone("chest"))


func _make() -> void:
	if crew.active.kind == "rig":
		_rig()
		return
	var i: Dictionary = crew.active.info
	var p := t.patient
	if p == null:
		return
	if i.stage == "scene" and not i.on:
		_reach(i)
		if t.body == null:
			_add("near", false, ["wait", ""], "Go to where the call is.", "", "", crew.active.at)
			return
		if p.kind == "arrest":
			_heart(i, p)
		_find_out(i, p)
	_away(i, p)
	_report("The care report is part of the job: the hospital reads it too.")


func _rig() -> void:
	var i: Dictionary = crew.active.info
	if crew.far(_job) > 45.0:
		_drive()
	for c: String in MedicKit.CUPBOARDS:
		_add("look_" + c, i.seen.has(c), ["use"], "Look through the cupboard: %s." % str(MedicKit.CUPBOARDS[c][0]).to_lower(), "Climb in by the side door first. Something always goes missing overnight.", "", t._cupboards[c] if not game.player.perch.is_empty() else _near(["door", "door_l"]))
	_add("self_test", i.get("tested", false), ["hold"], "Run the monitor's self-test.", "A flat battery is found now, or at the worst possible moment.", "", t._cupboards.monitor)
	_add("restock", t.full(), ["use"], "Restock from the supply cart.", "{down} climbs out of the back. The cart stands beside the ambulance.", "", t._cart)
	_add("lights", i.get("lights", false), ["press", "{siren}, next to the ambulance or in the cab"], "Try the lights.", "", "", game.truck)
	_report()


func _reach(i: Dictionary) -> void:
	var c: Dictionary = t.patient.c
	if not i.has("t_there"):
		_add("lights_on", t.ambulance.mode > 0 or int(c.pri) > 1 or crew.far(_job) < t.close_by(_job), ["press", "{siren}, in the cab or next to it"], "Turn on the lights and siren.", "Minutes count on this one. Signals with a detector give you the green.", "", game.truck)
		_drive(t.close_by(_job))
	_add("gloves", i.get("gloves", false), ["use"], "Put gloves on.", "Always, before you touch anybody. They are in the box on the ambulance's side.", "", _near(["gloves", "gloves_l"]))
	for g: String in c.gear:
		_add("take_" + g, i.gear.has(g), ["use"], "Take the %s." % MedicKit.GEAR[g], "", "", _near([g, g + "_l"]))
	if t.body == null:
		return
	_add("scene", i.get("scene", false), ["use"], "Look at the scene. Is it safe?", "A second patient helps nobody.", "", t.things.get("scene"))
	_add("walk", c.gear.all(func(g: String) -> bool: return i.gear.get(g, "") == "here"), ["wait", "Walk over"], "Go to the patient.", "", "", t.body)


func _check(what: String, act: Array, do: String, why: String, z: String) -> void:
	_add("check_" + what, t.active.info.seen.has(what), act, do, why, t.active.info.get("found", {}).get(what, ""), _zone(z))


func _find_out(i: Dictionary, p: Patient) -> void:
	if p.kind == "worker":
		_add("check_look", i.seen.has("look"), ["care", "Talk"], "Look them over, head to toe.", "There's blood. Find where it comes from before anything else.", i.get("found", {}).get("look", ""), _zone("chest"))
		_treat("dressing", "Heavy bleeding comes first, even before the airway.")
	_check("airway", ["hold"], "Check the airway.", "Airway first, then breathing, then the pulse.", "head")
	_check("breathing", ["hands"], "Watch the breathing.", "", "chest")
	_check("pulse", ["hands"], "Feel the pulse.", "", "hand")
	if p.kind == "overdose":
		_treat("bvm", "They hardly breathe at all. Breathe for them before anything else.")
	if p.kind in ["asthma", "chest"]:
		_treat("sit_up", "It's easier to breathe that way, and it costs you nothing.")
	if p.kind == "allergy":
		_add("ask_what", i.asked.has("what"), ["care", "Talk"], "Ask: %s" % MedicKit.ASK.what, "", i.asked.get("what", ""), _zone("head"))
		_treat("epi", "Hives and trouble breathing after something they ate: this can't wait for the monitor.")
	for k: String in ["what", "history", "medicines"] if p.kind != "allergy" else ["what", "allergies", "history"]:
		_add("ask_" + k, i.asked.has(k), ["care", "Talk"], "Ask: %s" % MedicKit.ASK[k], "", i.asked.get(k, ""), _zone("head"))
	for k: String in MedicKit.FIRST:
		_measure(k, (i.got.get(k, []) as Array).size() > 0)
	for k: String in p.c.exam:
		if MedicKit.MEASURE.has(k):
			_measure(k, i.got.has(k) or i.seen.has(k))
		else:
			_add("check_" + k, i.seen.has(k), ["screen", "Take a 12-lead"] if k == "twelve" else ["care", "Talk"], {"twelve": "Take a 12-lead.", "look": "Look them over, head to toe.", "fast": "Ask them to smile, raise both arms and say a sentence."}.get(k, "Check them."), "", i.get("found", {}).get(k, ""), _zone("chest"))
	_add("dx_" + p.kind, i.get("dx", "") == p.kind, ["care", "Record"], "Note your working diagnosis: %s." % crew.cause(p.kind).to_lower(), str(MedicKit.TELLS.get(p.kind, "")), "", _zone("chest"))
	for g: Array in t.wants():
		var k: String = g[0]
		if g.has("dextrose") and not p.can_swallow() and not p.has("glucose"):
			k = "dextrose"
		if k != "cpr" and not g.any(p.has):
			_treat(k, "They can't swallow, so it goes in a vein." if k == "dextrose" else "")
	if p.kind == "sugar":
		_add("wait", p.now.sugar >= 70.0 and p.now.awake >= 0.85, ["wait", "Give it a minute"], "Wait for the sugar to come up.", "Check it again when they look brighter.", "", _zone("head"))
	for k: String in MedicKit.FIRST:
		var l: Array = i.got.get(k, [])
		_measure(k, p.kind == "lift" or l.size() > 1 and float(l[-1][0]) >= float(i.get("t_treat", 0.0)), "_again")


## A heart that has stopped comes before everything else.
func _heart(i: Dictionary, p: Patient) -> void:
	_check("pulse", ["hands"], "Feel for a pulse.", "", "hand")
	if not p.stopped:
		return
	_add("cpr", p.has("cpr"), ["care", "Start compressions"], "Start compressions.", "Hard and fast, and hardly ever stop. Your partner does them, so your hands are free.", "", _zone("chest"))
	_treat("pads", "The monitor can look at the rhythm through them.")
	_treat("bvm")
	if not p.shockable():
		return
	var round_ := p.good == 0 and p.flow > 0.1 or p.good > 0 and p.pressed >= Patient.CPR_ROUND
	if not round_:
		_add("cpr_go", t.helping or t.pushing, ["care", "Start compressions"], "Back to compressions.", "Right away after a shock.", "", _zone("chest"))
		_add("cpr_wait", false, ["wait", "%d of %d seconds" % [int(p.pressed), int(Patient.CPR_ROUND)] if p.good > 0 else "A few more seconds"], "Keep the compressions going.", "The heart needs blood before a shock can help.", "", _zone("chest"))
		return
	_add("clear", not t.helping, ["screen", "Everybody clear"], "Everybody clear.", "Nobody touches the patient during a shock.", "", _zone("chest"))
	_add("shock", false, ["screen", "Shock"], "Give the shock.", "", "", _zone("chest"))


## From the scene to the hospital, or home.
func _away(i: Dictionary, p: Patient) -> void:
	var rear := game.truck._rear
	if i.stage == "scene" and p.c.go[0] == "release" and not i.on:
		_add("release", false, ["care", "Where next"], "They can stay here. Have them sign.", "Wide awake, normal numbers, and nothing that needs the hospital.", "", _zone("chest"))
		return
	if i.stage == "released":
		if i.cot == "out":
			_add("cot_raise2", not i.low, ["hands"], "Raise the stretcher.", "It goes back empty.", "", t.cot_use)
			_add("cot_push5", i.push or t._cot_by_rear(), ["hands"], "Push it to the ambulance.", "", "", t.cot_use)
			_add("cot_back3", t._cot_by_rear(), ["wait", "Walk"], "Take it to the rear doors.", "", "", rear)
			_add("cot_load3", false, ["hands"], "Put the stretcher in.", "", "", rear)
		_add("pack", i.get("packed", false), ["hands"], "Pack up your bags.", "", "", t.to_pack())
		return
	if i.stage == "scene":
		_add("cot_out", i.cot == "out", ["hands"], "Take the stretcher out.", "It's behind the rear doors.", "", rear)
		if not i.on:
			var by: bool = i.cot == "out" and t.cot.global_position.distance_to(t.body.global_position) < 2.8
			_add("cot_push", by or i.push, ["hands"], "Push the stretcher to the patient.", "", "", t.cot_use)
			_add("cot_there", by, ["wait", "Walk"], "Bring it next to the patient.", "", "", t.body)
			_add("cot_stop", not i.push, ["hands"], "Let go of it.", "", "", t.cot_use)
			_add("cot_low", i.low, ["hands"], "Lower it.", "", "", t.cot_use)
			_add("cot_move", false, ["hands"], "Help the patient onto it.", "", "", t.cot_use)
			return
		_add("cot_raise", not i.low, ["hands"], "Raise the stretcher.", "", "", t.cot_use)
		_add("cot_push2", i.push or t._cot_by_rear(), ["hands"], "Push it to the ambulance.", "", "", t.cot_use)
		_add("cot_back", t._cot_by_rear(), ["wait", "Walk"], "Take it to the rear doors.", "", "", rear)
		_add("cot_load", false, ["hands"], "Put the stretcher in.", "", "", rear)
		return
	if i.stage == "aboard":
		_add("team_" + str(p.c.tell), i.get("told", "") != "", ["page", "{tablet}, then \"Call %s\"" % MedicTrade.hospital()], "Call the hospital: %s." % str(MedicKit.TEAMS[p.c.tell]).to_lower(), "The right people should be at the door when you get there.")
		_add("go_" + str(p.c.go[0]), false, ["page", "{tablet}, then \"To the hospital\""], "Go to the hospital, %s." % ("with lights and siren" if p.c.go[0] == "hot" else "without the siren"), "", "", crew.spot(_job).at)
		return
	if i.stage == "there":
		_add("cot_out2", i.cot == "out", ["hands"], "Take the stretcher out.", "", "", rear)
		_add("cot_push3", i.push or t._cot_at_nurse(), ["hands"], "Push it to the nurse at the door.", "", "", t.cot_use)
		_add("cot_nurse", t._cot_at_nurse(), ["wait", "Walk"], "Bring the patient to the nurse.", "", "", t.nurse)
		_add("handover", false, ["hands"], "Give your handover.", "Who they are, what happened, what you found and what you gave.", "", t.things.get("nurse"))
		return
	_add("cot_clean", i.get("clean", false), ["hands"], "Clean the stretcher.", "A fresh sheet for the next patient.", "", t.cot_use)
	_add("cot_push4", i.push or i.cot == "rig" or t._cot_by_rear(), ["hands"], "Push it to the ambulance.", "", "", t.cot_use)
	_add("cot_back2", i.cot == "rig" or t._cot_by_rear(), ["wait", "Walk"], "Take it to the rear doors.", "", "", rear)
	_add("cot_load2", i.cot == "rig", ["hands"], "Put the stretcher in.", "", "", rear)
	_add("restock_er", t.full(), ["use"], "Restock from the cart at the entrance.", "", "", t.things.get("er_restock"))
