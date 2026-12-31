class_name ParkingTrade
extends Crew
## Parking enforcement: a walk or a slow drive along the curbs, a reader for plates, a mark on a tire, and a ticket for whoever
## has earned one. Being fair is half the job: a car that is right by a minute is right, and so is one whose sign nobody can
## read. The signs come from the map (CurbRules), the cars from CurbDeal, and CurbStreet shows them.
##
## Street sweeping goes together with it: on cleaning day the officer goes ahead of the broom. When sweeping is called off
## for rain or snow, no car is in its way, so nobody gets a ticket for the cleaning sign that day. Every other rule stays.

const KINDS := {
	"hydrant": ["Car at a hydrant", ["There's a car right on top of the hydrant outside my building. What if there's a fire?", "Somebody parked at the hydrant again. The fire crew couldn't get a hose on it if they had to."], 14, 150, 0, "Car at a hydrant"],
	"driveway": ["Blocked driveway", ["There's a car across my driveway and I have to get to work.", "I can't get out of my own driveway. Can you do something about that car?"], 14, 150, 0, "Blocked driveway"],
	"meters": ["Walk the meters", ["Take the meters on this block. Tickets for whoever hasn't paid, and nobody else.", "The meters on this side haven't been checked all day. Go see who's paid."], 20, 210, 0, "Meters checked"],
	"bus": ["Car in a bus stop", ["The bus can't pull in. People are getting off in the middle of the street.", "There's a car in the bus stop. The driver has to let a man with a cane off in traffic."], 14, 160, 0, "Car in a bus stop"],
	"limit": ["Time limit, second round", ["The morning shift marked the tires on this block. Their time is up now. See who's still there.", "Somebody chalked this street before their break. Go around again and finish it."], 20, 230, 1, "Time limit checked"],
	"clean": ["Ahead of the sweeper", ["The sweeper is coming down this street. Ticket whatever is still on the cleaning side.", "It's street cleaning day here. Stay ahead of the sweeper, because it can't sweep under a parked car."], 20, 250, 1, "Cleaning side checked"],
	"double": ["Double parked", ["Somebody left their car in the traffic lane and walked off. Nobody can get by.", "A car is double parked and I'm boxed in behind it."], 14, 170, 1, "Double parked car"],
	"marks": ["Time limit, both rounds", ["Mark the tires on this block, do something else, and come back when their time is up.", "Shop owners say the same cars sit here all day. Mark them, and look again when the time has run out."], 100, 320, 2, "Time limit checked"],
	"access": ["Accessible spaces", ["People without placards keep taking the accessible spaces here. Have a look.", "I need that space for my wheelchair van, and there's always somebody in it who shouldn't be."], 20, 240, 2, "Accessible spaces checked"],
	"round": ["Downtown round", ["Walk the whole block and look at everything: meters, curbs, corners, hydrants.", "A full round, please. If it's parked wrong, I want a ticket on it."], 28, 330, 3, "Downtown round"],
}
## The other forms of the first of them: see Forms.
const FORMS := {
	"hydrant": {"driver": ["Car waiting at a hydrant", ["Somebody is sitting in a car at the hydrant with the engine running. They've been there for ten minutes.", "There's a car at the hydrant with its flashers on. I think there's somebody in it."], -2, -20]},
	"driveway": {"stolen": ["Strange car across a driveway", ["There's a car across my driveway, and nobody on the block knows whose it is. It was there when I got up.", "Somebody dumped a car in front of my garage last night. The window is broken."], -2, 10]},
	"bus": {"van": ["Van unloading in a bus stop", ["There's a delivery van in the bus stop, with its doors open. The bus can't get in.", "The delivery guy says he'll only be a minute. That was two buses ago."], 0, 10]},
	"meters": {"broken": ["Walk the meters, some broken", ["Somebody says the meters on this block eat their money. Check who's paid, and check the meters too.", "We're getting complaints about dead meters here. Find out which ones, and be fair about it."], 2, 20]},
}
const PRACTICE := {"hydrant": 600.0, "driveway": 600.0, "bus": 600.0, "double": 600.0, "access": 620.0, "meters": 620.0, "limit": 660.0, "marks": 620.0, "clean": 600.0, "round": 620.0}
const COLORS := ["silver", "white", "gray", "black", "black", "black", "charcoal", "charcoal", "gray", "silver", "silver", "red", "red", "blue", "blue", "green", "tan", "brown"]
const LENS := 24.0                   # metres from which a sign can be read in a picture
const SCAN := 4.6                    # and from which the enforcement car reads a plate as it drives by
const SCAN_PACE := 9.0
const BROOM := 0.45                  # metres a second: how fast the sweeper comes down the street
const HEAD := 9.0                    # minutes the officer has before it comes
const CAR := "res://scripts/parking/parking_car.gd"
const SWEEP := "res://scripts/sweep/sweep_days.gd"

var warden := CurbWarden.new()       # who does this work when no player does
var street := CurbStreet.new()
var rules: CurbRules
var written := 0                     # tickets since the first day
var fair := 0                        # and those that were right
var chosen := ""                     # the car whose plate was read last
var _beat := {}                      # what was last shown of the block
var _tows := {}                      # id of a car -> the call for a tow truck
var _key := ""                       # under which name the block is shown
var _signs: Array[Usable] = []       # the signs of the block, to read
var _had := {}                       # kind -> the form it had last
var _off := ""                       # why nobody sweeps, as the officer last heard it


