class_name RadioTrade
extends Crew
## The radio technician's work: the city's five radio sites, the radios of the police, the fire department and
## the works crews, and the sets in their vehicles. A job breaks one thing in the system (see RadioFaults);
## everything heard and measured follows from that.

## kind: [title, what the caller says, minutes, pay, level]
const KINDS := {
	"plug_order": ["Channels in the wrong places", ["Fire used to be on 5 on my radio. Now everything is somewhere else."], 25, 120, 0],
	"plug_scan": ["Radio misses calls", ["I keep missing calls on the other channels. Everybody else hears them."], 25, 120, 0],
	"plug_alias": ["Wrong name on the console", ["When this crew talks, my screen says SPARE 9. Who is that?"], 25, 110, 0],
	"plug_controls": ["Radio says NO SYSTEM", ["It says NO SYSTEM wherever I go. It came out of a drawer."], 25, 140, 0],
	"wrong_tone": ["The repeater ignores one crew", ["We hear everybody, but nobody answers us. It started after the new settings."], 25, 140, 0],
	"plug_group": ["Low tone on channel 1", ["I turn it to 1, press the key, and it honks at me."], 25, 140, 0],
	"plug_nac": ["Radio hears nothing", ["It has bars, but it hears nothing and nobody hears it."], 25, 150, 1],
	"plug_id": ["Two crews knock each other off", ["Every time we talk, the other car drops off the system."], 25, 160, 1],
	"plug_key": ["A warble on TAC 1", ["TAC 1 is just a warble, and the screen says ENCRYPTED."], 25, 160, 1],
	"bricked": ["Radio won't start", ["Somebody pulled the cable while it was loading. Now it's dead."], 25, 160, 1],
	"plug_emergency": ["The orange button does nothing", ["I pressed my emergency button on test day, and dispatch saw nothing."], 25, 180, 2],
	"car_coax": ["Deaf radio in a vehicle", ["The radio in this one can't hear on half the streets. My portable does better."], 35, 190, 0],
	"car_whip": ["Radio fades as it drives", ["It fades in and out, worse in the rain."], 35, 190, 0],
	"car_fuse": ["Dead radio in a vehicle", ["The radio is dead. It died when they put the new light bar in."], 30, 160, 0],
	"amp": ["A repeater is dead", ["A whole crew went quiet. They say the repeater doesn't answer."], 60, 420, 0],
	"rectifier": ["Site running on batteries", ["DC VOLTAGE LOW at the site, and falling. The lights are on, they say."], 60, 460, 1],
	"battery": ["Battery fault", ["BATTERY FAULT. If the street power goes, so does the site."], 60, 480, 1],
	"generator_fuel": ["Generator failed its test", ["GENERATOR FAIL. It was test day today."], 60, 380, 1],
	"generator_battery": ["Generator won't start", ["GENERATOR FAIL again. They say it didn't even turn over."], 60, 380, 1],
	"gps": ["Site lost its clock", ["CLOCK HOLDOVER. It has been on since breakfast."], 60, 400, 1],
	"air": ["Hot shelter", ["HIGH TEMPERATURE at the site. Two channels shut themselves off."], 60, 420, 1],
	"ground_bar": ["Hum on the dispatch lines", ["There's been a hum on every call through that site since the weekend."], 60, 420, 1],
	"door_wire": ["Door alarm in the night", ["INTRUSION at ten past two. A patrol checked: the door is locked."], 60, 320, 1],
	"arrestor": ["Deaf since the storm", ["Since the storm this site hears almost nobody, but they hear it fine."], 60, 480, 2],
	"cavity": ["One call in five is weak", ["Now and then a call is weak, on any group. The next one is fine."], 60, 480, 2],
	"base_station": ["Base station low", ["It says BASE STATION. Nobody's complained yet."], 60, 640, 2],
	"duplexer": ["Repeater deaf while it talks", ["The far crews drop out as soon as the repeater sends."], 60, 460, 2],
	"wet_jumper": ["Antenna alarm in the rain", ["ANTENNA VSWR every time it rains, and crews near there have trouble hearing."], 75, 720, 2],
	"tower_amp": ["Dispatch can't hear a district", ["They hear us, but we can't hear them, all around that site."], 75, 780, 2],
	"rust": ["Site hears poorly when the phones are busy", ["It's worst at five o'clock, when everybody is on the phone."], 75, 720, 2],
	"crushed_coax": ["Antenna alarm in any weather", ["ANTENNA VSWR, sun or rain, since the painters were on the tower."], 80, 980, 3],
	"dish": ["The link comes and goes", ["SITE LINK DOWN, then up, then down. It was really windy last night."], 75, 760, 3],
	"clock_slip": ["Strong and garbled", ["Full bars, and it sounds like a robot under water."], 60, 520, 3],
	"fibre_cut": ["A site on its own", ["SITE LINK DOWN. Radios near it say SITE TRUNKING."], 60, 640, 3],
	"door_lock": ["Break-in at a site", ["INTRUSION at ten past two, and the fence camera shows the gate open."], 75, 520, 3],
	"tower_light": ["Tower light out", ["Somebody sent a picture of the tower at night. There's no red light on it."], 75, 760, 3],
	"controller": ["Radios say FAILSOFT", ["Strangers are talking over each other near that site. The screens say FAILSOFT."], 60, 560, 3],
}
## Which kinds look alike from the outside.
const GROUPS := [
	["plug_order", "plug_scan", "plug_alias", "plug_controls", "wrong_tone", "plug_group", "plug_nac", "plug_id", "plug_key", "bricked", "plug_emergency"],
	["car_coax", "car_whip", "car_fuse"],
	["rectifier", "battery", "generator_fuel", "generator_battery", "air"],
	["arrestor", "cavity", "base_station", "wet_jumper", "crushed_coax", "tower_amp", "rust", "duplexer", "amp"],
	["gps", "clock_slip", "fibre_cut", "dish", "controller"],
	["door_wire", "door_lock", "ground_bar", "tower_light"],
]
## What has to be measured after the repair: [words on the card, the probes that show it, the part they are on].
const PROOF := {
	"wet_jumper": ["Power up and back measured again", ["watts", "line_tx", "sweep", "distance"], "meter"], "crushed_coax": ["Power up and back measured again", ["watts", "line_tx", "sweep", "distance"], "meter"],
	"arrestor": ["Receivers measured again", ["sensitivity", "spectrum"], "splitter"], "tower_amp": ["Receivers measured again", ["sensitivity", "spectrum"], "splitter"], "rust": ["Receivers measured again", ["sensitivity", "spectrum"], "splitter"],
	"cavity": ["Channel 3 measured again", ["watts3"], "can3"], "base_station": ["The new drawer measured", ["station4", "monitor"], "station4"],
	"gps": ["Clock checked again", ["delay"], "clock"], "clock_slip": ["Clock checked again", ["delay"], "clock"],
	"fibre_cut": ["Link measured again", ["link"], "link"], "dish": ["Link measured again", ["link"], "link"],
	"air": ["Shelter's temperature read", ["temp"], "lead"], "rectifier": ["Direct current measured again", ["dc"], "breaker"], "battery": ["The new string measured", ["block23"], "block23"],
	"generator_fuel": ["Generator run, 240 V measured", ["generator"], "generator"], "generator_battery": ["Generator run, 240 V measured", ["generator"], "generator"],
	"ground_bar": ["Ground measured again", ["ohms"], "ground"], "door_wire": ["Door switch measured again", ["door"], "keypad"],
	"duplexer": ["Repeater measured, quiet and sending", ["duplexer", "monitor"], "notch2"], "amp": ["Repeater measured again", ["repeater", "monitor"], "repeater"],
	"car_coax": ["Power up and back measured again", ["car_watts"], "head"], "car_whip": ["Power up and back measured again", ["car_watts"], "head"], "car_fuse": ["Fuse measured again", ["car_dc"], "fuse"],
}
## The parts each fault is in. Anything else that is changed was good.
const BAD := {
	"wet_jumper": ["jumper"], "crushed_coax": ["coax"], "arrestor": ["arrestor_rx"], "tower_amp": ["tower_amp"], "base_station": ["station4"], "gps": ["gps"], "fibre_cut": ["fibre"], "air": ["air1"],
	"rectifier": ["rect2", "rect3"], "battery": ["block21", "block22", "block23", "block24"], "generator_battery": ["gen_battery"], "ground_bar": ["ground"], "rust": ["joint"], "door_wire": ["keypad"], "door_lock": ["door", "gate"],
	"tower_light": ["beacon"], "amp": ["repeater"], "car_coax": ["cable"], "car_whip": ["whip"], "car_fuse": ["fuse"],
}
const CLIMBS := {"jumper": "The antenna jumper", "tower_amp": "The tower-top amplifier", "joint": "The antenna clamps", "dish": "The dish", "beacon": "The tower light"}
const BENCH := Vector3(9.9, 0.9, 19.12)

