class_name Crew
extends Node
## A trade that works in the city beside the signal shop: its calls, its career and its working days, and
## what the menus need to know about it. The life safety technicians, the power company, the radio shop and
## the others each extend this. It answers to the same names as Jobs and Career do for the signal trade, so
## the tablet, the phone and the job card can show any of them.
##
## A trade fills in the names below in _init, lists its work in `kinds`, and says in `checks` what a job
## needs. `_set_the_scene` breaks something real in the city; `_clear_the_scene` puts back whatever is left.

signal changed
signal finished(result: Dictionary)

var game: Game
var id := ""
var title := ""                     # on the front page
var icon := "wrench"
var group := "Public works"         # the heading it stands under on the front page
var company := ""
var blurb := ""                     # one line on the front page
var pitch := ""                     # what the work is, on the trade's own page
var channel := "City works"          # the talkgroup its people work on
var home := ""                      # the premises the crew works out of
var levels: Array = ["Trainee", "Technician I", "Technician II", "Senior technician", "Specialist"]
var steps: Array = [0, 4, 10, 18, 30]
var parts := {}                     # type: [name, price, how many the vehicle holds]
var tools: Array = ["Hands", "Keys", "Meter"]
var vehicle := "truck"              # what they call it
var works_within: Array[float] = []  # how far from its truck the work can be, over the ground: what is best first
var opinion := "The city's opinion"
var grant := "From the city for next week"
var idle_reading := "-- V"          # what the meter shows when it is on nothing: 0 V would say that a wire is dead
var remembers := "the city remembers"
var guide: Array = []               # pages of the field guide: [title, text]
var helper: CrewCoach
var pages: CrewPages

var open: Array[Dictionary] = []
var active := {}
var as_taken := {}                  # the job in hand as it was on the list, for when it has to start over
var money := 2500.0
var done_count := 0
var stars_sum := 0
var minutes := 0.0
var practice := false
# The working days.
var now := Career.START
var standing := 60.0
var orders: Array = []
var on_call := false
var night := false
var turned_in := false              # clocked out, and the next day has not begun
var today := {}
var week := {}
var record := []                    # what was done where: the newest first
var _rng := RandomNumberGenerator.new()
var _t := 0.0
var _call_t := 60.0
var _told := 0
var mix := JobMix.new()             # which kinds have come lately
var _carried_on := false            # the day goes on with the calls there were


func setup(g: Game) -> void:
	game = g
	Dice.shake(_rng, "trade " + id)
	mix = JobMix.new(id)
	if pages == null:
		pages = CrewPages.new()
	pages.crew = self
	pages.game = g
	pages.w = g.windows
	if helper == null:
		helper = CrewCoach.new()
	helper.crew = self
	helper.game = g
	add_child(helper)
	_wire()


# ---------------------------------------------------------------- what a trade fills in

## Connects to whatever else in the city this trade listens to.
func _wire() -> void:
	pass


## kind: [title, what the caller says, minutes allowed, pay, level, the cause as the report puts it]
func kinds() -> Dictionary:
	return {}


## The forms those kinds can take beside the usual one: see Forms.
func forms() -> Dictionary:
	return {}


## Kinds of work in the kinds table that a call never brings (they are planned, or come another way).
func planned() -> Array:
	return []


## Whether calls of this kind come in now, as the weather is.
func suits(_kind: String) -> bool:
	return true


## How common a kind is beside the others: 1 as any, 0.5 half as common. What came lately is less likely all the same: see JobMix.
func common(_kind: String) -> float:
	return 1.0


## What the list of calls says first: why there is less to do today, say.
func notice() -> String:
	return ""


## Finds where a job of this kind can be and puts it in: {at: Vector3, spot: String} and what the trade
## itself needs. Leave `spot` out when there is no place for it.
func _find_place(_j: Dictionary) -> void:
	pass


func _set_the_scene() -> void:
	pass


func _clear_the_scene() -> void:
	pass


## What the job needs before the report can go in: [text, done]. A third value marks one that may be left.
func checks() -> Array:
	return []


## Kinds that could be mistaken for this one. Empty: nothing to work out, so the report asks no cause.
func alike(_kind: String) -> Array:
	return kinds().keys()


## Marks for how the work was done, out of 40, and notes: [points, text]. The safety marks and the time are
## worked out from `blame` and the clock.
func _craft(_notes: Array) -> int:
	return 40


## Something held down, seen or measured: every frame while this trade is at work.
func _work(_delta: float) -> void:
	pass