func _init() -> void:
	id = "parking"
	title = "Parking enforcement"
	icon = "parking"
	group = "Streets and signals"
	company = "City Parking Enforcement"
	blurb = "Meters, time limits, blocked hydrants, and a clear curb for the sweeper."
	pitch = "Walk your blocks, read the signs and the plates, and write a ticket for whoever has earned one. Mark tires and come back when the time is up. Get cars away from hydrants, bus stops and driveways, and stay ahead of the street sweeper. A ticket on the wrong car costs you more than a missed one."
	home = "dpw"
	levels = ["Trainee officer", "Parking officer", "Senior officer", "Beat leader", "Parking supervisor"]
	parts = {}
	tools = ["Hands", "Keys", "Reader"]
	vehicle = "enforcement car"
	opinion = "How fair people think you are"
	guide = ParkingCoach.GUIDE
	helper = ParkingCoach.new()
	pages = ParkingPages.new()


func _wire() -> void:
	rules = CurbRules.of(str(game.main.map.dir))
	street.game = game
	street.name = "Curbs"
	add_child(street)
	street.bodied.connect(_dress)
	warden.setup(game, street)
	warden.name = "Warden"
	add_child(warden)
	GameState.deed.connect(func(what: String, _s: Variant, info: Variant) -> void:
		if not mine() or active.is_empty():
			return
		if what == "bump":
			blame(5, "Hit something with the car")
		elif what == "photo" and info is Transform3D:
			for c in present():
				if _in_view(info, _middle(c), 14.0):
					picture(c, info))


func kinds() -> Dictionary:
	return KINDS


func forms() -> Dictionary:
	return FORMS


func form() -> String:
	return Forms.of(active, FORMS)


func alike(_kind: String) -> Array:
	return []


func tabs() -> Array:
	return ["Jobs", "Reader", "Map", "Guide"] if practice else ["Jobs", "Reader", "Map", "Office", "Guide"]


func outfit() -> void:
	# The small car with the plate cameras, where the game has it.
	if not ResourceLoader.exists(CAR):
		super()
		return
	var old := game.truck
	var car: Truck = load(CAR).make()
	car.traffic = game.main.traffic
	car.world = game.main.world
	game.add_child(car)
	car.global_transform = old.global_transform
	car._basis_y = old.global_rotation.y
	game.truck = car
	GameState.truck = car
	old.set_cones(false)
	old.queue_free()


func berth() -> Array:
	var b := base()
	return [b.at(37.5, 0.0, 12.0), Vector3.RIGHT] if b else []


func marks() -> Array:
	return [[base().at(27.0, 0.0, 32.0), "Public Works Yard", Color("3a7a4a")]] if base() else []


# ---------------------------------------------------------------- the time, and whether anybody sweeps

## Minutes since the first Monday, as the officer's watch has them. With others in the city the clock is everybody's, so
## what the officer waited for is added here.
func time() -> float:
	return day() * 1440.0 + game.signals.clock / 60.0 + float(active.get("info", {}).get("skip", 0.0))


static func clock(t: float) -> String:
	return Hud.clock(fposmod(t, 1440.0) * 60.0)


static func span(m: float) -> String:
	var n := maxi(0, int(m))
	return "%d minute%s" % [n, "" if n == 1 else "s"] if n < 60 else "%d hour%s%s" % [n / 60, "" if n < 120 else "s", " %d minutes" % (n % 60) if n % 60 else ""]


## Why nobody sweeps right now: "rain", "storm" or "snow". "" when sweeping goes on. The sweeping crew's own word counts,
## where the game has one.
static func off(g: Game) -> String:
	if ResourceLoader.exists(SWEEP):
		return load(SWEEP).off(g)
	var sky: SkyDome = g.main.sky
	if g.winter.on and (sky.snowing > 0.0 or g.winter.sleet > 0.0 or g.winter.whole > 0.05):
		return "snow"
	return "storm" if sky.weather == SkyDome.STORM else ("rain" if sky.weather == SkyDome.RAIN else "")


## The line at the head of the board.
static func sweeping(g: Game) -> String:
	return {"": "Street sweeping is on today.", "rain": "It's raining, so street sweeping is off. No tickets for the cleaning signs until it's back on.", "storm": "It's pouring, so street sweeping is off. No tickets for the cleaning signs until it's back on.",
		"snow": "There's snow on the ground, so street sweeping is off. No tickets for the cleaning signs today."}[off(g)]


## Lets time go by.
func wait(m: float) -> void:
	if m <= 0.0:
		return
	if Party.on:
		active.info.skip = float(active.info.get("skip", 0.0)) + m
	game.pass_time(m)
	_show()


# ---------------------------------------------------------------- finding work

func _find_place(j: Dictionary) -> void:
	if rules == null or rules.curbs.is_empty():
		return
	Forms.deal(j, FORMS, _rng, _had)
	if j.kind == "clean" and off(game) != "":
		return
	var t := time()
	var deal := CurbDeal.make(game.main.world, _rng)
	var l := deal.places(j.kind, t)
	if l.is_empty() and practice:
		# Practice is at an hour that suits the job.
		t = day() * 1440.0 + float(PRACTICE[j.kind])
		l = deal.places(j.kind, t)
	if l.is_empty():
		return
	var from: Vector3 = base().at(27.0, 0.0, 30.0) if base() else Vector3.ZERO
	var near := l.filter(func(k: Vector2i) -> bool: return _mid(k).distance_to(from) < 3200.0)
	if near.size() > 3:
		l = near
	if j.kind == "clean" and ResourceLoader.exists(SWEEP):
		# Where a sweeper has the street on its sheet, that is where the officer is wanted.
		var on_sheet: Array = load(SWEEP).on_route(game)
		var both := l.filter(func(k: Vector2i) -> bool:
			deal.stays = load(SWEEP).left_on_route(game, k)
			return deal.stays != null and deal.worth_it(k))
		var others := l.filter(func(k: Vector2i) -> bool: return k not in on_sheet)
		if not both.is_empty():
			l = both
		elif not others.is_empty():
			l = others
	var k: Vector2i = l[_rng.randi() % l.size()]
	j.edge = k.x
	j.side = k.y
	j.start = t
	j.at = _mid(k)
	j.spot = game.main.world.net.edges[k.x].name