var world := RadioWorld.new()
var shop: RadioShop
var seen := {}                      # what was measured on this job before the repair, and after: probe -> reading
var after := {}
var _lens: Usable                   # stands for a part while an instrument is in the hand
var _bench: RadioBench


func _init() -> void:
	id = "radio"
	title = "Radio technician"
	icon = "antenna"
	group = "Utilities"
	company = "Merrimack radio shop"
	blurb = "Towers, repeaters and radios: how the police, the fire department and the works crews talk."
	pitch = "You keep the city's radio system on the air, from a shop beside the dispatch floor. Five sites send every call at once. When one goes deaf, somebody out there calls for help and nobody hears. Measure first, tell dispatch before a site goes off, climb only with the transmitters down, and leave a reading that proves it's fixed."
	home = "headquarters"
	levels = ["Trainee", "Radio technician I", "Radio technician II", "Senior technician", "System specialist"]
	parts = RadioKit.PARTS
	tools = RadioKit.TOOLS
	vehicle = "van"
	works_within = [16.0, 25.0]
	opinion = "What the crews think"
	remembers = "dispatch remembers"
	guide = GUIDE
	pages = RadioPages.new()
	helper = RadioCoach.new()


func _wire() -> void:
	game.add_child(world)
	world.setup(game)
	_lens = Usable.new()
	_lens.collision_layer = 0
	add_child(_lens)
	for k: String in world.sites:
		var a: SiteArt = world.sites[k]
		a.allow = _allow.bind(k)
		a.worked.connect(_worked.bind(k))
		a.climb.connect(_ladder)
		var log: Usable = a.uses.log
		log.act = func() -> void: _sign("The site log is written up.")
		log.hint = "Write down what you did"
	game.main.premises.opened.connect(func(p: Premises.Place) -> void:
		if p == base():
			_dress())


