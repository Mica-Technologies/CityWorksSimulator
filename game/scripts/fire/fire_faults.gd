class_name FireFaults
extends RefCounted
## What goes wrong with the fire protection of a building, each put into the building itself: the panel, the
## people and the walk-through all see the real thing.

## id: [title, what the customer says, minutes, invoice, level]
const KINDS := {
	"pull_latched": ["Alarm will not reset", ["Somebody's kid pulled a handle. The fire engine has been and gone, and we can't make it stop.", "The alarm keeps coming back whenever we press RESET. There is no fire. The firefighters looked."], 25, 190, 0],
	"ac_power": ["Panel beeping", ["The red box in the electrical room has been beeping since the electrician left.", "There is a yellow light on the alarm box and it chirps at us all day."], 30, 220, 0],
	"ext_used": ["Extinguisher used", ["Someone let off an extinguisher at the summer party. They put it back. I don't know which one it was.", "We had a small fire in a bin and put it out ourselves. The extinguisher went back on its hook."], 30, 240, 0],
	"elight_battery": ["Emergency light went out", ["The power was off for ten minutes last night and one of the emergency lights never came on."], 30, 210, 0],
	"valve_closed": ["Supervisory signal", ["Monitoring station: a supervisory signal since this morning, and nobody answers there.", "A plumber was in yesterday. Now the alarm box has an orange light."], 30, 240, 0],
	"batteries": ["Panel beeping", ["The alarm box started beeping in the night. The lights are all on, so it isn't the power.", "It beeps. We press the button, it stops, and next morning it beeps again."], 40, 330, 1],
	"device_missing": ["Panel beeping after building work", ["The painters finished on Friday. The alarm box has been beeping ever since."], 40, 330, 1],
	"zone_disabled": ["Yellow light left on", ["The last company turned something off so they could work, and I don't think they turned it on again."], 35, 260, 1],
	"head_fused": ["Sprinkler head broken", ["A ladder caught a sprinkler. There was water everywhere until the firefighters shut it off.", "We had a burst sprinkler head. The water is off. We need it back on tonight, or the insurers close us."], 50, 460, 1],
	"nac_dead": ["One horn stayed quiet", ["At the fire drill one of the horns did not go off. Nobody can agree which one."], 50, 380, 1],
	"nac_open": ["Panel beeping", ["Beeping again. A man was here hanging pictures yesterday, if that matters.", "The alarm box says something about a circuit."], 50, 360, 2],
	"detector_dusty": ["False alarms", ["Third false alarm this week. The fire department says the next one comes with a bill.", "It goes off for no reason. We are all sick of standing in the car park."], 50, 380, 2],
	"ground": ["Panel beeping, on and off", ["It beeps when it rains, or when someone slams a door. The last technician could not find anything."], 70, 520, 2],
}
const CAUSES := {
	"pull_latched": "A pull station had been left pulled", "ac_power": "The panel's breaker was off", "ext_used": "An extinguisher had been used",
	"elight_battery": "An emergency light's battery was worn out", "valve_closed": "The sprinkler valve had been shut", "batteries": "The panel's standby batteries were worn out",
	"device_missing": "A detector had been taken down", "zone_disabled": "A zone had been left disabled", "head_fused": "A sprinkler head had opened",
	"nac_dead": "A horn strobe had failed", "nac_open": "A wire was off behind a horn strobe", "detector_dusty": "A smoke detector was full of dust",
	"ground": "A pinched wire was touching ground",
}
## What a yearly inspection may turn up.
const FOUND := {
	"none": "Nothing was wrong", "batteries": "The panel's standby batteries were worn out", "nac_dead": "A horn strobe did not sound",
	"ext_used": "An extinguisher was empty", "elight_battery": "An emergency light's battery was worn out", "detector_dead": "A smoke detector did not answer to smoke",
}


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
		"elight_battery":
			f.dev = pick.call(p.builder.devices().filter(func(d: Device) -> bool: return d.is_emergency_light()))
			f.dev.set_battery_low(true)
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
			f.dev = pick.call(sounders(p).filter(func(d: Device) -> bool: return d.kind() == "hornstrobe"))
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
			f.dev.fused = true
		"ground":
			f.dev = pick.call(sounders(p).filter(func(d: Device) -> bool: return d.kind() == "hornstrobe") + of_kind(p, ["pull"]))
			w.ground = f.dev
	w.step()
	return f


static func fixed(p: Premises.Place, w: FireWiring, f: Dictionary) -> bool:
	var d: Device = f.dev if f.has("dev") and is_instance_valid(f.dev) else null
	match f.type:
		"none": return true
		"pull_latched": return d == null or not d.latched
		"ac_power": return w.breaker
		"batteries": return not w.worn
		"ext_used": return d == null or not d.ext_used()
		"elight_battery": return d == null or not d.battery_low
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
		if d.battery_low:
			d.set_battery_low(false)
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
	p.fire._pull_device_state()
	w.step()
	p.system.reset()