func _mid(k: Vector2i) -> Vector3:
	var e: Dictionary = game.main.world.net.edges[k.x]
	var c := rules.curb(k, float(e.len) / 2.0)
	return CurbRules.at(e, k, float(e.len) / 2.0, c.x - 2.0, c.y)


func _set_the_scene() -> void:
	street.drop(CurbWarden.KEY)
	var k := Vector2i(int(active.edge), int(active.side))
	active.info = {"skip": 0.0, "read": {}, "pics": {}, "looked": {}, "signs": [], "tickets": {}, "print": {}, "towed": {}, "wrong": {}, "reported": [], "clear": false, "off": "", "round": 1, "sweep": 0.0, "swept": {}}
	if practice and absf(time() - float(active.start)) > 20.0:
		if Party.on:
			active.info.skip = float(active.start) - time()
		else:
			now = float(active.start)
			game.signals.set_clock(minute() * 60.0)
	var t := time()
	var deal := CurbDeal.make(game.main.world, _rng)
	if active.kind == "clean" and ResourceLoader.exists(SWEEP):
		deal.stays = load(SWEEP).left_on_route(game, k)
		if deal.stays != null and not deal.worth_it(k):
			deal.stays = null
	deal.sure = form() != ""
	var of := deal.deal(active.kind, k, t, level() > 0 and _rng.randf() < 0.3)
	var i: Dictionary = active.info
	i.cars = deal.cars
	i.bags = deal.hidden
	i.marks = deal.marks
	i.of = of.get("id", "")
	_story(of, t)
	i.sweep = t + HEAD
	if active.kind == "clean":
		# Until the hour on the sign, nobody has to go.
		i.sweep = maxf(t, opens()) + HEAD
		active.limit = int(active.limit) + maxi(0, int((opens() - t) / 2.0))
	chosen = ""
	_tows.clear()
	_off = off(game)
	i.off = _off
	_show()


## What is behind the car of a call, or behind the meters of a block.
func _story(of: Dictionary, t: float) -> void:
	match form():
		"driver": of.sits = true
		"van": of.merge({"sits": true, "busy": true, "load": true, "kind": "van"}, true)
		"stolen": of.stolen = true
		"broken":
			var l: Array = active.info.cars.filter(func(c: Dictionary) -> bool: return c.has("meter") and rules.wrongs(c, t).is_empty())
			for c: Dictionary in l.slice(0, maxi(1, mini(3, l.size() - 1))):
				c.merge({"paid": 0.0, "meter": 0.0, "dead": t - _rng.randf_range(60.0, 300.0)}, true)
				c.erase("phone")


func _clear_the_scene() -> void:
	for c: Dictionary in _tows.values():
		game.tow_service.cancel_car(c)
	_tows.clear()
	street.drop(_key)
	_beat = {}
	chosen = ""
	for n in _signs:
		n.queue_free()
	_signs.clear()


func _whose() -> String:
	return str(Party.me())


## When the cleaning hours on this block's signs begin today, in minutes since the first Monday.
func opens() -> float:
	var b: Dictionary = rules.curbs[Vector2i(int(active.edge), int(active.side))]
	for z: Dictionary in b.zones:
		for r: float in z.regs:
			var q: Dictionary = rules.regs[int(r)]
			if q.kind == "clean" and float(day() % 7) in q.days:
				return day() * 1440.0 + float(q.from)
	return 0.0


# ---------------------------------------------------------------- the cars

func cars() -> Array:
	return active.get("info", {}).get("cars", [])


## Those that stand there now.
func present() -> Array:
	var t := time()
	return cars().filter(func(c: Dictionary) -> bool: return CurbRules.here(c, t))


func car(id_: String) -> Dictionary:
	for c: Dictionary in cars():
		if c.id == id_:
			return c
	return {}


func edge() -> Dictionary:
	return game.main.world.net.edges[int(active.edge)]


func stands(c: Dictionary) -> Transform3D:
	return CurbRules.stands(edge(), c)


func _middle(c: Dictionary) -> Vector3:
	return stands(c).origin + Vector3(0, 0.8, 0)


static func looks(c: Dictionary) -> String:
	return "%s %s" % [COLORS[int(c.paint)], {"suv": "SUV"}.get(c.kind, c.kind)]


## Everything wrong with a car now.
func wrongs(c: Dictionary) -> Array:
	# Whose car was stolen has parked it nowhere, and nobody can pay at a dead meter.
	if c.get("stolen", false):
		return []
	var out := rules.wrongs(c, time(), active.info.bags, off(game) == "")
	if c.has("dead"):
		out.erase("meter")
	return out