func outfit() -> void:
	super()
	world.wake(true)


func kinds() -> Dictionary:
	if _kinds.is_empty() and world.ready_:
		for k: String in KINDS:
			_kinds[k] = KINDS[k] + [RadioFaults.LIST[k].title]
	return _kinds


var _kinds := {}


func alike(kind: String) -> Array:
	for g: Array in GROUPS:
		if kind in g:
			return g
	return []


func urgent() -> Array:
	return ["rectifier", "controller", "fibre_cut", "door_lock"].filter(func(k: String) -> bool: return int(KINDS[k][4]) <= level())


func tabs() -> Array:
	return ["Jobs", "Phone", "Sites", "Map", "Guide"] if practice else ["Jobs", "Phone", "Sites", "Map", "Parts", "Office", "Guide"]


func marks() -> Array:
	var out := []
	for s in world.net.sites:
		out.append([s.pos, s.title + " radio site", Color("2c6e9b")])
	if base():
		out.append([base().at(22.0, 0.0, 6.0), "Radio shop", Color("2c6e9b")])
	return out


func card_line(j: Dictionary) -> String:
	if j.has("where"):
		return "Dispatch: %s" % ("knows you're working there" if j.info.get("told", false) and not j.info.get("back", false) else ("knows you're done" if j.info.get("back", false) else "hasn't been told"))
	return ""


