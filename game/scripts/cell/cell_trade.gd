class_name CellTrade
extends Crew
## The cell technician's work: the phone carrier's towers and small cells. A job breaks one thing at one site,
## and everything seen, measured and shown on every phone near it follows from that.

## kind: [title, what the desk says, minutes, pay, level, the cause as the report puts it]
const KINDS := {
	"small_breaker": ["Small cell dead", ["One of the street light cells dropped off. The shops around it are calling in.", "A small cell stopped answering at lunch time."], 35, 140, 0, "Tripped breaker in the box"],
	"small_modem": ["Small cell keeps restarting", ["This small cell comes up, drops, and comes up again. Forty times since midnight."], 35, 190, 0, "Failed modem"],
	"breaker": ["Sector down", ["One sector isn't answering. People on that side have one bar, or none.", "RADIO DOES NOT ANSWER, one sector. The other two are fine."], 60, 300, 0, "Tripped sector breaker"],
	"filter": ["Hot cabinet", ["CABINET OVER TEMPERATURE. It has been creeping up for weeks."], 60, 280, 0, "Clogged air filter"],
	"fan": ["Hot cabinet", ["CABINET OVER TEMPERATURE, and it came on all at once."], 60, 320, 0, "Failed fan tray"],
	"gen_fuel": ["Generator failed its test", ["GENERATOR FAILED TO START. It was test day.", "The generator cranked for its test and never caught."], 60, 340, 0, "Fuel valve left shut"],
	"gen_battery": ["Generator failed its test", ["GENERATOR FAILED TO START. It didn't even turn over."], 60, 360, 1, "Dead starting battery"],
	"audit": ["Planned site visit", ["This site is due for its yearly visit. Take the readings and keep your eyes open while you're there."], 75, 420, 1, "Planned visit"],
	"rectifier": ["Site running on batteries", ["BATTERY VOLTAGE LOW and falling, and the street power is on.", "RECTIFIER FAIL. It has an hour or two before it goes dark."], 60, 460, 1, "Failed rectifiers"],
	"battery": ["Battery string fault", ["BATTERY STRING FAULT. If the street power goes tonight, so does the site."], 60, 480, 1, "Dead battery block"],
	"gps": ["Site lost its timing", ["NO SATELLITES at this site. It's drifting, and soon its neighbors won't take calls from it."], 60, 380, 1, "Failed clock antenna"],
	"fibre_dirty": ["Whole site down", ["LIGHT TOO LOW on the fiber, and it took the whole site with it. Somebody was in the cabinet yesterday."], 60, 440, 1, "Dirty fiber connector"],
	"fibre_cut": ["Whole site down", ["NO LIGHT. The whole site is down, and our phones are ringing.", "The site went dark all at once. Somebody was digging by the fence."], 60, 620, 2, "Cut fiber"],
	"vswr": ["Sector weak when it's wet", ["HIGH VSWR on one sector. It's worst after rain."], 80, 780, 2, "Water in a jumper"],
	"pim": ["Sector deaf when it's busy", ["UPLINK NOISE on one sector whenever it's busy. Calls drop, but the bars look fine."], 80, 820, 2, "Corroded, loose connector"],
	"radio": ["Sector down", ["One sector isn't answering, and restarting it from here does nothing."], 80, 980, 3, "Failed radio head"],
	"tilt": ["Coverage in the wrong places", ["COVERAGE OFF PLAN since the storm. One neighborhood has nothing and the woods have five bars."], 80, 860, 3, "Antenna moved by the storm"],
}
const GROUPS := [["small_breaker", "small_modem"], ["breaker", "radio", "vswr", "pim", "tilt"], ["filter", "fan"], ["gen_fuel", "gen_battery"], ["rectifier", "battery"], ["fibre_dirty", "fibre_cut", "gps"], ["audit"]]
## What has to be measured after the repair: [words on the card, the probe, the part it is on]. %s is the sector.
const PROOF := {
	"small_breaker": ["Small cell measured again", "sc_out", "sc_modem"], "small_modem": ["Small cell measured again", "sc_out", "sc_modem"],
	"breaker": ["Breaker measured again", "breaker_%s", "breaker_%s"], "filter": ["Air measured again", "fan", "fan"], "fan": ["Air measured again", "fan", "fan"],
	"gen_fuel": ["Generator run, 240 V measured", "generator", "generator"], "gen_battery": ["Generator run, 240 V measured", "generator", "generator"],
	"rectifier": ["48 V measured again", "dc", "dc"], "battery": ["The new string measured", "block23", "block23"], "gps": ["Clock antenna measured again", "gps", "gps"],
	"fibre_dirty": ["Light measured again", "light", "panel"], "fibre_cut": ["Light measured again", "light", "panel"],
	"vswr": ["VSWR measured again", "vswr_%s", "jumper_%s"], "pim": ["PIM tested again", "pim_%s", "conn_%s"], "radio": ["New head seen sending on the laptop", "laptop", "baseband"], "tilt": ["Heading and tilt measured again", "aim_%s", "mount_%s"],
}
## The parts each fault is in. Anything else that is changed was good.
const BAD := {
	"small_modem": ["sc_modem"], "filter": ["filter"], "fan": ["fan"], "gen_battery": ["gen_battery"], "rectifier": ["rect2", "rect3"], "battery": ["block21", "block22", "block23", "block24"], "gps": ["gps"],
	"fibre_dirty": ["panel"], "fibre_cut": ["fibre"], "vswr": ["jumper_%s"], "pim": ["conn_%s"], "radio": ["radio_%s"], "audit": ["rf_sign"],
}
const ALOFT := ["radio", "vswr", "pim", "tilt"]
## The readings of a planned visit: probe -> what it is called.
const ROUND := {"dc": "48 V", "block11": "string 1", "block21": "string 2", "light": "light", "fan": "air", "gps": "clock antenna", "gen_battery": "starting battery"}