## A driver who sits in it, or who is asked to hurry, drives off.
func _drives_off(c: Dictionary) -> void:
	var i: Dictionary = active.info
	for row: Array in _beat.get("cars", []):
		if row[CurbStreet.ID] == c.id:
			street.pull_out(row)
	c.to = time()
	if not i.tickets.has(c.id):
		i.moved = true
		i.wrong.erase(c.id)
	_show()


## Shows the block as it is now, here and to the others.
func _show() -> void:
	if active.is_empty() or not active.info.has("cars"):
		return
	var rows := []
	for c: Dictionary in present():
		var at := stands(c)
		rows.append([c.id, c.kind, int(c.paint), at.origin, at.basis.get_euler().y, (CurbStreet.TICKET if active.info.tickets.has(c.id) else 0) | (CurbStreet.LOADING if c.get("load", false) else 0), c.plate])
	var beat := {"curbs": [Vector2i(int(active.edge), int(active.side))], "cars": rows, "bags": active.info.bags.duplicate()}
	if _key != _whose():
		# A company has been joined or left in the middle of it.
		street.drop(_key)
		_key = _whose()
		_beat = {}
	if beat != _beat:
		_beat = beat
		street.put(_key, beat)
	if _signs.is_empty():
		for z: Dictionary in rules.curbs[beat.curbs[0]].zones:
			for n: float in z.posts:
				_signs.append(_sign(int(n)))


func _sign(n: int) -> Usable:
	var q: Dictionary = rules.posts[n]
	# Only the signs themselves: the pole is in front of a car that wants to be pointed at.
	var u := Usable.make(game.main.world, Vector3(q.p[0], float(q.p[1]) + 2.55, q.p[2]), Vector3(0.55, 1.3, 0.55), "Parking sign", func() -> void: sign_(n),
		func() -> String: return "" if active.is_empty() else ("There's a bag over it. Report it" if n in active.info.bags else "Read it"))
	u.reach = 6.0
	return u


## What can be pointed at on one of the officer's own cars.
func _dress(whose: String, b: StaticBody3D, row: Array) -> void:
	if not mine() or whose != _whose() or active.is_empty():
		return
	var c := car(row[CurbStreet.ID])
	if c.is_empty():
		return
	var long: float = Vehicles.LENGTH[c.kind]
	var name_ := func() -> String: return ("%s, %s" % [looks(c).capitalize(), c.plate]) if active.get("info", {}).get("read", {}).has(c.id) else "Parked %s" % ("SUV" if c.kind == "suv" else c.kind)
	var body := Usable.make(b, Vector3(0, 0.70, 0), Vector3(1.92, 1.30, long + 0.06), name_, func() -> void: read(c), func() -> String: return "" if active.is_empty() else "Read the plate")
	body.second = func() -> void: picture(c, game.player.cam.global_transform)
	body.second_hint = func() -> String: return "" if active.is_empty() else ("Take another picture" if active.info.pics.has(c.id) else "Take a picture")
	body.reach = 3.6
	var glass := Usable.make(b, Vector3(0, 1.22, -long * (0.34 if c.kind == "van" else 0.16)), Vector3(1.96, 0.80, 0.8), func() -> String: return "Windshield", func() -> void: glass_(c), func() -> String: return _glass_says(c))
	glass.reach = 3.0
	var tire := Usable.make(b, Vector3(0, 0.33, -long * 0.31), Vector3(2.02, 0.66, 0.70), "Front tire", func() -> void: tire_(c), func() -> String: return _tire_says(c))
	tire.reach = 3.0


# ---------------------------------------------------------------- what the officer does

## The plate, by hand or from the car's cameras.
func read(c: Dictionary, quiet := false) -> void:
	if active.is_empty():
		return
	var i: Dictionary = active.info
	i.read[c.id] = time()
	# What the car's cameras read on the way does not take the place of the one in hand.
	if not quiet or chosen == "" or i.tickets.has(chosen):
		chosen = c.id
	_note(c)
	if quiet:
		return
	GameState.toast.emit("%s. %s" % [c.plate, record_of(c)], "info")
	changed.emit()


## What the reader knows about a plate.
func record_of(c: Dictionary) -> String:
	var i: Dictionary = active.info
	var said := []
	if i.tickets.has(c.id):
		said.append("Has a ticket")
	if c.get("stolen", false):
		said.append("Reported stolen two days ago. Leave it alone and tell the police")
	if c.has("dead"):
		said.append("The meter here has been out of order since %s" % clock(c.dead))
	if c.has("paid"):
		if float(c.paid) <= 0.0:
			said.append("No payment today")
		elif float(c.paid) < time():
			said.append("Paid until %s. That was %s ago" % [clock(c.paid), span(time() - float(c.paid))])
		else:
			said.append("Paid%s until %s" % [" by phone" if c.get("phone", false) else "", clock(c.paid)])
	if i.marks.has(c.id):
		said.append("Tires marked at %s, %s ago" % [clock(i.marks[c.id][0]), span(time() - float(i.marks[c.id][0]))])
	return ". ".join(said) + "." if said else "Nothing on file."


## What was wrong when the officer looked: that is what a missed ticket is.
func _note(c: Dictionary) -> void:
	var w := wrongs(c).filter(func(q: String) -> bool: return q != "limit" or _overstayed(c))
	if not w.is_empty():
		active.info.wrong[c.id] = w