func hints() -> Array:
	return [[Keys.title("tablet"), game.devices.at_hand()], [Keys.title("torch"), "light"], [Keys.title("crouch"), "crouch"], ["Right mouse", "look closely"]]


# ---------------------------------------------------------------- where the work is

func _find_place(j: Dictionary) -> void:
	var f: Dictionary = RadioFaults.LIST[j.kind]
	var all := RadioFaults.places(world.net, j.kind)
	if f.on == "radio":
		if base() == null:
			return
		var from := 7100500 if not f.has("car") else 7100400
		all = all.filter(func(n: int) -> bool: return n > from and n < from + 100)
		if all.is_empty():
			return
		j.target = all[_rng.randi() % all.size()]
		var r: Dictionary = world.net.radios[j.target]
		j.spot = "Radio shop, %s" % (("the portable of %s" % r.alias.trim_suffix(" P").capitalize()) if not f.has("car") else r.alias.capitalize())
		return
	# Nobody digs up a roof, and it has no gate to break.
	if j.kind in ["fibre_cut", "door_lock"]:
		all = all.filter(func(k: String) -> bool: return world.net.site(k).kind != "roof")
	if all.is_empty():
		return
	j.target = all[_rng.randi() % all.size()]
	j.where = world.net.repeaters[j.target].at if f.on == "repeater" else j.target
	j.spot = "%s radio site" % world.net.site(j.where).title


func spot(j: Dictionary) -> Dictionary:
	if not j.has("spot"):
		return {"name": "", "at": Vector3.ZERO}
	if j.has("where"):
		return {"name": j.spot, "at": world.entrance(j.where)}
	return {"name": j.spot, "at": shop.global_position if is_instance_valid(shop) and is_same(j, active) else base().at(BENCH.x, 0.9, BENCH.z)}


func go_to(j: Dictionary) -> void:
	if j.has("where"):
		await game._travel(j.spot, world.entrance(j.where), true, world.parking.bind(j.where))
	else:
		await game.visit(base(), true)


func art() -> SiteArt:
	return world.sites.get(active.get("where", ""))


func _set_the_scene() -> void:
	seen = {}
	after = {}
	active.fault = RadioFaults.inject(world.net, active.kind, active.target)
	_dress()


## Puts the radio on the bench, or the vehicle in the yard, when the job has one and the shop is up.
func _dress() -> void:
	if active.is_empty() or active.has("where") or is_instance_valid(shop) or not base().ready or not active.has("fault"):
		return
	var p := base()
	var n: int = active.target
	if world.net.radios[n].has("car"):
		shop = RadioShop.vehicle(world, n)
		world.add_child(shop)
		# Behind it there has to be room to stand, and the shop's own van may be in the way.
		var x := 14.0
		var van := game.truck.global_position - p.at(0, 0, 0)
		if van.z > -4.0 and van.z < 14.0 and absf(van.x - x) < 5.0:
			x = van.x + (6.0 if van.x < 24.0 else -6.0)
		var at := p.at(x, 0.0, 5.0)
		at.y = game.main.world.ground(at, at.y, at.y + 1.5)
		shop.global_position = at
	else:
		shop = RadioShop.bench(world, n)
		world.add_child(shop)
		shop.global_position = p.at(BENCH.x, BENCH.y, BENCH.z)
	world.net.move(n, shop.global_position, "", world.net.radios[n].body)
	shop.worked.connect(_shop)