## A few times a second during a job.
func _look() -> void:
	pass


## The vehicle this crew drives.
func outfit() -> void:
	game.truck.be_van()


## Goes to where its day starts, when that is not a building with a lot. False: it has a shop like the others.
func turn_up(_driven: bool) -> bool:
	return false


## Where `turn_up` goes.
func home_at() -> Vector3:
	return game.player.global_position


## Where its vehicle stands at the shop: [place, the way it faces]. Empty: anywhere on the lot.
func berth() -> Array:
	return []


## What this trade can do with a thing in a building, beyond what anybody can.
func offer(_c: Node, _u: Usable) -> void:
	pass


func reading(_c: Node) -> String:
	return ""


## What a part of this trade's own things is to the tool in the hand: the part itself, or one that stands for it.
func through(u: Usable) -> Usable:
	return u


func lessons() -> Dictionary:
	return helper.lessons


## Pages of the tablet, and which of them show without a career.
func tabs() -> Array:
	return ["Jobs", "Map", "Guide"] if practice else ["Jobs", "Map", "Parts", "Office", "Guide"]


## More rows for the job page: [label, Callable, main].
func actions(_j: Dictionary) -> Array:
	return []


## People to call on the phone: [name, who they are, Callable].
func people() -> Array:
	return []


## Marks on the street map: [Vector3, name, color] and, where the color says something, a letter or "ring" that says it too.
func marks() -> Array:
	return []


## Streets to color on the map: [PackedVector3Array, color] and, to tell the colors apart, "dashes" or "thin".
func ribbons() -> Array:
	return []


## What is written under the time on the job card.
func card_line(_j: Dictionary) -> String:
	return ""


## How heavy what they wear is: over 1 is hotter and more tiring than ordinary work clothes.
func burden() -> float:
	return 1.0


## Why the truck has to stay where it is, or nothing.
func truck_tied() -> String:
	return ""


## Rows of help at the foot of the view while on foot: [key, what it does].
func hints() -> Array:
	return []


## Kept with the career, and brought back.
func _more() -> Dictionary:
	return {}


func _bring_back(_d: Dictionary) -> void:
	pass


## They are at the shop: the first thing of the day.
func arrive() -> void:
	pass


# ---------------------------------------------------------------- a job that is half done when the game is closed

## The job in hand as it stands, for the save. {} when it can only start over, as it does until a trade knows how to put
## everything of its own back. Such a trade begins with `_as_it_stands` and adds to it. What moves, or is in the hands,
## is left out: it comes back at rest.
func pack_job() -> Dictionary:
	return {}


func _as_it_stands() -> Dictionary:
	return {"job": Unfinished.slim(active), "city": Unfinished.tables(shared())}


## Puts it back over the scene as it has just been set, once `built` says that it stands. False when it cannot be done.
func unpack_job(d: Dictionary) -> bool:
	Unfinished.lay_over(active, d.job)
	Unfinished.set_tables(shared(), d.city)
	return true


## The same while the player is still far from it: only what is known without the scene. The rest comes when it stands.
func unpack_far(d: Dictionary) -> bool:
	Unfinished.lay_over(active, d.job)
	Unfinished.set_tables(shared(), d.city)
	return true


## Whether all of the job's scene stands, for a trade that builds some of it only when the player gets near.
func built() -> bool:
	return true


## Before anything about a job is left to chance: when it comes back from a save, the dice fall the same way again.
func same_dice(what: String) -> void:
	var d: Dictionary = active.get_or_add("dice", {})
	if d.has(what):
		_rng.state = d[what]
	else:
		d[what] = _rng.state


# ---------------------------------------------------------------- what the others in the company see of it

## Tables of what this trade has changed in the city: [name, read, write, stays, gist], as Ledger.table takes them.
func shared() -> Array:
	return []


## What stands in the city because of the job in hand. Others near it are shown the same.
func scenery() -> Array:
	return get_children().filter(func(n: Node) -> bool: return n is Node3D)


## What cars keep clear of there: [place, radius, stays there].
func in_the_way() -> Array:
	return []


## Every frame while somebody else is at this trade and this player is not.
func look_on(_delta: float) -> void:
	pass


# ---------------------------------------------------------------- common to all

func file() -> String:
	return "user://%s_career.json" % id


func mine() -> bool:
	return game.trade == id


func on() -> bool:
	return mine() and game.started and not practice


func level() -> int:
	return level_of(done_count)


func level_of(done: int) -> int:
	var n := 0
	for i in steps.size():
		if done >= int(steps[i]):
			n = i
	return n