## Marks a tire, or looks at the mark that is there.
func tire_(c: Dictionary) -> void:
	if active.is_empty():
		return
	var i: Dictionary = active.info
	if not i.marks.has(c.id):
		i.marks[c.id] = [time(), c.tire]
		GameState.toast.emit("Marked at %s." % clock(time()), "good")
	elif i.marks[c.id][1] != c.tire:
		GameState.toast.emit("The mark has turned away from the curb. This car has been driven since, so its time starts over.", "info")
		i.marks[c.id] = [time(), c.tire]
	else:
		var m: Array = i.marks[c.id]
		i.marks[c.id] = [m[0], m[1], time()]
		GameState.toast.emit("The mark is right where it was %s ago. This car hasn't moved." % span(time() - float(m[0])), "info")
		_note(c)
	changed.emit()


func _tire_says(c: Dictionary) -> String:
	return "" if active.is_empty() else ("Look at the mark" if active.info.marks.has(c.id) else "Mark it")


## The windshield: the ticket goes there, and a placard hangs behind it.
func glass_(c: Dictionary) -> void:
	if active.is_empty():
		return
	var i: Dictionary = active.info
	if i.print.get("id", "") == c.id:
		_leave(c)
	elif c.get("sits", false) and i.looked.has(c.id):
		_ask(c)
	elif i.tickets.has(c.id):
		i.tickets.erase(c.id)
		written -= 1
		GameState.toast.emit("You took the ticket back.", "info")
		_show()
		changed.emit()
	else:
		i.looked[c.id] = true
		_note(c)
		if c.get("sits", false) or c.get("stolen", false):
			GameState.toast.emit("The window is broken, and wires hang out under the steering wheel." if c.get("stolen", false) else ("The driver is in the back, stacking boxes." if c.get("busy", false) else "There's somebody at the wheel, on the phone."), "info")
			changed.emit()
			return
		GameState.toast.emit({"ok": "A blue placard hangs from the mirror. It's good until next spring.", "old": "A placard hangs from the mirror, but it ran out last year."}.get(c.get("card", ""), "Goods are stacked behind the seats, and the driver is carrying boxes inside." if c.get("load", false) else "No placard, and nobody inside."), "info")
		changed.emit()


## Asks whoever is with the car to move it. Most do, and that is quicker than a ticket.
func _ask(c: Dictionary) -> void:
	active.info.asked = true
	if c.get("busy", false):
		GameState.toast.emit("\"Two more minutes. I have a whole pallet to get in there.\"", "warn")
	else:
		GameState.toast.emit("\"Oh, I didn't even see the hydrant. Sorry, I'm going.\"", "good")
		_drives_off(c)
	changed.emit()


func _glass_says(c: Dictionary) -> String:
	if active.is_empty():
		return ""
	var i: Dictionary = active.info
	if c.get("sits", false) and i.looked.has(c.id) and i.print.get("id", "") != c.id:
		return "Ask them to move"
	return "Put the ticket under the wiper" if i.print.get("id", "") == c.id else ("Take the ticket back" if i.tickets.has(c.id) else "Look inside")


static func _in_view(from: Transform3D, at: Vector3, most: float) -> bool:
	var to := at - from.origin
	return to.length() < most and to.normalized().dot(-from.basis.z.normalized()) > 0.80


## A picture of a car. The signs behind it that can be read are in it too.
func picture(c: Dictionary, from: Transform3D) -> void:
	if active.is_empty():
		return
	var i: Dictionary = active.info
	var seen: Array = i.pics.get(c.id, {}).get("signs", []).duplicate()
	var k := Vector2i(int(active.edge), int(active.side))
	for z: Dictionary in rules.curbs[k].zones:
		for n: float in z.posts:
			var p: Array = rules.posts[int(n)].p
			if int(n) not in i.bags and int(n) not in seen and _in_view(from, Vector3(p[0], float(p[1]) + 2.6, p[2]), LENS):
				seen.append(int(n))
	i.pics[c.id] = {"t": time(), "signs": seen}
	var post := _post_of(c)
	GameState.toast.emit("Picture taken%s." % (", with the sign in it" if post in seen else ""), "good")
	changed.emit()


## The sign that speaks for where a car stands, or -1.
func _post_of(c: Dictionary) -> int:
	var k := Vector2i(int(c.e), int(c.dir))
	for z: Dictionary in rules.zones(k, c.s):
		return rules.sign_for(k, z, c.s)
	return -1


## The officer has read a sign, or seen that nobody can.
func sign_(n: int) -> void:
	if active.is_empty():
		return
	var i: Dictionary = active.info
	if n in i.bags:
		if n not in i.reported:
			i.reported.append(n)
			GameState.toast.emit("Reported. The sign shop will take the bag off. Until then, nobody here gets a ticket for what that sign says.", "good")
	else:
		var all := rules.beside(Vector2i(int(active.edge), int(active.side)), n).filter(func(q: int) -> bool: return q not in i.bags)
		for q: int in all:
			if q not in i.signs:
				i.signs.append(q)
		GameState.toast.emit(" ".join(all.map(rules.reads)), "info")
	changed.emit()


## Prints a ticket for the car whose plate was read last. It counts once it is on the windshield.
func print_(c: Dictionary, what: String) -> void:
	active.info.print = {"id": c.id, "kind": what, "t": time()}
	GameState.toast.emit("Ticket printed for %s. Put it under the wiper." % c.plate, "good")
	changed.emit()