func _clear_the_scene() -> void:
	if not game.player.perch.is_empty() and game.player.perch.has("lower"):
		game.player.perch.lower.call()
	if active.has("fault"):
		RadioFaults.heal(world.net, active.fault)
	if active.has("where"):
		art().restore()
	else:
		var r: Dictionary = world.net.radios[active.target]
		r.plug = RadioNet.template(r.use, r.id, r.alias)
		r.dead = false
		r.known = true
	if is_instance_valid(shop):
		shop.queue_free()
	shop = null
	Party.works.put_back("radio")


## What was measured so far goes along: it is what the work is proved with.
func pack_job() -> Dictionary:
	return _as_it_stands().merged({"seen": seen, "after": after})


func unpack_job(d: Dictionary) -> bool:
	seen = d.seen.duplicate()
	after = d.after.duplicate()
	return super(d)


func shared() -> Array:
	return world.shared("radio")


func scenery() -> Array:
	return [shop] if is_instance_valid(shop) else []


# ---------------------------------------------------------------- hands, test set, meter

## The part under the crosshair, by the tool in the hand: the hands work it, the test set opens on it, and
## the meter reads it.
func through(u: Usable) -> Usable:
	if not u.info.has("radio") or Kit.tool == "hands":
		return u
	_lens.label = u.label
	_lens.info = u.info
	_lens.part = u.part
	_lens.act = Callable()
	_lens.hint = ""
	var of: Node = u.info.of
	if Kit.tool == "meter":
		var says: String = of.read(u.probe) if u.probe != "" else ""
		game.player.reading = says
		if says != "":
			_saw(u.probe, says)
	elif of is SiteArt:
		var page: String = RadioKit.PAGE.get(RadioKit.plain(u.part), "")
		if page != "":
			_lens.act = _open_set.bind(of, u.part, page)
			_lens.hint = "Put the test set on it"
	elif u.part in ["radio", "monitor", "head"]:
		_lens.act = _open_air
		_lens.hint = "Put the test set on it"
	return _lens


func _saw(what: String, says: String) -> void:
	if active.is_empty():
		return
	if not fixed():
		seen[what] = says
	# A site that is off the air proves nothing, and nor does a generator that stands still.
	elif not active.has("where") or world.net.site(active.where).powered():
		if what != "generator" or says == "240 V":
			after[what] = says


func _open_set(a: SiteArt, part: String, page: String) -> void:
	var b := RadioBench.for_site(world.net, a.site.id, page)
	b.line = "rx" if part == "arrestor_rx" else "tx"
	b.repeater = RadioKit.plain(part) in ["repeater", "notch"]
	if part.right(1).is_valid_int() and RadioKit.plain(part) in ["station", "can"]:
		b.channel = int(part.right(1))
	b.looked.connect(func(p: String) -> void: _saw(p, p))
	_show(b)


func _open_air() -> void:
	var b := RadioBench.for_radio(world.net, active.target)
	b.air = true
	b.looked.connect(func(_p: String) -> void: _saw("air", "air"))
	_show(b)


func _show(b: RadioBench) -> void:
	_bench = b
	game.windows.show_("bench")
	b.closed.connect(game.windows.close, CONNECT_DEFERRED)
	game.windows._hold.add_child(b)