var world := CellWorld.new()
var seen := {}                      # what was measured before the repair, and after: probe -> reading
var after := {}
var _lens: Usable


func _init() -> void:
	id = "cell"
	title = "Cell technician"
	icon = "cell"
	group = "Utilities"
	company = CellWorld.CARRIER
	blurb = "Towers, small cells, fiber and batteries: the bars on every phone in the city."
	pitch = "You keep the phone network of %s on the air. Eight big sites and two dozen small cells on street lights, each with radios, fiber, batteries and a story. When one goes down, the bars go with it, on your own phone too. Tell the network desk, read the site on the laptop, lock the sector, wear your harness and your RF monitor, climb, fix it, and prove it with a reading." % CellWorld.CARRIER
	home = "cell"
	levels = ["Trainee", "Field technician I", "Field technician II", "Tower technician", "Lead technician"]
	parts = CellKit.PARTS
	tools = CellKit.TOOLS
	vehicle = "van"
	works_within = [16.0, 25.0]
	opinion = "What the customers think"
	grant = "From the carrier for next week"
	remembers = "the network desk remembers"
	guide = GUIDE
	pages = CellPages.new()
	helper = CellCoach.new()


func _wire() -> void:
	game.add_child(world)
	world.setup(game)
	_lens = Usable.new()
	_lens.collision_layer = 0
	add_child(_lens)
	for k: String in world.sites:
		var a: CellArt = world.sites[k]
		a.allow = _allow.bind(k)
		a.asked = _gear_words.bind(k)
		a.worked.connect(_worked)
		a.climb.connect(_ladder)
		(a.uses.log as Usable).act = _sign
	for k: String in world.cells:
		var c: SmallCell = world.cells[k]
		c.allow = _allow.bind(k)
		c.worked.connect(_worked)


func outfit() -> void:
	super()
	world.wake(true)


func kinds() -> Dictionary:
	return KINDS if world.ready_ else {}


func alike(kind: String) -> Array:
	for g: Array in GROUPS:
		if kind in g:
			return g
	return []


func urgent() -> Array:
	return ["fibre_cut", "rectifier", "fibre_dirty"].filter(func(k: String) -> bool: return int(KINDS[k][4]) <= level())


func tabs() -> Array:
	return ["Jobs", "Phone", "Network", "Map", "Guide"] if practice else ["Jobs", "Phone", "Network", "Map", "Parts", "Office", "Guide"]