func _leave(c: Dictionary) -> void:
	var i: Dictionary = active.info
	var what: String = i.print.kind
	var true_: bool = what in wrongs(c)
	i.tickets[c.id] = {"kind": what, "t": time(), "right": true_, "proof": proven(c, what), "why": "" if true_ else _excuse(c, what)}
	i.print = {}
	written += 1
	GameState.toast.emit("%s, $%d, on the %s." % [CurbRules.WRONGS[what][0], CurbRules.WRONGS[what][2], looks(c)], "good")
	if c.get("sits", false):
		GameState.toast.emit("\"All right, all right. I'm moving it.\"", "info")
		_drives_off(c)
	_show()
	changed.emit()


## Whether the marks show that a car has stood too long.
func _overstayed(c: Dictionary) -> bool:
	var m: Array = active.info.marks.get(c.id, [])
	return m.size() > 0 and m[1] == c.tire and rules.limit_at(c, time()) > 0.0 and (m[2] if m.size() > 2 else time()) - float(m[0]) > rules.limit_at(c, time())


## Whether what the officer has would hold up when somebody contests it.
func proven(c: Dictionary, what: String) -> bool:
	var i: Dictionary = active.info
	if not i.pics.has(c.id) or not i.read.has(c.id):
		return false
	if what in CurbRules.SIGNED and _post_of(c) not in i.signs and _post_of(c) not in i.pics[c.id].signs:
		return false
	match what:
		"limit": return i.marks.get(c.id, []).size() > 2 and _overstayed(c)
		"access": return i.looked.has(c.id)
		"meter": return float(i.read[c.id]) > float(c.get("paid", 0.0))
	return true


## Why a car was in the right, for the report.
func _excuse(c: Dictionary, what: String) -> String:
	var post := _post_of(c)
	if c.get("stolen", false):
		return "it was stolen, and its owner didn't park it there"
	if what == "meter" and c.has("dead"):
		return "the meter was broken"
	if what in CurbRules.SIGNED and post in active.info.bags:
		return "nobody could read the sign"
	match what:
		"meter": return "it was paid%s until %s" % [" by phone" if c.get("phone", false) else "", clock(c.paid)] if c.has("paid") else "there's no meter there"
		"limit": return "it had been there for %s" % span(time() - float(c.from)) if rules.limit_at(c, time()) > 0.0 else "there's no time limit there"
		"access": return "it had a valid placard" if c.get("card", "") == "ok" else "that isn't an accessible space"
		"load": return "it was being unloaded" if c.get("load", false) else "that isn't a loading zone"
		"clean": return "sweeping was called off" if off(game) != "" else "it wasn't in cleaning hours there"
	return "it wasn't %s" % CurbRules.WRONGS[what][1]


# ---------------------------------------------------------------- towing

## Whether a car with its ticket on may be towed.
func can_tow(c: Dictionary) -> bool:
	return not c.get("sits", false) and active.info.tickets.has(c.id) and active.info.tickets[c.id].kind in CurbRules.TOWED and not active.info.towed.has(c.id)


func tow_(c: Dictionary) -> void:
	active.info.towed[c.id] = "called"
	_send_for(c)
	GameState.toast.emit("A tow truck is on its way for %s." % c.plate, "info")
	changed.emit()


func _send_for(c: Dictionary) -> void:
	var at := stands(c)
	var j := active
	_tows[c.id] = game.tow_service.request_car(at.origin, -at.basis.z, {"kind": c.kind, "paint": Vehicles.PAINT[int(c.paint)], "plate": c.plate, "why": CurbRules.WRONGS[active.info.tickets[c.id].kind][0],
		"gone": func() -> void:
			if is_same(j, active):
				active.info.towed[c.id] = "gone"
				c.to = time()
				_show()
				GameState.toast.emit("The tow truck has the %s." % looks(c), "good")
				changed.emit()})


# ---------------------------------------------------------------- every frame, and a few times a second

func _work(_delta: float) -> void:
	if active.is_empty() or not active.info.has("cars"):
		return
	# The enforcement car reads plates as it goes by.
	var t := game.truck
	if game.player.truck != null and t.kind == "parking" and absf(t.speed) < SCAN_PACE and absf(t.speed) > 0.3:
		for c: Dictionary in present():
			if not active.info.read.has(c.id):
				var to := t.to_local(_middle(c))
				if absf(to.z) < 1.5 and absf(to.x) < SCAN:
					read(c, true)


func _look() -> void:
	var i: Dictionary = active.info
	_show()
	var now_ := off(game)
	if now_ != _off:
		_off = now_
		i.off = now_
		if active.kind == "clean":
			GameState.toast.emit("Dispatch: \"%s\"" % sweeping(game), "warn" if now_ != "" else "info")
	_sweep_by()
	# A tow that was asked for before the game was closed is asked for again.
	for k: String in i.towed:
		if i.towed[k] == "called" and not _tows.has(k):
			_send_for(car(k))


## How far down the block the sweeper has come: -1 before it does.
func broom() -> float:
	var i: Dictionary = active.info
	if active.kind != "clean" or i.off != "":
		return -1.0
	# Somebody who really sweeps here comes when they come.
	var on_it := false
	for q: Dictionary in load(SWEEP).now(game) if ResourceLoader.exists(SWEEP) else []:
		if int(q.e) == int(active.edge) and int(q.side) == int(active.side):
			on_it = true
			i.met = float(q.s) if int(q.side) == 0 else float(edge().len) - float(q.s)
	if on_it or i.has("met"):
		return i.met
	if time() < float(i.sweep):
		return -1.0
	return (time() - float(i.sweep)) * 60.0 * BROOM