## Why the hands may not do this now, or "". A new part comes out of the bag here.
func _allow(part: String, action: String, where: String) -> String:
	var a: SiteArt = world.sites[where]
	var told: bool = not active.is_empty() and active.get("where", "") == where and active.info.get("told", false)
	var s := a.site
	match [RadioKit.plain(part), action]:
		["ladder", "climb"]:
			if active.is_empty() or active.get("where", "") != where:
				return "There is no work for you up there."
			if s.powered() and active.kind != "dish":
				return "The antennas up there send 500 watts. Turn the site off at its breaker first."
		["breaker", "turn"]:
			if s.rec.power.breaker and not told:
				blame(14, "Took a site off the air without telling anyone")
		["door", "swing"]:
			if not s.rec.door.open and active.get("where", "") == where:
				if active.kind == "door_lock" and not active.info.get("police", false) and not fixed():
					blame(16, "Walked in on a break-in without the police")
				elif s.rec.door.armed and not told:
					blame(8, "Set off the door alarm without telling anyone")
		["coax", "replace"]:
			if s.powered():
				return "It carries the power of every transmitter. Turn the site off at its breaker first."
		["station", "replace"]:
			if not s.locked.has(int(part.right(1))):
				return "Take the channel out first."
	var need := RadioKit.needs(part, action)
	if need == "":
		return ""
	if Kit.draw(need).is_empty():
		var n := Kit.low(need)
		return "You need %s from the van." % (("an " if n.left(1) in ["a", "e", "i", "o", "u"] else "a ") + n)
	_changed(part)
	return ""


func _changed(part: String) -> void:
	if active.is_empty():
		return
	if seen.is_empty() and active.kind not in ["door_lock", "tower_light", "ground_bar"]:
		deed("blind")
	if part not in BAD.get(active.kind, []) or fixed():
		deed("waste", part)
	game.pass_time(20.0 if part == "coax" else 4.0)


func _worked(part: String, action: String, text: String, _where: String) -> void:
	if text != "":
		GameState.toast.emit(text, "warn" if text.begins_with("You need") or " first" in text else "info")
	deed("did", [part, action])


## Work on the bench or at a vehicle's back.
func _shop(part: String, action: String) -> void:
	var n: int = active.target
	var r: Dictionary = world.net.radios[n]
	match action:
		"open":
			if part == "monitor":
				_open_air()
				return
			var b := RadioBench.for_radio(world.net, n)
			b.written.connect(func(_n: int, whole: bool) -> void:
				if not whole:
					blame(15, "Pulled the cable in the middle of a write"))
			b.looked.connect(func(_p: String) -> void:
				if not b.copy.is_empty():
					_saw("settings", "read"))
			_show(b)
		"talk":
			if active.kind == "plug_emergency" and fixed() and not active.info.get("told", false):
				blame(10, "Set off an emergency alarm without warning anyone")
			var was_ok := fixed()
			var c := world.check(n, shop.global_position)
			var say: String = c.say
			if c.ok and not was_ok:
				say = "It gets a channel, but this isn't right yet. " + str(RadioFaults.LIST[active.kind].seen)
				if r.has("car"):
					say = "Dispatch hears you breaking up, and you're right outside their window."
			_saw("talk", say)
			if c.ok and was_ok:
				active.info.tried = true
			GameState.toast.emit(say, "good" if c.ok and was_ok else "warn")
		"replace":
			var need := RadioKit.needs(part, action)
			if Kit.draw(need).is_empty():
				GameState.toast.emit("You need a %s from the van." % Kit.low(need), "warn")
				return
			_changed(part)
			match part:
				"fuse": r.car.fuse = true
				"cable": r.car.coax = 0.8
				"whip": r.car.whip = 0.0
			GameState.toast.emit({"fuse": "The bare wire is wrapped, and a new fuse is in.", "cable": "A new cable, clear of the spare tire.", "whip": "New mount on clean metal, new antenna on it."}[part], "info")
		"sign": _sign("The tag is on it: what was wrong, what you did, the date." if not r.has("car") else "The work order is written up.")


func _sign(says: String) -> void:
	if active.is_empty():
		return
	if not fixed():
		GameState.toast.emit("There's nothing to write yet.", "info")
		return
	active.info.signed = true
	GameState.toast.emit(says, "good")


# ---------------------------------------------------------------- up the tower