func marks() -> Array:
	var out := []
	for s in world.net.sites:
		out.append([s.pos, s.title + " cell site", Color("7a4fb0")])
	if base():
		out.append([base().at(14.0, 0.0, 6.0), "Field office", Color("7a4fb0")])
	return out


func card_line(j: Dictionary) -> String:
	return "Network desk: %s" % ("knows you're done" if j.info.get("back", false) else "knows you're working there" if j.info.get("told", false) else "hasn't been told")


func hints() -> Array:
	return [[Keys.title("tablet"), game.devices.at_hand()], [Keys.title("torch"), "light"], [Keys.title("crouch"), "crouch"], ["Right mouse", "look closely"]]


# ---------------------------------------------------------------- where the work is

func _find_place(j: Dictionary) -> void:
	var all: Array = world.cells.keys() if j.kind.begins_with("small") else world.sites.keys()
	if j.kind == "fibre_cut":
		all = all.filter(func(k: String) -> bool: return not world.sites[k]._bare())
	if GameState.args.has("site") and GameState.args.site in all:
		all = [GameState.args.site]
	if all.is_empty():
		return
	j.where = all[_rng.randi() % all.size()]
	j.sector = CellSite.SECTORS[_rng.randi() % 3]
	j.spot = world.title(j.where)


func spot(j: Dictionary) -> Dictionary:
	return {"name": j.spot, "at": world.entrance(j.where)} if j.has("where") else {"name": "", "at": Vector3.ZERO}


func go_to(j: Dictionary) -> void:
	await game._travel(j.spot, world.entrance(j.where), true, world.parking.bind(j.where))


## The site of the job in hand, or null when it is a small cell.
func art() -> CellArt:
	return world.sites.get(active.get("where", ""))


func small() -> SmallCell:
	return world.cells.get(active.get("where", ""))


func _set_the_scene() -> void:
	seen = {}
	after = {}
	var a := art()
	if a == null:
		small().rec["breaker" if active.kind == "small_breaker" else "modem"] = false
		small().refresh()
		return
	var r := a.site.rec
	var s: Dictionary = r.sectors[active.sector]
	match active.kind:
		"breaker": s.breaker = false
		"radio": s.radio = false
		"vswr":
			s.rl = 6.0
			s.state = "wet"
		"pim":
			s.clean = false
			s.tight = false
		"tilt":
			s.swing = 28.0
			s.tilt = 4.9
		"filter":
			r.air.filter = 0.95
			r.air.temp = 63.0
		"fan":
			r.air.fan = false
			r.air.temp = 64.0
		"gen_fuel":
			r.generator.valve = false
			r.generator.failed = true
		"gen_battery":
			r.generator.battery = 7.9
			r.generator.failed = true
		"rectifier":
			r.power.rectifiers["2"].ok = false
			r.power.rectifiers["3"].ok = false
			r.power.charge = 0.7
		"battery": r.power.strings["2"].volts[2] = 10.4
		"gps":
			r.clock.sats = 0
			r.clock.ma = 0.0
		"fibre_dirty": r.link.dirt = 13.5
		"fibre_cut": r.link.break_m = 12.0
		"audit": r.yard.sign = false
	a.site.tick(1.0)
	a.refresh()


func _clear_the_scene() -> void:
	if not game.player.perch.is_empty() and game.player.perch.has("lower"):
		game.player.perch.lower.call()
	if art():
		art().restore()
	else:
		small().restore()
	Party.works.put_back("cell")


## What was measured so far goes along: it is what the work is proved with.
func pack_job() -> Dictionary:
	return _as_it_stands().merged({"seen": seen, "after": after})


func unpack_job(d: Dictionary) -> bool:
	seen = d.seen.duplicate()
	after = d.after.duplicate()
	return super(d)


func shared() -> Array:
	return world.shared("cell")


# ---------------------------------------------------------------- hands, laptop, meters

