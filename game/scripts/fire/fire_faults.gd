class_name FireFaults
extends RefCounted
## What goes wrong with the fire protection of a building, each put into the building itself: the panel, the
## people and the walk-through all see the real thing.

## id: [title, what the customer says, minutes, invoice, level]
const KINDS := {
	"pull_latched": ["Alarm won't reset", ["Somebody's kid pulled a handle. The fire engine came and went, and we can't make it stop.", "The alarm keeps coming back whenever we press RESET. There's no fire. The firefighters checked."], 25, 190, 0],
	"ac_power": ["Panel beeping", ["The red box in the electrical room has been beeping since the electrician left.", "There's a yellow light on the alarm box and it chirps at us all day."], 30, 220, 0],
	"ext_used": ["Extinguisher used", ["Someone let off an extinguisher at the summer party. They put it back. I don't know which one it was.", "We had a small fire in a trash can and put it out ourselves. The extinguisher went back on its hook."], 30, 240, 0],
	"elight_battery": ["Emergency light went out", ["The power was off for ten minutes last night and one of the emergency lights never came on."], 30, 210, 0],
	"valve_closed": ["Supervisory signal", ["Monitoring station: a supervisory signal since this morning, and nobody's picking up over there.", "A plumber was in yesterday. Now the alarm box has an orange light."], 30, 240, 0],
	"batteries": ["Panel beeping", ["The alarm box started beeping in the night. The lights are all on, so it isn't the power.", "It beeps. We press the button, it stops, and the next morning it beeps again."], 40, 330, 1],
	"device_missing": ["Panel beeping after renovations", ["The painters finished on Friday. The alarm box has been beeping ever since."], 40, 330, 1],
	"zone_disabled": ["Yellow light left on", ["The last company turned something off so they could work, and I don't think they turned it back on."], 35, 260, 1],
	"head_fused": ["Sprinkler head broken", ["A ladder hit a sprinkler. There was water everywhere until the firefighters shut it off.", "We had a burst sprinkler head. The water is off. We need it back on tonight, or the insurance company shuts us down."], 50, 460, 1],
	"nac_dead": ["One horn stayed quiet", ["At the fire drill one of the horns didn't go off. Nobody can agree which one."], 50, 380, 1],
	"nac_open": ["Panel beeping", ["It's beeping again. Somebody was here hanging pictures yesterday, if that matters.", "The alarm box says something about a circuit."], 50, 360, 2],
	"detector_dusty": ["False alarms", ["Third false alarm this week. The fire department says the next one comes with a bill.", "It goes off for no reason. We're all sick of standing in the parking lot."], 50, 380, 2],
	"ground": ["Panel beeping, on and off", ["It beeps when it rains, or when someone slams a door. The last technician couldn't find anything."], 70, 520, 2],
	"el_breaker": ["All the exit signs are dark", ["None of our exit signs are lit, and it's not the power. The lights are on.", "The EXIT signs went out on Tuesday. All of them."], 35, 230, 0],
	"ex_blocked": ["Fire inspector's letter", ["We got a letter from the fire inspector. It says one of our exit signs is blocked."], 25, 170, 0],
	"el_lamp": ["Emergency light half dark", ["During the storm one of the emergency lights only worked on one side."], 35, 230, 0],
	"ex_dark": ["Exit sign not lit", ["One of the EXIT signs is dark. The one beside it is fine.", "You can't read one of our exit signs in the evening."], 35, 230, 1],
	"ex_missing": ["Exit sign gone", ["Somebody took an exit sign, probably for a dorm room wall. There are wires hanging out."], 35, 280, 1],
	"el_charger": ["Emergency light keeps dying", ["You guys changed the battery in the spring. It's dead again."], 45, 310, 1],
	"el_aim": ["Dark spot in the power outage", ["When the power went out, one stretch of floor was pitch dark, even though the lamp was on. I almost fell."], 40, 250, 1],
	"ex_arrow": ["Exit sign points the wrong way", ["The architect walked through and says one of the signs sends people the wrong way."], 35, 230, 1],
	"el_90": ["Failed the ninety minute test", ["Our own people did the yearly test. One light died before the end. They wrote down which."], 45, 290, 2],
	"el_switched": ["Emergency light comes on every night", ["When we lock up and turn the lights off, one of the emergency lights comes on. By morning it's dead."], 60, 420, 2],
}
const CAUSES := {
	"el_breaker": "The breaker of the exit and emergency lights was off", "ex_blocked": "Something hung in front of an exit sign",
	"el_lamp": "A lamp head had failed", "ex_dark": "An exit sign's light strip had failed", "ex_missing": "An exit sign had been taken down",
	"el_charger": "A charger board had failed", "el_aim": "A lamp head had been knocked out of aim", "ex_arrow": "An exit sign's arrow pointed the wrong way",
	"el_90": "A battery didn't last ninety minutes", "el_switched": "An emergency light was wired to the light switch",
	"pull_latched": "A pull station had been left pulled", "ac_power": "The panel's breaker was off", "ext_used": "An extinguisher had been used",
	"elight_battery": "An emergency light's battery was worn out", "valve_closed": "The sprinkler valve had been shut", "batteries": "The panel's standby batteries were worn out",
	"device_missing": "A detector had been taken down", "zone_disabled": "A zone had been left disabled", "head_fused": "A sprinkler head had opened",
	"nac_dead": "A horn strobe had failed", "nac_open": "A wire was off behind a horn strobe", "detector_dusty": "A smoke detector was full of dust",
	"ground": "A pinched wire was touching ground",
}
## What a yearly inspection may turn up.
const FOUND := {
	"none": "Nothing was wrong", "batteries": "The panel's standby batteries were worn out", "nac_dead": "A horn strobe didn't sound",
	"ext_used": "An extinguisher was empty", "detector_dead": "A smoke detector didn't respond to smoke",
}