func _ladder(a: SiteArt) -> void:
	game.windows.show_("ladder")
	var v := game.windows._panel("How far up?", 560, 0)
	v.add_child(game.windows._words("Two lanyards, and always keep one clipped on.", 18, UI.MUTED))
	for k: String in CLIMBS:
		if a.stops.has(k):
			var b := game.windows._button(CLIMBS[k] + (", %d ft up" % roundi(float(a.stops[k].y) * 3.281) if a.stops[k].y > 1.0 else ", at the foot of the mast"), func() -> void:
				game.windows.close()
				climb_to(a, k))
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			b.set_meta("id", k)
			v.add_child(b)


func climb_to(a: SiteArt, stop: String) -> void:
	game.pass_time(3.0 + float(a.stops[stop].y) / 12.0)
	var at: Vector3 = a.stops[stop]
	var out := Vector3(at.x - SiteArt.FOOT.x, 0, at.z - SiteArt.FOOT.z)
	out = out.normalized() if out.length() > 0.35 else Vector3(-1, 0, 0)
	# The lamp is worked on from the side the antenna is not on.
	if stop == "beacon":
		out = Vector3(1, 0, 0)
	var eye := at + out * 1.2 + Vector3(0, 0.25, 0)
	var p := game.player
	p.perch = {"at": a.to_global(eye - Vector3(0, Player.EYE, 0)), "site": null, "stop": stop, "lower": _down.bind(a)}
	p.global_position = p.perch.at
	p.velocity = Vector3.ZERO
	var look := a.to_global(at) - a.to_global(eye)
	p.face(atan2(-look.x, -look.z), atan2(look.y, Vector2(look.x, look.z).length()))
	deed("climbed", stop)


func _down(a: SiteArt) -> void:
	var p := game.player
	p.perch = {}
	p.global_position = a.to_global(Vector3(-1.6, 0.1, -1.4))
	p.velocity = Vector3.ZERO
	game.pass_time(3.0)


## The system runs on while time is skipped: batteries drain, a shelter cools.
func pass_(m: float) -> void:
	super(m)
	world.go_on(m)


# ---------------------------------------------------------------- the telephone

## Something said on the phone or over the air to those who have to know.
func tell(what: String) -> void:
	if active.is_empty():
		return
	match what:
		"told": active.info.told = true
		"back": active.info.back = true
		"police":
			active.info.police = true
			game.pass_time(12.0)
		"light":
			art().site.rec.light.reported = true
		"light_ok": active.info.light_ok = true
	changed.emit()


# ---------------------------------------------------------------- the end of a job

func fixed() -> bool:
	if active.is_empty() or not active.has("fault") or not RadioFaults.mended(world.net, active.fault):
		return false
	if active.has("where"):
		return true
	var r: Dictionary = world.net.radios[active.target]
	return not r.dead and world.net.differences(active.target).is_empty()


func proved() -> bool:
	if not PROOF.has(active.kind):
		return true
	return PROOF[active.kind][1].any(func(k: String) -> bool: return after.has(k))


## The site sends, and nothing on its alarm unit is left but the door that is open while somebody is in.
func clean() -> bool:
	var a := art()
	var g: Dictionary = a.site.rec.generator
	return a.site.powered() and a.bypassed == "" and a.site.locked.is_empty() and not g.running and a.site.alarms().filter(func(k: String) -> bool: return k != "door" and k != "temp").is_empty()


func shut() -> bool:
	var r := art().site.rec
	return r.door.armed and not r.door.open and r.door.lock and r.yard.gate and (not art()._nodes.has("gate_l") or art()._nodes.gate_l.rotation.y == 0.0)


func checks() -> Array:
	if active.is_empty() or not active.has("fault"):
		return []
	var ok := fixed()
	var list := [["Fault fixed", ok]]
	if PROOF.has(active.kind):
		list.append([PROOF[active.kind][0], ok and proved()])
	if active.kind == "tower_light":
		list.append(["Light reported out, and working again", ok and active.info.get("light_ok", false)])
	if active.has("where"):
		list.append(["Site on the air, no alarms", ok and clean()])
		list.append(["Site log written", active.info.get("signed", false), true])
		list.append(["Door alarm on, door and gate shut" if art().site.kind != "roof" else "Door alarm on, door shut", ok and shut()])
		list.append(["Dispatch told you're done", ok and active.info.get("back", false)])
	else:
		list.append(["Tried on the air with dispatch", ok and active.info.get("tried", false)])
		list.append(["Tag written" if not world.net.radios[active.target].has("car") else "Work order written", active.info.get("signed", false), true])
	return list