func through(u: Usable) -> Usable:
	if not u.info.has("radio") or Kit.tool == "hands":
		return u
	var of: Node = u.info.of
	if not (of is CellArt or of is SmallCell):
		return u
	_lens.label = u.label
	_lens.info = u.info
	_lens.part = u.part
	_lens.act = Callable()
	_lens.hint = ""
	if Kit.tool == "meter":
		var says: String = of.read(u.probe) if u.probe != "" else ""
		game.player.reading = says
		if says != "":
			_saw(u.probe, says)
	elif u.part == "baseband":
		_lens.act = (pages as CellPages).laptop.bind(of)
		_lens.hint = "Plug the laptop in"
	return _lens


func _saw(what: String, says: String) -> void:
	if active.is_empty():
		return
	# A generator that was seen to work has passed, and reads 0 V again once it is stopped.
	if (not fixed() or active.kind == "audit") and (what != "generator" or seen.get(what, "") != "240 V"):
		seen[what] = says
	if fixed() and (what != "generator" or says == "240 V"):
		after[what] = says


## The laptop has been read. A new head proves itself only when its sector sends.
func looked(a: CellArt) -> void:
	if a != art():
		return
	if not fixed() or a.cell.sending(active.sector):
		_saw("laptop", "read")


func lock(a: CellArt, k: String) -> void:
	var s: Dictionary = a.site.rec.sectors[k]
	if not s.locked and not _knows(a.site.id):
		blame(12, "Took a sector off the air without telling anyone")
	s.locked = not s.locked
	deed("did", ["sector_" + k, "lock" if s.locked else "unlock"])
	a.refresh()
	(pages as CellPages).laptop(a)


func _knows(where: String) -> bool:
	return not active.is_empty() and active.where == where and active.info.get("told", false)


## What there is still to put on at the foot of the ladder.
func _gear_words(where: String) -> String:
	if active.is_empty() or active.where != where:
		return ""
	return "Put on the harness, with two lanyards" if not active.info.get("harness", false) else "Clip on the RF monitor" if not active.info.get("monitor", false) else ""


## Why the hands may not do this now, or "". A new part comes out of the bag here.
func _allow(part: String, action: String, where: String) -> String:
	var here: bool = not active.is_empty() and active.where == where
	var k := part.right(1)
	match action:
		"gear":
			if here:
				var what := "monitor" if active.info.get("harness", false) else "harness"
				active.info[what] = true
				GameState.toast.emit("Harness on, buckles checked. Two lanyards." if what == "harness" else "RF monitor on your chest, and it's quiet.", "info")
			return ""
		"climb":
			if not here:
				return "There is no work for you up there."
			if not active.info.get("harness", false):
				return "Nobody climbs without a harness. Put yours on first."
		"turn":
			if part.begins_with("breaker") and world.sites[where].cell.sending(k) and not _knows(where):
				blame(12, "Took a sector off the air without telling anyone")
		"replace":
			if part.begins_with("radio") and not world.sites[where].site.rec.sectors[k].locked:
				return "It would start sending in your hands. Lock the sector first."
			if part.begins_with("jumper") and world.sites[where].cell.sending(k):
				return "It has power on it. Lock the sector first."
			if part == "sc_modem" and not world.cells[where].rec.breaker:
				return "Push the breaker in first, or you won't know if it works."
		"clean":
			if part == "panel" and float(world.sites[where].site.rec.link.dirt) <= 0.5:
				return ""
			if part.begins_with("conn") and world.sites[where].site.rec.sectors[k].tight:
				return "The nut is holding it together. Back that off first."
		"splice":
			if float(world.sites[where].site.rec.link.break_m) <= 0.0:
				return ""
	var need := CellKit.needs(part, action)
	if need == "" or action == "sign" and world.sites[where].site.rec.yard.sign:
		return ""
	if Kit.draw(need).is_empty():
		var n := Kit.low(need)
		return "You need %s from the van." % (("an " if n.left(1) in ["a", "e", "i", "o", "u"] else "a ") + n)
	if here:
		if seen.is_empty() and active.kind != "audit":
			deed("blind")
		if part not in BAD.get(active.kind, []).map(_with_sector) or fixed() and active.kind != "audit":
			deed("waste", part)
		game.pass_time(4.0)
	return ""


func _with_sector(s: String) -> String:
	return s % active.sector if "%s" in s else s


func _worked(part: String, action: String, text: String) -> void:
	if text != "":
		GameState.toast.emit(text, "warn" if text.begins_with("You need") or " first" in text or text.begins_with("Nobody") or text.begins_with("There is no") else "info")
	deed("did", [part, action])