## What a building must have for a kind of fault to happen there.
const NEEDS := {"pull_latched": "pull", "valve_closed": "valve", "head_fused": "valve", "ext_used": "mounts", "device_missing": "smoke", "zone_disabled": "smoke", "detector_dusty": "smoke",
	"nac_dead": "hornstrobe", "nac_open": "hornstrobe", "ground": "pull", "ac_power": "panel", "batteries": "panel", "inspect": "panel"}
static var _has := {}


## Whether a kind of call can come from a building, by its plan: it need not be standing yet.
static func can(p: Premises.Place, kind: String) -> bool:
	if not _has.has(p.d.plan):
		var has := {"size": 0}
		var m: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/life/sites/%s.json" % p.d.plan))
		for d: Dictionary in m.get("devices", []):
			var k: String = Catalogue.get_device(d.id).get("kind", "")
			has["hornstrobe" if k == "speakerstrobe" else k] = true
			if k == "detector" and Catalogue.sensing(d.id) == "smoke":
				has.smoke = true
			if d.id.begins_with("fire_extinguisher") or d.id.begins_with("extinguisher_"):
				has.mounts = true
			if k == "elight":
				has.lights = true
			has.size += int(k != "sprinkler")
			if k == "exitsign":
				has.signs = true
		for q: Dictionary in m.get("props", []):
			if q.get("model", "") == "panelboard":
				has.board = true
		_has[p.d.plan] = has
	var has: Dictionary = _has[p.d.plan]
	if kind in ["ac_power", "el_breaker", "el_switched", "el_year"] and not has.has("board"):
		return false
	if kind in ["el_month", "el_year"]:
		return has.has("lights") and has.has("signs")
	if Egress.KINDS.has(kind):
		return Egress.can(has, kind) and has.has("panel")
	return has.has(NEEDS.get(kind, "panel")) and has.has("panel")


static func big(p: Premises.Place) -> bool:
	can(p, "inspect")
	return _has[p.d.plan].size >= 100


static func of_kind(p: Premises.Place, kinds: Array) -> Array:
	return p.builder.devices().filter(func(d: Device) -> bool: return d.kind() in kinds)


static func smokes(p: Premises.Place) -> Array:
	return of_kind(p, ["detector"]).filter(func(d: Device) -> bool: return Catalogue.sensing(d.device_id) == "smoke")


static func indoors(p: Premises.Place, d: Device) -> bool:
	return p.fire.sim.room_at(d.global_position - d.global_transform.basis.z * 0.2) >= 0


## The horns and strobes in the rooms.
static func sounders(p: Premises.Place) -> Array:
	return of_kind(p, ["horn", "hornstrobe", "speaker", "speakerstrobe"]).filter(func(d: Device) -> bool: return indoors(p, d))


static func mounts(p: Premises.Place) -> Array:
	return p.builder.devices().filter(func(d: Device) -> bool: return Hands.is_extinguisher_mount(d))