## The job is planted, so what is seen now counts.
func set_up() -> bool:
	return not active.is_empty()


func deed(what: String, info: Variant = null) -> void:
	if not active.is_empty():
		active.deeds.append([what, info])


func did(what: String) -> int:
	return active.deeds.filter(func(d: Array) -> bool: return d[0] == what).size()


## Something unsafe or careless. Each counts once a job, however often it was done.
func blame(points: int, text: String) -> void:
	if active.is_empty() or active.deeds.any(func(d: Array) -> bool: return d[0] == "blame" and d[1][1] == text):
		return
	deed("blame", [points, text])
	GameState.toast.emit(text + ".", "danger")


## The premises they work out of.
func base() -> Premises.Place:
	return game.main.premises.find(home)


## Whether a call from a save is one of this trade's.
func knows(j: Dictionary) -> bool:
	return kinds().has(j.get("kind", ""))


## Where a call is, for the tablet and the card.
func spot(j: Dictionary) -> Dictionary:
	return {"name": j.get("spot", ""), "at": j.get("at", Vector3.ZERO)}


func far(j: Dictionary) -> float:
	var at: Vector3 = spot(j).at
	return Vector2(at.x - game.player.global_position.x, at.z - game.player.global_position.z).length()


## Where `go_to` sets them down, or near enough: what that costs goes by how far it is.
func way_to(j: Dictionary) -> Vector3:
	return spot(j).at


## Somebody else is at the wheel, so there is no drive to skip.
func is_driven() -> bool:
	return false


## Gets there without the drive.
func go_to(j: Dictionary) -> void:
	await game.reach(spot(j).name, spot(j).at, true)


# ---------------------------------------------------------------- between sessions

func begin(how: String) -> void:
	practice = how == "practice"
	open.clear()
	night = false
	turned_in = false
	_carried_on = false
	mix.clear()
	if how == "continue":
		restore()
	elif how == "new":
		money = 2500.0
		done_count = 0
		stars_sum = 0
		now = Career.START
		standing = 60.0
		orders = []
		on_call = false
		record = []
		today = Career._blank()
		week = Career._blank()
		_bring_back({})
	if today.is_empty():
		today = Career._blank()
	if week.is_empty():
		week = Career._blank()
	_told = 0
	if not practice:
		game.signals.set_clock(minute() * 60.0)
	fill()
	if turned_in:
		game.keeper.at_home()
		morning()


func save() -> void:
	if not Saves.on() or practice:
		return
	Saves.save(file(), {"money": money, "done": done_count, "stars": stars_sum,
		"shop": {"now": now, "standing": standing, "orders": orders, "on_call": on_call, "today": today, "week": week, "record": record, "night": night, "turned_in": turned_in}.merged(_more())}.merged(game.keeper.common(self)))


func restore() -> bool:
	var d := Keeper.open(file())
	if d.is_empty():
		return false
	money = float(d.get("money", money))
	done_count = int(d.get("done", 0))
	stars_sum = int(d.get("stars", 0))
	_carried_on = d.has("calls")
	var s: Dictionary = d.get("shop", {})
	now = float(s.get("now", Career.START))
	standing = float(s.get("standing", 60.0))
	orders = []
	for o: Dictionary in s.get("orders", []):
		if Kit.PARTS.has(o.type):
			orders.append({"type": o.type, "n": int(o.n), "due": float(o.due), "rush": bool(o.get("rush", false))})
	on_call = s.get("on_call", false)
	today = Career._blank().merged(s.get("today", {}), true)
	week = Career._blank().merged(s.get("week", {}), true)
	record = s.get("record", [])
	night = bool(s.get("night", false))
	turned_in = bool(s.get("turned_in", false))
	_bring_back(s)
	open.clear()
	game.keeper.bring_back(self, d)
	return true


# ---------------------------------------------------------------- finding work

func fill(_near := Vector3.ZERO, count := 3) -> void:
	if Party.helps() and not practice:
		return
	var none := {}                  # how often a kind has found no place
	while open.size() < count:
		var ids := kinds().keys().filter(func(k: String) -> bool: return k not in planned() and suits(k) and int(kinds()[k][4]) <= level() and int(none.get(k, 0)) < 4 and not open.any(func(j: Dictionary) -> bool: return j.kind == k))
		# Only a trade that can do nothing else has the same again.
		if ids.size() > 1 or not open.is_empty():
			ids.erase(active.get("kind", mix.latest()))
		if ids.is_empty():
			break
		var j := make(mix.pick(ids, _rng, common))
		if spot(j).name != "":
			open.append(j)
			mix.note(j.kind)
		else:
			none[j.kind] = int(none.get(j.kind, 0)) + 1
	changed.emit()