func _sign() -> void:
	if active.is_empty():
		return
	if not fixed():
		GameState.toast.emit("There is nothing to write yet.", "info")
		return
	active.info.signed = true
	GameState.toast.emit("The site log is written up.", "good")


# ---------------------------------------------------------------- up the tower

func _ladder(a: SiteArt) -> void:
	game.windows.show_("ladder")
	var v := game.windows._panel("Which sector?", 560, 0)
	v.add_child(game.windows._words("Two lanyards, and always keep one clipped on.", 18, UI.MUTED))
	for k: String in CellSite.SECTORS:
		var stop := "sector_" + k
		var b := game.windows._button("Sector %s, %d ft up" % [k.to_upper(), roundi(float(a.stops[stop].y) * 3.281)], func() -> void:
			game.windows.close()
			climb_to(a, stop))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.set_meta("id", stop)
		v.add_child(b)


## Up beside a sector's antenna. The RF monitor says no while that sector sends; without one, nobody does.
func climb_to(a: CellArt, stop: String) -> bool:
	var k := stop.right(1)
	if not active.info.get("monitor", false):
		blame(12, "Climbed without an RF monitor")
		if a.cell.sending(k):
			blame(16, "Stood in front of a live antenna")
	elif a.cell.sending(k):
		game.pass_time(4.0)
		GameState.toast.emit("Halfway up, your RF monitor screams: sector %s is sending. You climb back down. Lock it first." % k.to_upper(), "danger")
		return false
	game.pass_time(3.0 + float(a.stops[stop].y) / 12.0)
	var eye: Vector3 = a.eyes[k]
	var at: Vector3 = a.uses["jumper_" + k].global_position + Vector3(0, 0.45, 0)
	var p := game.player
	p.perch = {"at": a.to_global(eye - Vector3(0, Player.EYE, 0)), "site": null, "stop": stop, "lower": _down.bind(a)}
	p.global_position = p.perch.at
	p.velocity = Vector3.ZERO
	var look := at - a.to_global(eye)
	p.face(atan2(-look.x, -look.z), atan2(look.y, Vector2(look.x, look.z).length()))
	deed("climbed", stop)
	return true


func _down(a: CellArt) -> void:
	var p := game.player
	p.perch = {}
	var u: Usable = a.uses.ladder
	var foot := u.global_position + a.global_basis * Vector3(0.1, 0, 1.0 if a.site.kind == "lattice" else -1.4)
	foot.y = game.main.world.ground(foot, a.site.pos.y - 0.5, a.site.pos.y + 2.0) + 0.05 if a.site.kind != "roof" else a.site.pos.y + 0.6
	p.global_position = foot
	p.velocity = Vector3.ZERO
	game.pass_time(3.0)


## The network runs on while time is skipped: batteries drain, a cabinet cools.
func pass_(m: float) -> void:
	super(m)
	world.go_on(m)


func tell(what: String) -> void:
	if active.is_empty():
		return
	active.info[what] = true
	changed.emit()


# ---------------------------------------------------------------- the end of a job

func fixed() -> bool:
	if active.is_empty():
		return false
	if art() == null:
		return small().rec.breaker and small().rec.modem
	var c := art().cell
	var r := c.rec
	var s: Dictionary = r.sectors[active.sector]
	match active.kind:
		"breaker": return s.breaker
		"radio": return s.radio
		"vswr": return float(s.rl) > 15.0
		"pim": return s.clean and s.tight
		"tilt": return s.bolts and not c.off_plan(active.sector)
		"filter", "fan": return c.cool()
		"gen_fuel", "gen_battery": return c.can_start()
		"rectifier": return r.power.rectifiers["2"].ok and r.power.rectifiers["3"].ok
		"battery": return (r.power.strings["2"].volts as Array).min() > 12.0
		"gps": return int(r.clock.sats) > 3
		"fibre_dirty", "fibre_cut": return c.link_level() > -18.0
		"audit": return r.yard.sign and rounds_left().is_empty() and seen.has("generator") and str(seen.generator) == "240 V"
	return false