## The sweeper goes around whatever is still in its way without a ticket.
func _sweep_by() -> void:
	var far_ := broom()
	if far_ < 0.0:
		return
	for c: Dictionary in present():
		var along: float = c.s if int(c.dir) == 0 else float(edge().len) - float(c.s)
		if along < far_ and not active.info.tickets.has(c.id) and not active.info.swept.has(c.id) and "clean" in wrongs(c):
			active.info.swept[c.id] = true
			blame(3, "The sweeper had to go around the %s" % looks(c))


func card_line(_j: Dictionary) -> String:
	if active.is_empty() or not active.info.has("cars"):
		return ""
	var i: Dictionary = active.info
	match active.kind:
		"clean":
			if i.off != "":
				return "Sweeping is off"
			if time() < opens():
				return "Cleaning starts at %s" % clock(opens())
			return "The sweeper is %s away" % span(float(i.sweep) - time()) if broom() < 0.0 else "The sweeper is on the block"
		"marks":
			return "Time is up at %s" % clock(_up()) if i.round == 2 and time() < _up() else ""
	return ""


func hints() -> Array:
	return [] if active.is_empty() else [[Keys.title("use"), "read a plate, mark a tire"], [Keys.title("work"), "take a picture"], [Keys.title("tablet"), "reader and tickets"]]


# ---------------------------------------------------------------- the two rounds of a time limit

func _limited() -> Array:
	return present().filter(func(c: Dictionary) -> bool: return rules.limit_at(c, time()) > 0.0)


## When the last mark has stood for as long as the sign allows.
func _up() -> float:
	var last := 0.0
	for id_: String in active.info.marks:
		var c := car(id_)
		last = maxf(last, float(active.info.marks[id_][0]) + maxf(rules.limit_at(c, float(active.info.marks[id_][0])), 0.0))
	return last + 1.0


func marked_all() -> bool:
	return _limited().all(func(c: Dictionary) -> bool: return active.info.marks.has(c.id))


## Off to other streets until the time is up.
func away() -> void:
	active.info.round = 2
	active.info.read = {}
	wait(_up() - time())
	GameState.toast.emit("It's %s. Their time is up. Go around again." % clock(time()), "info")
	changed.emit()


# ---------------------------------------------------------------- the job page and the report

func actions(_j: Dictionary) -> Array:
	var out := []
	if active.is_empty() or not active.info.has("cars"):
		return out
	if active.kind == "marks" and active.info.round == 1 and marked_all() and far(active) < 150.0:
		out.append(["Come back at %s" % clock(_up()), func() -> void:
			away()
			pages.again(), true])
	if active.kind == "clean" and time() < opens() and active.info.off == "":
		out.append(["Wait until %s" % clock(opens()), func() -> void:
			wait(opens() - time() + 0.5)
			pages.again()])
	if active.kind in CurbDeal.CALLS and car(active.info.of).get("stolen", false):
		if active.info.read.has(active.info.of) and not active.info.get("police", false):
			out.append(["Tell the police where it is", func() -> void:
				active.info.police = true
				GameState.toast.emit("\"That's the one we're looking for. Leave it as it is, an officer is on the way.\"", "good")
				pages.again(), true])
		return out
	if not dead().is_empty():
		out.append(["Report the broken meter" if dead().size() == 1 else "Report %d broken meters" % dead().size(), func() -> void:
			active.info.meters = active.info.get("meters", []) + dead().map(func(c: Dictionary) -> String: return c.id)
			GameState.toast.emit("Reported. The meter shop will send somebody.", "good")
			pages.again(), true])
	if active.kind in CurbDeal.CALLS and active.info.read.has(active.info.of) and not active.info.get("moved", false) and not active.info.tickets.has(active.info.of):
		out.append(["Tell dispatch it's parked legally" if not active.info.clear else "Take that back", func() -> void:
			active.info.clear = not active.info.clear
			pages.again()])
	return out


## The cars whose meters turned out to be broken, and are not reported yet.
func dead() -> Array:
	var i: Dictionary = active.info
	return present().filter(func(c: Dictionary) -> bool: return c.has("dead") and i.read.has(c.id) and c.id not in i.get("meters", []))


func people() -> Array:
	return [["Dispatch, street sweeping", "Whether they sweep today", func() -> void: GameState.toast.emit("\"%s\"" % sweeping(game), "info")]]


func checks() -> Array:
	if not active.get("info", {}).has("cars"):
		return [["Look at the cars", false]]
	var i: Dictionary = active.info
	var there := present()
	var out := []
	if active.kind in CurbDeal.CALLS:
		var c := car(i.of)
		out.append(["The car they called about looked up", i.read.has(i.of)])
		if c.get("stolen", false):
			out.append(["The police told where it is", i.get("police", false)])
			return out
		if i.get("moved", false):
			out.append(["Moved by its driver", true])
			return out
		out.append(["A ticket on it, or word to dispatch that it's fine", i.tickets.has(i.of) or i.clear])
		if i.tickets.has(i.of) and i.tickets[i.of].kind in CurbRules.TOWED:
			out.append(["A tow truck has taken it", i.towed.get(i.of, "") == "gone" or not CurbRules.here(c, time())])
		return out
	if active.kind == "marks":
		out.append(["First round: every car in the time zone marked", i.round == 2 or marked_all() and not _limited().is_empty()])
		out.append(["Second round, when the time is up", i.round == 2 and time() >= _up() - 0.5])
	if active.kind == "clean" and i.off != "":
		out.append(["Sweeping is off, so the cleaning side is left alone", true])
		return out
	var seen := there.filter(func(c: Dictionary) -> bool: return i.read.has(c.id)).size()
	out.append(["Plates read: %d of %d" % [seen, there.size()], seen == there.size() and (active.kind != "marks" or i.round == 2)])
	if i.cars.any(func(c: Dictionary) -> bool: return c.has("dead")):
		out.append(["Broken meters reported: %d" % i.get("meters", []).size(), dead().is_empty() and not i.get("meters", []).is_empty()])
	if active.kind == "clean":
		out.append(["Done before the sweeper: %d ticket%s" % [i.tickets.size(), "" if i.tickets.size() == 1 else "s"], i.tickets.size() > 0, true])
	else:
		out.append(["Tickets written: %d" % i.tickets.size(), i.tickets.size() > 0, true])
	if not i.bags.is_empty() and i.bags.any(func(n: int) -> bool: return n in i.reported):
		out.append(["The covered sign reported", true, true])
	return out