func make(kind: String) -> Dictionary:
	var k: Array = kinds()[kind]
	var j := {"kind": kind, "title": k[0], "text": k[1][_rng.randi() % k[1].size()].replace("{engine}", Maps.yours("Engine")), "limit": k[2], "pay": float(k[3]), "deeds": [], "info": {}}
	_find_place(j)
	return j


func take(j: Dictionary) -> void:
	if not active.is_empty():
		return
	open.erase(j)
	as_taken = Keeper.pack_job(j)
	active = j
	mix.done(j.kind)
	turned_in = false
	minutes = 0.0
	Kit.begin_job()
	game.keeper.soon()
	same_dice("scene")
	_set_the_scene()
	changed.emit()


func _process(delta: float) -> void:
	if not mine() or not game.started or game._moving:
		return
	_work(delta)
	if not practice:
		_day(delta / 60.0)
	if active.is_empty():
		_call_t -= delta
		if _call_t < 0.0:
			_call_t = _rng.randf_range(180.0, 420.0)
			if open.size() < 4:
				var n := open.size()
				fill(game.player.global_position, n + 1)
				if open.size() > n:
					ring(open[-1])
		return
	minutes += delta / 60.0
	_t -= delta
	if _t > 0.0 or not set_up():
		return
	_t = 0.15
	_look()


## A new call has come in.
func ring(j: Dictionary) -> void:
	GameState.toast.emit("New call: %s at %s." % [j.title.to_lower(), spot(j).name], "info")


# ---------------------------------------------------------------- the report

func ready_to_close() -> bool:
	return set_up() and checks().all(func(x: Array) -> bool: return x[1] or x.size() > 2)


## Up to four causes to choose from, with the true one among them.
func choices() -> Array:
	var rest: Array = alike(active.kind).filter(func(k: String) -> bool: return k != active.kind)
	if rest.is_empty():
		return []
	var out := [active.kind]
	while out.size() < 4 and not rest.is_empty():
		var k: String = rest[_rng.randi() % rest.size()]
		rest.erase(k)
		out.append(k)
	out.sort()
	return out


func cause(k: String) -> String:
	return kinds()[k][5]


## Marks out of a hundred, and why: 40 for safety and care, 40 for the work, or 25 and 15 for the cause where
## there is one to find, and 20 for the time.
func close(said: String) -> Dictionary:
	var notes := []
	var care := 40
	for d: Array in active.deeds:
		if d[0] == "blame":
			care -= int(d[1][0])
			notes.append([-int(d[1][0]), d[1][1]])
	care = maxi(0, care)
	var work_ := clampi(_craft(notes), 0, 40)
	var total := care + work_
	if not alike(active.kind).filter(func(k: String) -> bool: return k != active.kind).is_empty():
		total = care + roundi(work_ * 25.0 / 40.0)
		if said == active.kind:
			total += 15
			notes.append([15, "Found the real cause: %s" % cause(said).to_lower()])
		else:
			notes.append([0, "The real cause was: %s" % cause(active.kind).to_lower()])
	var time := maxi(0, 20 - int(maxf(0.0, minutes / float(active.limit) - 1.0) * 25.0))
	if time < 20:
		notes.append([time - 20, "Took %d minutes; the target was %d" % [int(minutes), active.limit]])
	total += time
	var stars := mini(2 if care < 20 else 5, 5 if total >= 95 else (4 if total >= 85 else (3 if total >= 70 else (2 if total >= 55 else 1))))
	return _book(said, total, stars, notes)


## Puts a finished job in the books.
func _book(said: String, total: int, stars: int, notes: Array, bill := 0.0) -> Dictionary:
	var pay: float = float(active.pay) * [0.5, 0.75, 0.9, 1.0, 1.1][stars - 1]
	var r := {"kind": active.kind, "title": active.title, "spot": spot(active).name, "total": total, "stars": stars, "notes": notes, "pay": pay, "parts": Kit.spent, "bill": bill, "minutes": minutes, "was": level(), "said": said}
	if not practice:
		money += pay - Kit.spent - bill
		done_count += 1
		stars_sum += stars
		today.money += pay - Kit.spent - bill
		today.calls += 1
		today.stars += stars
		standing = clampf(standing + (stars - 2.5) * 1.2, 0.0, 100.0)
		record.push_front("%s, week %d. %s, %s." % [weekday(), day() / 7 + 1, active.title, r.spot])
		record.resize(mini(record.size(), 30))
	r.level = level()
	_clear_the_scene()
	active = {}
	save()
	finished.emit(r)
	changed.emit()
	return r