## The readings a planned visit still wants.
func rounds_left() -> Array:
	return ROUND.keys().filter(func(k: String) -> bool: return not seen.has(k) and not (k.begins_with("block") and seen.keys().any(func(q: String) -> bool: return q.begins_with(k.left(6)))))


func proved() -> bool:
	return not PROOF.has(active.kind) or after.has(_with_sector(PROOF[active.kind][1]))


## Everything there carries calls, and nothing is left on but what cools down by itself.
func clean() -> bool:
	if art() == null:
		return fixed()
	var c := art().cell
	return CellSite.SECTORS.all(func(k: String) -> bool: return c.sending(k)) and not c.rec.generator.running and c.alarms().filter(func(k: String) -> bool: return k != "temp" and k != "dc").is_empty()


func shut() -> bool:
	return art().shut() if art() else not small().open


func checks() -> Array:
	if active.is_empty():
		return []
	var ok := fixed()
	var list := []
	if active.kind == "audit":
		var n := ROUND.size() - rounds_left().size()
		list.append(["Readings taken: %d of %d" % [n, ROUND.size()], n == ROUND.size()])
		list.append(["Generator run, 240 V measured", str(seen.get("generator", "")) == "240 V"])
		list.append(["Every warning sign in its place", art().site.rec.yard.sign])
	else:
		list.append(["Fault fixed", ok])
		list.append([PROOF[active.kind][0], ok and proved()])
	if art():
		list.append(["All three sectors sending, no alarms", ok and clean()])
		list.append(["Site log written", active.info.get("signed", false), true])
	list.append([("Cabinets shut" if art()._bare() else "Cabinets and gate shut") if art() else "Box shut", ok and shut()])
	list.append(["Network desk told you're done", ok and active.info.get("back", false)])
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
	if art() and not active.info.get("signed", false):
		n -= 12
		notes.append([-8, "Left no notes for the next technician"])
	return n


# ---------------------------------------------------------------- the field guide

const GUIDE := [
	["Stuck?", """Press {coach} on any job and you'll be walked through it: what to do next, why, and a ring around the spot. Press {coach} again to go it alone."""],
	["The network", """Each big site has three sectors, A, B and C, and each points a different way. A sector is an antenna, a radio head behind it and a jumper between them. Everything in the cabinets below keeps those alive.
Small cells on street lights fill in the busy streets. They reach about a block or two.
Watch the bars on your own phone near a site that's down: that's what the customers are getting."""],
	["At a site", """1. Tell the network desk before you touch anything. Phone is on the tablet.
2. {keys} is the laptop. Plug it into the baseband, in the radio cabinet, and read the alarms.
3. {meter} is for the meters. Measure before you change anything.
4. Fix it, and measure again at the same spot.
5. Unlock what you locked. Write the log. Shut the cabinets and the gate. Tell the desk."""],
	["In front of antennas", """An antenna at arm's length can burn you, and you won't feel it at first. So:
- Lock the sector on the laptop. A locked sector sends nothing.
- At the foot of the ladder hold {work}: once for the harness, once for the RF monitor.
- Two lanyards, one always clipped on, up, down and while you work.
- If the monitor goes off, climb down and find out why.
{down} brings you down."""],
	["What the numbers mean", """- VSWR: 1.2 is a good jumper. Over 1.5 something is wrong. 3.0 is water.
- PIM: rust or a loose joint mixes strong signals into noise. Under -97 dBm is good.
- Tighten connectors to 8 newton meters with a torque wrench, not by feel.
- Light in the fiber: -8 dBm is good. Under -18 the site drops off.
- 54.0 V with the rectifiers working. Under 50 means the site is running on batteries.
- A battery block: 13.5 V. One at 10 V means a new string.
- The clock antenna draws 40 mA. Nothing means water in it."""],
	["Fiber", """Never plug in a connector you haven't inspected. One speck on glass thinner than a hair blocks most of the light. The meter has a scope: it tells you if the glass is clean, dirty or cut.
Never look into a fiber."""],
	["After a storm", """An antenna turned by the wind still sends, just to the wrong place. Loosen the bolts, swing it a little at a time, watch the heading and the tilt, stop at the plan, tighten."""],
]