## Forty for the work: what was found, what would hold up, and what was missed.
func _craft(notes: Array) -> int:
	var i: Dictionary = active.info
	for c: Dictionary in present():
		_note(c)
	var good := 0
	var weak := 0
	for id_: String in i.tickets:
		if i.tickets[id_].right:
			good += 1
			weak += 0 if i.tickets[id_].proof else 1
	var missed: Array = i.wrong.keys().filter(func(id_: String) -> bool: return not i.tickets.has(id_) and (active.kind != "clean" or i.off == "" or i.wrong[id_] != ["clean"]))
	var due: int = good + missed.size()
	var work_ := 40.0
	if due > 0:
		work_ = 30.0 * good / due + (10.0 * (good - weak) / good if good > 0 else 0.0)
	if good > 0:
		notes.append([0, "%d ticket%s, and %s" % [good, "" if good == 1 else "s", "every one will stand" if weak == 0 and i.tickets.size() == good else "%d will stand" % (good - weak)]])
	if weak > 0:
		notes.append([-roundi(10.0 * weak / good), "%d would be thrown out. It takes a picture of the car, the sign, and the time" % weak])
	if not missed.is_empty():
		var c := car(missed[0])
		notes.append([-roundi(30.0 * missed.size() / due), "Missed %d: the %s was %s" % [missed.size(), looks(c), CurbRules.WRONGS[i.wrong[missed[0]][0]][1]]])
	elif i.get("moved", false):
		notes.append([0, "They moved it, and it didn't take a ticket"])
	elif i.get("police", false):
		notes.append([0, "Found a stolen car"])
	elif due == 0:
		notes.append([0, "Nobody had earned a ticket, and nobody got one"])
	if not i.bags.is_empty():
		if i.bags.all(func(n: int) -> bool: return n in i.reported):
			notes.append([0, "Reported a sign that nobody could read"])
		elif work_ > 4.0:
			work_ -= 4.0
			notes.append([-4, "A bag was over one of the signs, and you didn't report it"])
	return roundi(work_)


## A ticket on a car that was in the right is a mark against the officer's care, not only against the work.
func close(said: String) -> Dictionary:
	var i: Dictionary = active.info
	for id_: String in i.tickets:
		var t: Dictionary = i.tickets[id_]
		if t.right:
			fair += 1
			continue
		var c := car(id_)
		deed("blame", [22 if i.towed.has(id_) else 14, "Ticket on the %s, %s, canceled%s: %s" % [looks(c), c.plate, ", and the tow paid for" if i.towed.has(id_) else "", t.why]])
	return super(said)


# ---------------------------------------------------------------- the save, and the others

func pack_job() -> Dictionary:
	return _as_it_stands().merged({"chosen": chosen})


func unpack_job(d: Dictionary) -> bool:
	# How the curbs looked is not taken from the save: this block is laid out below, under the name I go by today. The
	# officers of that day have gone home, and those of today stay where they are.
	var mine_ := d.duplicate()
	mine_.city = d.city.duplicate()
	mine_.city["parking.beats"] = street.beats.duplicate()
	var ok := super(mine_)
	street.drop(CurbWarden.KEY)
	_off = active.info.off
	_beat = {}
	# The reader still shows the car it showed, and with it the button for the tow truck.
	chosen = d.get("chosen", "")
	_show()
	return ok


func unpack_far(d: Dictionary) -> bool:
	return unpack_job(d)


func shared() -> Array:
	return [["parking.beats", func() -> Dictionary: return street.beats, func(k: Variant, v: Variant) -> void:
		if v == null:
			street.drop(k)
		else:
			street.put(k, v), false, Callable(), func(k: Variant, v: Variant) -> bool: return Fit.word(k, 12) and (v == null or CurbStreet.fits(v, game.main.world))]]


## The cars on the block are told of in the table above, and everybody draws them.
func scenery() -> Array:
	return []


## What stands in a lane, for the traffic.
func in_the_way() -> Array:
	var out := []
	for c: Dictionary in present() if not active.is_empty() else []:
		if c.get("out", false) or c.get("lane", false):
			var at := stands(c)
			for z: float in [-1.5, 0.0, 1.5]:
				out.append([at.origin + at.basis.z * z, 1.0, true])
	return out


func _more() -> Dictionary:
	return {"written": written, "fair": fair}


func _bring_back(d: Dictionary) -> void:
	written = int(d.get("written", 0))
	fair = int(d.get("fair", 0))