## Breaks something. Says what, and where.
static func plant(p: Premises.Place, w: FireWiring, kind: String, rng: RandomNumberGenerator) -> Dictionary:
	if Egress.KINDS.has(kind):
		return p.fire.egress.plant(kind, rng)
	var f := {"type": kind}
	var pick := func(list: Array) -> Device: return list[rng.randi() % list.size()]
	match kind:
		"pull_latched":
			f.dev = pick.call(of_kind(p, ["pull"]))
			f.dev.latched = true
			p.system.initiate(f.dev, f.dev.alarm_text())
			p.system.silence()
		"ac_power": w.breaker = false
		"batteries": w.worn = true
		"ext_used":
			f.dev = pick.call(mounts(p))
			f.dev.ext_charge = 0.15
			f.dev.ext_pin_in = false
		"valve_closed":
			f.dev = of_kind(p, ["valve"])[0]
			f.dev.interact(null)
		"zone_disabled":
			f.dev = pick.call(smokes(p))
			f.zone = f.dev.zone_label()
			p.system.set_zone_option(f.zone, "disabled", true)
		"device_missing":
			var d: Device = pick.call(smokes(p))
			f.merge({"id": d.device_id, "pos": d.global_position, "normal": -d.global_transform.basis.z, "zone": d.zone_label()})
			d.remove_from_world()
		"nac_open", "nac_dead":
			f.dev = pick.call(sounders(p).filter(func(d: Device) -> bool: return d.kind() in ["hornstrobe", "speakerstrobe"]))
			if kind == "nac_open":
				w.break_wire(f.dev)
			else:
				w.kill(f.dev)
		"detector_dead":
			f.dev = pick.call(smokes(p))
			w.kill(f.dev)
		"detector_dusty":
			f.dev = pick.call(smokes(p))
			f.dev.set_meta("dusty", 0.0)
			for i in 3:
				p.system.log_event("RESET  System normal")
				p.system.log_event("ALARM  " + f.dev.alarm_text())
			p.system.log_event("RESET  System normal")
		"head_fused":
			f.dev = pick.call(of_kind(p, ["sprinkler"]).filter(func(d: Device) -> bool: return indoors(p, d)))
			f.valve = of_kind(p, ["valve"])[0]
			f.valve.interact(null)
			p.fire._dirty = true
			p.fire._bind()
			var i := p.fire._sprinkler_devs.find(f.dev)
			p.fire.sim.sprinklers[i].fused = true
			p.fire.sim.heads_idle = false
			f.dev.fused = true
		"ground":
			f.dev = pick.call(sounders(p).filter(func(d: Device) -> bool: return d.kind() in ["hornstrobe", "speakerstrobe"]) + of_kind(p, ["pull"]))
			w.ground = f.dev
	w.step()
	return f


static func fixed(p: Premises.Place, w: FireWiring, f: Dictionary) -> bool:
	if Egress.KINDS.has(f.type):
		return p.fire.egress.fixed(f)
	var d: Device = f.dev if f.has("dev") and is_instance_valid(f.dev) else null
	match f.type:
		"none": return true
		"pull_latched": return d == null or not d.latched
		"ac_power": return w.breaker
		"batteries": return not w.worn
		"ext_used": return d == null or not d.ext_used()
		"valve_closed": return d.valve_open
		"zone_disabled": return not p.system.zone_option(f.zone, "disabled")
		"device_missing": return there(p, f) != null
		"nac_open", "nac_dead", "detector_dead": return d == null or not (w.open.has(d) or w.dead.has(d))
		"detector_dusty": return d == null or not d.has_meta("dusty")
		"head_fused": return (d == null or not d.fused) and f.valve.valve_open
		"ground": return not is_instance_valid(w.ground)
	return true


## The detector that hangs where one was missing, or null.
static func there(p: Premises.Place, f: Dictionary) -> Device:
	for d: Device in smokes(p):
		if d.global_position.distance_to(f.pos) < 0.5:
			return d
	return null


## Somebody else puts it right: the job was given up.
static func heal(p: Premises.Place, w: FireWiring) -> void:
	for c: String in w.lifted.keys():
		w.land(c)
	w.breaker = true
	w.worn = false
	w.ground = null
	for d: Variant in w.open.keys() + w.dead.keys():
		if is_instance_valid(d):
			w.mend(d)
	for d: Device in p.builder.devices():
		if d.has_meta("dusty"):
			d.remove_meta("dusty")
		if Hands.is_extinguisher_mount(d) and d.ext_used():
			d.recharge()
		if d.kind() == "sprinkler":
			d.fused = false
		if d.kind() == "valve" and not d.valve_open:
			d.interact(null)
		if d.kind() == "riser" and d.test_valve_open:
			d.interact(null)
		if d.kind() == "pull":
			d.latched = false
	for z: String in p.system.program.zones.keys():
		p.system.set_zone_option(z, "disabled", false)
	p.fire.egress.heal()
	p.fire._pull_device_state()
	w.step()
	p.system.reset()