func give_up() -> void:
	if active.is_empty():
		return
	_clear_the_scene()
	active = {}
	if not practice:
		money -= 150.0
		standing = clampf(standing - 3.0, 0.0, 100.0)
	game.keeper.soon()
	changed.emit()


# ---------------------------------------------------------------- the working days

func day() -> int:
	return int(now / 1440.0)


func minute() -> float:
	return fposmod(now, 1440.0)


func weekday() -> String:
	return Career.DAYS[day() % 7]


func _day(m: float) -> void:
	var was := minute()
	now += m
	if not night:
		var late := m if was >= Career.END or was < Career.START - 30.0 else maxf(0.0, was + m - Career.END)
		today.over += late
		money -= late * Career.OVERTIME
	for o: Dictionary in orders.duplicate():
		if o.due <= now:
			orders.erase(o)
			Kit.stock[o.type] = Kit.stock.get(o.type, 0) + o.n
			GameState.toast.emit("Delivered to the %s: %d x %s." % [vehicle, o.n, Kit.low(o.type)], "good")
			changed.emit()
	if not night and _told < 1 and minute() >= Career.END:
		_told = 1
		GameState.toast.emit("End of the shift. Clock out when you're done.", "info")


func pass_(m: float) -> void:
	if not active.is_empty():
		minutes += m * 0.5
	if on():
		_day(m)


func shift_over() -> bool:
	return night or minute() >= Career.END or minute() < Career.START - 30.0


func can_leave() -> String:
	return "" if active.is_empty() else "Finish the call you're on first."


func order(type: String, rush: bool) -> void:
	orders.append({"type": type, "n": maxi(1, Kit.PARTS[type][2]), "due": now + 90.0 if rush else (day() + (3 if day() % 7 == 4 else 1)) * 1440.0 + Career.START, "rush": rush})
	if rush:
		money -= Career.RUSH
	game.keeper.soon()
	changed.emit()


func coming(type: String) -> Dictionary:
	for o: Dictionary in orders:
		if o.type == type:
			return o
	return {}


func when(at: float) -> String:
	var d := int(at / 1440.0) - day()
	return ("today " if d <= 0 else ("tomorrow " if d == 1 else Career.DAYS[int(at / 1440.0) % 7] + " ")) + Hud.clock(fposmod(at, 1440.0) * 60.0)


func clock_out() -> Dictionary:
	var r := today.duplicate()
	r.day = weekday()
	r.on_call = on_call
	r.open = open.size()
	standing = clampf(standing - maxf(0.0, open.size() - 2) * 0.8, 0.0, 100.0)
	for k: String in today:
		week[k] += today[k]
	r.standing = standing
	if day() % 7 == 4:
		var sum := roundf((900.0 + standing * 22.0) / 50.0) * 50.0
		r.week = week.duplicate()
		r.week.grant = sum
		money += sum
		week = Career._blank()
	today = Career._blank()
	turned_in = true
	game.keeper.soon()
	return r


## Kinds of call that cannot wait for the morning.
func urgent() -> Array:
	return []


## The telephone at night.
func sleep() -> Dictionary:
	if not on_call or urgent().is_empty() or _rng.randf() > 0.6:
		return {}
	var j := make(urgent()[_rng.randi() % urgent().size()])
	if spot(j).name == "":
		return {}
	j.when = (day() + 1) * 1440.0 + _rng.randf_range(60.0, 285.0)
	return j


func answer(j: Dictionary) -> void:
	night = true
	turned_in = false
	on_call = false
	_to(j.when)
	j.pay *= 1.5
	take(j)


func leave(j: Dictionary) -> void:
	standing = clampf(standing - 6.0, 0.0, 100.0)
	open.push_front(j)


func morning() -> void:
	var d := day()
	if minute() > Career.START - 1.0:
		d += 1
	while d % 7 > 4:
		d += 1
	night = false
	turned_in = false
	_carried_on = false
	_to(d * 1440.0 + Career.START)
	_told = 0
	on_call = level() > 0 and not urgent().is_empty() and _rng.randf() < 0.4
	fill()
	_day(0.0)
	save()
	changed.emit()


func _to(at: float) -> void:
	now = at
	game.signals.set_clock(minute() * 60.0)