func _craft(notes: Array) -> int:
	var n := 40
	if did("blind") > 0:
		n -= 12
		notes.append([-8, "Changed parts before measuring anything"])
	var waste := did("waste")
	if waste > 0:
		n -= mini(18, waste * 6)
		notes.append([-roundi(mini(18, waste * 6) * 0.625), "%d good part%s replaced for no reason" % [waste, "" if waste == 1 else "s"]])
	if not active.info.get("signed", false):
		n -= 12
		notes.append([-8, "Left no notes for the next technician"])
	return n


func close(said: String) -> Dictionary:
	var r := super(said)
	world.net.refresh()
	return r


# ---------------------------------------------------------------- the field guide

const GUIDE := [
	["Stuck?", """Press {coach} on any job and you'll be walked through it: what to do next, why, and a ring around the spot. Press {coach} again to go it alone."""],
	["The system", """Five sites send every call at the same moment on the same channel, so a radio hears whichever is best. One channel, the control channel, only hands out the other five: you press the key, the radio asks, and three short beeps say you have one.
- WIDE AREA: everything's fine.
- SITE TRUNKING: this site has lost its link to the others. Radios near it reach only each other.
- FAILSOFT: its controller is dead. Every group sits on a fixed channel, and strangers end up sharing.
- NO SYSTEM: the radio finds no control channel it knows.
Four plain repeaters serve the works crews, the parks, the water department and the schools. A radio has to send the right tone, or the repeater ignores it."""],
	["At a site", """1. Call dispatch before you open the door: the alarm goes to them. Phone is on the tablet.
2. Open up, turn the door alarm off at its keypad, and read the alarm unit in the first rack.
3. Measure before you change anything. {meter} is the meter, {keys} is the test set.
4. Take one channel out to work on one drawer. Turn the whole site off only for work on the antennas, and only when dispatch knows.
5. Fix it, and measure again at the same spot.
6. Write the site log. Door alarm on, door shut, gate shut. Tell dispatch you're done."""],
	["What the numbers mean", """- Wattmeter: about 37 W up on each channel, and under 1 W back. A quarter coming back is water or a crushed cable.
- Distance to fault: a spike shows how far up the problem is. The top of the line is near 53 m.
- Receivers: -118 dBm is good. Every 6 dB you lose cuts the range in half.
- Direct current: 54.0 V with the rectifiers working. Under 50 means it's running on batteries.
- A battery block: 13 V. One at 10 V drags down the string, and you replace the whole string.
- Light in the fiber: -8 to -20 dBm. A dish: -42 dBm when it's aimed.
- Ground: under 5 ohms."""],
	["Up the tower", """The antennas send 500 watts. Nobody climbs past them while they do: turn the site off at its breaker first. Take the part with you; it's a long way back for a clamp. {down} brings you down.
Aiming a dish: loosen the bolts, swing it a little at a time and watch the level. There's a small false peak on each side of the true one. Go past it."""],
	["Radios on the bench", """The laptop reads what's in the radio and marks anything that doesn't match the standard file. Fix it, write it back, and leave the cable alone until the bar is full: a radio that gets cut off in the middle of a write is dead until you recover it.
Then try it on the air. Dispatch answers with the crew's name. If the job is an emergency button, tell them first."""],
	["Radios in vehicles", """The set hangs on a shelf at the back. Power coming back tells you there's a problem between the set and the antenna. Put a load on the mount in place of the antenna, by metering at the mount: if the power still comes back, it is the cable. If not, it is the antenna or its mount."""],
]
