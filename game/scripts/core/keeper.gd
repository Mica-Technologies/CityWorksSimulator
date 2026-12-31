class_name Keeper
extends Node
## Saves the career while it is being played, so that a crash or a power cut costs a few minutes at most: after an
## order, a purchase or a call that is taken or given up, every couple of minutes, and when the player goes to another
## window or closes the game. A finished call is saved by the trade itself. `Game.save_now` does it at once.
##
## A call in hand is saved twice: as it was before it was taken, and as it stands. It is always read back the first way,
## on top of the list with the parts that went into it back in the truck. Then, if the trade can, it is taken up again
## where it was left. If anything about that does not come out right, the call simply starts over.

const EVERY := 150.0                # seconds between saves when nothing else asks for one
const SOON := 20.0                  # after something small has changed
const OVER := "You were in the middle of a call: %s. It's back on your list, ready to start over."
const CHANGED := "The city has changed since you last played, so your old calls are gone. There are new ones waiting, and the rest of your career is as you left it."
const LOST := ["One of your calls doesn't work in this version of the game, so it's off your list. The rest of your career is as you left it.", "%d of your calls don't work in this version of the game, so they're off your list. The rest of your career is as you left it."]
## What a save holds that belongs to the map the player was on. The rest goes along: money, days, parts, trucks.
const HERE := ["city", "calls", "where", "signals", "held", "half", "left", "plans", "study"]
const HERE_SHOP := ["care", "leds", "heads", "strips", "renew", "masts", "swapped", "moved", "visits", "lot", "log", "board"]
const OUT := 25.0                   # metres from the shop: nearer than this the truck is home

var game: Game
var _last := -1                     # when it was last saved, in milliseconds since the game was opened
var elsewhere := {}                 # what this career left on other maps: id -> what `turn` put aside
var forced := false                 # a test has turned it on
var _due := EVERY
var _guest := false                 # the career is kept in somebody else's company
var _where := {}                    # where the truck and the bicycle were, when that could last be said
var _resting := false               # between one day and the next
var _studies := false               # a timing study has changed
var _resumed := ""                  # the call that was in hand
var _held := {}                     # and itself, on top of the list
var _half := {}                     # how far it had got, until all of that is back
var _before := []                   # the parts as they are when it starts over
var _gone := ""                     # what could not be kept, to be told once the player can see it


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for n: Node in [game.jobs, game.career] + game.crews.values():
		n.connect("changed", func() -> void: _due = minf(_due, SOON))
	game.projects.changed.connect(func() -> void:
		_studies = true
		_due = minf(_due, SOON))


## Whether there is a career here to save. One that began in another company is never written to this player's own.
func on() -> bool:
	return game.started and not game.work.practice and (forced or not GameState.automated) and _guest == (Saves.away is Dictionary)


## With the next frame. Several that ask at once are one save.
func soon() -> void:
	_due = 0.0


func _process(delta: float) -> void:
	# While the game is paused only what the player does in the menus is new.
	if not get_tree().paused or _due <= SOON:
		_due -= delta
	if _due <= 0.0:
		save_now()
	if not _half.is_empty() and game.started and not game._moving:
		_finish()
	var why := Saves.trouble()
	if why != "":
		GameState.toast.emit(why, "danger")


## When the career was last saved, for the pause page. Nothing where nothing is kept.
func ago() -> String:
	if game.roaming:
		return "Nothing is saved in free roam."
	if game.work.practice:
		return "Practice isn't saved."
	if _last < 0:
		return ""
	var m := (Time.get_ticks_msec() - _last) / 60000
	return "Last saved %s." % ("just now" if m < 1 else "a minute ago" if m == 1 else "%d minutes ago" % m)


## True when it was saved: false when there is nothing to save, in practice and in tests.
func save_now() -> bool:
	_due = EVERY
	if not on():
		return false
	var t := Time.get_ticks_usec()
	game.work.save()
	game.upkeep.save()
	game.fueling.save()
	if _studies and game.crew == null:
		_studies = false
		game.projects.save()
	_last = Time.get_ticks_msec()
	Saves.cost = (Time.get_ticks_usec() - t) / 1000.0
	return true


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready():
		save_now()
	elif what == NOTIFICATION_WM_CLOSE_REQUEST and is_node_ready():
		save_now()
		Saves.finish()


# ---------------------------------------------------------------- what every trade saves the same way

## A career as it is on the map that is played.
static func open(path: String) -> Dictionary:
	return turn(Saves.open(path), GameState.map_id)


## Puts aside what belongs to the map a career was last on, under `maps`, and takes out what it left on this one.
static func turn(d: Dictionary, id: String) -> Dictionary:
	var was := str(d.get("map", id))
	if was == id:
		return d
	var all: Dictionary = d.get_or_add("maps", {})
	var shop: Dictionary = d.get_or_add("shop", {}) if d.has("shop") else {}
	var out := {"shop": {}}
	for k: String in HERE:
		if d.has(k):
			out[k] = d[k]
			d.erase(k)
	for k: String in HERE_SHOP:
		if shop.has(k):
			out.shop[k] = shop[k]
			shop.erase(k)
	if out.has("half"):
		out.stock = d.get("stock", {}).duplicate()
	all[was] = out
	var back: Dictionary = all.get(id, {})
	all.erase(id)
	d.map = id
	shop.merge(back.get("shop", {}), true)
	for k: String in HERE:
		if back.has(k):
			d[k] = back[k]
	# Which kinds of call came lately goes along. The places were in the other city, and their numbers mean others here.
	if d.get("lately") is Dictionary:
		d.lately.erase("been")
	# Parts were used or bought in the meantime. The job that was left half done has to know.
	var half_: Variant = back.get("half")
	if half_ is Dictionary and half_.get("stock") is Dictionary:
		for k: String in half_.stock:
			half_.stock[k] = maxi(0, int(half_.stock[k]) + int(d.get("stock", {}).get(k, 0)) - int(back.get("stock", {}).get(k, 0)))
	return d


## The parts, the calls and where the truck is. `work` is the trade's Jobs or Crew.
func common(work: Node) -> Dictionary:
	var busy: bool = not work.active.is_empty()
	var out := {"stock": _without_order(work, BikeBag.kept(busy)), "bag": _things(BikeBag.items, busy), "hands": _things(Kit.carried, busy), "map": GameState.map_id, "city": city(),
		"calls": work.open.map(pack_job.bind(work is Jobs)).filter(func(j: Dictionary) -> bool: return not j.is_empty()), "where": where(), "lately": work.mix.pack()}
	if not elsewhere.is_empty():
		out.maps = elsewhere
	if work is Jobs:
		out.signals = JSON.from_native(work.left())
	if busy:
		if not work.as_taken.is_empty():
			out.held = work.as_taken
		out.half = half(work)
	else:
		out.left = left(work)
	return out


## The parts without those the shop put on the truck for the order in hand: when that starts over, they are put on again.
static func _without_order(work: Node, all: Dictionary) -> Dictionary:
	var info: Variant = work.active.get("info") if work is Jobs else null
	if info is Dictionary and not info.get("crate", false):
		var over: Dictionary = info.get("brought", {})
		for k: String in over:
			all[k] = maxi(0, int(all.get(k, 0)) - int(over[k]))
	return all


## The job in hand as it stands, or {} when it can only start over.
func half(work: Node) -> Dictionary:
	var d := {}
	if _half.is_empty():
		d = {"own": work.pack_job(), "done": _done(work)}
		if d.own.is_empty():
			return {}
		if work is Crew and not work.built():
			d.own.job.bare = true
	else:
		# Nothing could be done at it yet.
		d = {"own": _half.own, "done": _half.done}
	d.merge({"minutes": work.minutes, "spent": Kit.spent, "used": Kit.used, "stock": BikeBag.kept(), "bag": _things(BikeBag.items, false), "hands": _things(Kit.carried, false)})
	if work is Crew and Share.plain(work.helper._seen):
		d.seen = work.helper._seen
	if not Share.plain(d):
		push_warning("%s: this job cannot be written down" % work.active.kind)
		return {}
	return JSON.from_native(d)


## What the trade has left changed in the city with no job in hand: a valve that is shut, a hydrant that runs.
func left(work: Node) -> Dictionary:
	var d := Unfinished.tables(work.shared()) if work is Crew else {}
	return JSON.from_native(d) if not d.is_empty() and Share.plain(d) else {}


static func _done(work: Node) -> Array:
	return work.checks().map(func(q: Array) -> bool: return bool(q[1]))


## Puts it back. An older save has no list of calls: then there are new ones, as there always were.
func bring_back(work: Node, d: Dictionary) -> void:
	work.mix.bring_back(d.get("lately"))
	for k: String in d.get("stock", {}):
		if Kit.stock.has(k):
			Kit.stock[k] = int(d.stock[k])
	_take_out(d.get("bag", []), BikeBag.items, BikeBag.ROOM)
	_take_out(d.get("hands", []), Kit.carried, Kit.CARRY)
	_where = {}
	_resumed = ""
	_held = {}
	_half = {}
	_gone = ""
	elsewhere = d.get("maps", {})
	var calls: Array = d.get("calls", [])
	var had: bool = d.get("held") is Dictionary and not d.held.is_empty()
	if _rebuilt(d):
		_gone = CHANGED
	# Another city, or this one built again: the same numbers are other streets now.
	if d.get("city", "") != city():
		return
	# Somebody else is in this trade already: the call in it is the one that they are on, and the list is theirs.
	if not _mine(work as Crew):
		return
	_where = d.get("where", {})
	var held := unpack_job(work, d.get("held", {}), true)
	var lost := int(had and held.is_empty())
	if not held.is_empty():
		_resumed = held.title
		_held = held
		work.open.append(held)
	_half = _native(d.get("half"))
	if work is Jobs:
		work.put_left(_native(d.get("signals")))
	if work is Crew and d.has("left"):
		Unfinished.set_tables(work.shared(), _native(d.left))
	for q: Variant in calls:
		var j := unpack_job(work, q)
		if j.is_empty():
			lost += 1
		else:
			work.open.append(j)
	if lost > 0:
		_gone = LOST[0] if lost == 1 else LOST[1] % lost


## There were calls in this city, and it has been built anew since. One that was left on another map says no city.
func _rebuilt(d: Dictionary) -> bool:
	return d.has("city") and d.city != city() and (["held", "half", "calls"].any(func(k: String) -> bool: return d.has(k) and not d[k].is_empty()) or d.get("shop") is Dictionary and d.shop.has("board"))


static func _native(v: Variant) -> Dictionary:
	var d: Variant = JSON.to_native(v) if v is Dictionary and not v.is_empty() else {}
	return d if d is Dictionary else {}


# ---------------------------------------------------------------- the job in hand

## Takes the call up again where it was left. The rest follows when its scene stands.
func _take_up() -> void:
	var d := _half
	_half = {}
	var work: Node = game.work
	if d.is_empty() or not _mine() or not work.active.is_empty() or not d.has_all(["own", "done", "minutes", "spent", "used", "stock", "bag", "hands"]):
		return
	var j := _held
	if j.is_empty() and work is Jobs:
		# An inspection is never on the list: what was saved of it is all there is.
		var q: Variant = Party._unwrap(d.own.job)
		if q.get("site") == null or not _still(q.kind, q.site):
			return
		j = q.duplicate(true)
		_resumed = str(j.title)
	if j.is_empty():
		return
	_before = [Kit.stock.duplicate(), Kit.carried.duplicate(), BikeBag.items.duplicate()]
	var dice: Variant = d.own.job.get("dice")
	if dice is Dictionary:
		j.dice = dice.duplicate()
	var was: Dictionary = {} if _held.is_empty() else pack_job(_held, work is Jobs)
	if work is Jobs:
		work.take_up(j)
	else:
		work.take(j)
	work.as_taken = was
	for k: String in d.stock:
		if Kit.stock.has(k):
			Kit.stock[k] = int(d.stock[k])
	_take_out(d.bag, BikeBag.items, BikeBag.ROOM)
	_take_out(d.hands, Kit.carried, Kit.CARRY)
	Kit.chosen = 0
	Kit.spent = float(d.spent)
	Kit.used = (d.used as Dictionary).duplicate()
	work.minutes = float(d.minutes)
	_half = d
	if work.built():
		_finish()
	elif work.unpack_far(d.own):
		# A building that is far off is put up now: the job may be done but for the report.
		var p: Variant = work.active.get("place")
		if p is Premises.Place and p.root == null:
			game.main.premises._build(p)
		_back()
	else:
		_over()


## Alone in the city, or the one in the company who keeps this trade's books: the save is this player's own work then.
func _mine(c: Crew = game.crew) -> bool:
	return not Party.on or Party._keeper(c.id if c else "signal") == Party.me()


## Whoever kept the books of this trade has left, and it is this player now. The call they were on goes back on the list.
func take_over() -> void:
	var work: Node = game.work
	var file_ := file_of(game.crew)
	var d := turn(Party.kept_open(file_) if Party.host else Saves.open(file_), GameState.map_id)
	if d.get("lately") is Dictionary:
		work.mix.bring_back(d.lately)
	if d.get("city", "") == city():
		back_on_list(unpack_job(work, d.get("held", {}), true))


## A call that somebody else was on, and has left. What they broke or began there is put right, and it starts over.
func back_on_list(j: Dictionary) -> void:
	var work: Node = game.work
	if j.is_empty() or work.practice or work.open.any(_same_call.bind(j)) or not work.active.is_empty() and _same_call(work.active, j):
		return
	if work is Jobs:
		work.heal(j.site)
	work.open.push_front(j)
	GameState.toast.emit("Back on your list: %s at %s." % [str(j.title).to_lower(), game.spot(j).name], "info")
	work.changed.emit()


func _same_call(a: Dictionary, b: Dictionary) -> bool:
	return a.kind == b.kind and game.spot(a).name == game.spot(b).name


## The scene stands: everything that was done at it is done again.
func _finish() -> void:
	var work: Node = game.work
	if work.active.is_empty():
		_half = {}
		return
	if not work.built():
		return
	var d := _half
	_half = {}
	if work is Crew:
		work.helper._job = work.active
		work.helper._seen = (d.get("seen", {}) as Dictionary).duplicate()
	if not work.unpack_job(d.own):
		_over()
		return
	# What was done has to be done still, or there would be no end to it.
	var now := _done(work)
	var was: Array = d.done
	if now.size() != was.size() or range(was.size()).any(func(i: int) -> bool: return was[i] and not now[i]):
		push_warning("%s: did not come back as it was: %s, now %s" % [work.active.kind, was, work.checks()])
		_over()
		return
	if _where.get("cones", false) and _spot(_where.get("truck")).size() > 0 and game.truck.global_position.distance_to(_spot(_where.truck)[0]) < 3.0:
		game.truck.set_cones(true)
		var z: Variant = game.truck.get("_cones")
		if z is ZoneSite or z is BucketZone:
			z.empty_lane(true)
	_back()
	work.changed.emit()


func _back() -> void:
	_stand_truck()
	if _resumed != "":
		GameState.toast.emit("You're back on your call: %s. It's just as you left it." % _resumed.to_lower(), "info")
	_resumed = ""


## The paving around a building comes with it, some seconds after the truck: until somebody drives off, the truck is set
## down on what lies there now.
func _stand_truck() -> void:
	var tr := game.truck
	var at := tr.global_position
	for i in 30:
		await game.get_tree().create_timer(0.05 if i == 0 else 0.5, false).timeout
		if game.truck != tr or not is_instance_valid(tr) or not tr.is_inside_tree() or tr.driver != null or ((tr.global_position - at) * Vector3(1, 0, 1)).length() > 0.05:
			return
		tr._settle(1.0)


## It cannot be put back as it was: the call is on the list again, and the parts are in the truck.
func _over() -> void:
	var work: Node = game.work
	var title: String = work.active.title
	_half = {}
	if work is Jobs:
		work.heal(work.active.site)
	else:
		work._clear_the_scene()
	var j := unpack_job(work, work.as_taken)
	work.active = {}
	work.minutes = 0.0
	Kit.stock = _before[0]
	Kit.carried.assign(_before[1])
	BikeBag.items.assign(_before[2])
	Kit.chosen = 0
	Kit.begin_job()
	if not j.is_empty():
		work.open.push_front(j)
		GameState.toast.emit(OVER % title.to_lower(), "info")
	_resumed = ""
	work.changed.emit()


func city() -> String:
	return Party._map_mark()


## What is in the bag or the hands. An old part out of a call that will start over is still where it was.
static func _things(from: Array[Dictionary], busy: bool) -> Array:
	return from.filter(func(q: Dictionary) -> bool: return q.new or not busy).map(func(q: Dictionary) -> Dictionary: return q.duplicate(true))


## New parts come out of the stock, which was saved with them in it.
static func _take_out(from: Variant, into: Array[Dictionary], most: int) -> void:
	into.clear()
	for q: Variant in from if from is Array else []:
		if not q is Dictionary or not Kit.PARTS.has(q.get("type", "")) or into.size() >= most:
			continue
		var fresh: bool = q.get("new", false)
		if fresh:
			if int(Kit.stock.get(q.type, 0)) <= 0:
				continue
			Kit.stock[q.type] -= 1
		q.new = fresh
		q.bad = q.get("bad", {})
		into.append(q)


## A call that is waiting, as it can be written down. {} when it cannot. `signals`: one of the signal technician's.
static func pack_job(j: Dictionary, signals := false) -> Dictionary:
	if signals:
		# What is wrong at a signal is put in when the call is taken, so this is all there is to it.
		var out := {"kind": j.kind, "site": j.site.id, "title": j.title, "text": j.text, "limit": j.limit, "pay": float(j.pay)}
		if j.has("head"):
			out.head = j.head
		if j.get("info", {}).has("hurt"):
			out.hurt = j.info.hurt.duplicate()
		return out if Jobs.all_kinds().has(j.kind) else {}
	var d := j.duplicate()
	for k: String in ["uid", "desk"]:
		d.erase(k)
	var w: Variant = Party._wrap(d)
	return {"kind": j.kind, "all": JSON.from_native(w)} if Share.plain(w) else {}


## Whether an order can go on at all: new mast arms can't where two of the old ones have come to hang from one pole since.
static func _still(kind: String, site: Variant) -> bool:
	return kind != "masts" or site is SignalSite and MastWork.can_ever(site)


## An order that was begun is still the same one with its last bulb gone: `held`.
func unpack_job(work: Node, q: Variant, held := false) -> Dictionary:
	if not q is Dictionary or not q.has("kind"):
		return {}
	if work is Jobs:
		if Roadside.of_kind(q.kind):
			var b: Variant = Roadside.find(int(q.get("site", -1)))
			return {"kind": q.kind, "site": b, "title": str(q.title), "text": str(q.text), "limit": int(q.limit), "pay": float(q.pay), "deeds": [], "started": false, "info": {}} if b != null and Roadside.of_kind(q.kind).owns(b) and Roadside.of(b).suits(q.kind, b) else {}
		if not Jobs.kinds().has(q.kind):
			return {}
		for s in game.signals.sites:
			if s.id == int(q.get("site", -1)):
				if not Jobs.suits(q.kind, s) and not (held and q.kind in Jobs.ORDERS and _still(q.kind, s)):
					return {}
				var j := {"kind": q.kind, "site": s, "title": str(q.title), "text": str(q.text), "limit": int(q.limit), "pay": float(q.pay), "deeds": [], "started": false, "info": {}}
				if q.has("head"):
					j.head = clampi(int(q.head), 0, s.d.heads.size() - 1)
				if q.kind in HeadSwap.KINDS:
					j.info.hurt = HeadSwap.sane(q.kind, s, q.get("hurt"), (work as Jobs)._rng)
				return j
		return {}
	var c: Crew = work
	var j: Variant = Party._unwrap(JSON.to_native(q.get("all")))
	if not j is Dictionary or not c.knows(j) or ["place", "site"].any(func(k: String) -> bool: return j.has(k) and j[k] == null) or c.spot(j).name == "":
		return {}
	return j


# ---------------------------------------------------------------- where things stand

func where() -> Dictionary:
	if _resting or not game.started or game._moving or not game.truck.is_inside_tree():
		return _where
	_where = {"truck": _stand(game.truck), "cones": game.truck.get("cones") == true}
	if game.truck.kind == "crew":
		_where.pickup = true
	var b := game.bikes.bike
	if not b.stowed:
		_where.bike = _stand(b)
		_where.riding = b.rider != null or game.bikes.by_bike()
	return _where


static func _stand(n: Node3D) -> Array:
	var p := n.global_position
	return [snappedf(p.x, 0.01), snappedf(p.y, 0.01), snappedf(p.z, 0.01), snappedf(n.global_rotation.y, 0.001)]


## The day ended with everything in its place.
func at_home() -> void:
	_where = {}


## Everything is home for the night, until the next day has begun.
func rest(yes: bool) -> void:
	_resting = yes
	_where = {}
	if not yes:
		soon()


## Back to where the truck was left, if that was not at the shop. The technician stands beside it.
func go_back() -> bool:
	var w := _where
	var t := _spot(w.get("truck"))
	var p: Premises.Place = game.crew.base() if game.crew else game.main.premises.find(Maps.at("signals"))
	if not _mine() or p == null:
		return false
	var out := not t.is_empty() and p.gap(t[0]) >= OUT
	if out:
		if w.get("pickup", false) == true:
			game.truck.be_pickup()
		await game._travel("Back where you left off", t[0], false, _room_at.bind(t))
	# Off on the bicycle, with the truck left standing where it was.
	var b := _rode()
	if b.is_empty():
		return out
	var cover := LoadingScreen.new()
	game.add_child(cover)
	cover.say("Back where you left off", 0.4)
	await game.settle(b[0])
	game.player.global_position = b[0] + Vector3.UP * 0.1
	game.player.velocity = Vector3.ZERO
	cover.queue_free()
	return true


## The truck stood there, so no parked car can have stood in the same place: one that had made way for it is parked there
## again by now, and the truck would come down on its roof.
func _room_at(t: Array) -> Array:
	if game.main.world.clear_parked(Transform3D(Basis.looking_at(t[1]), t[0]), Vector2(4.2, game.truck._needs() * 2.0 + 3.0)) > 0:
		await game.get_tree().physics_frame
		await game.get_tree().physics_frame
	return t


## Where the player was on the bicycle when the game was left, or [].
func _rode() -> Array:
	var b := _spot(_where.get("bike")) if _where.get("riding", false) else []
	var home: Premises.Place = game.main.premises.find(game.bikes.home)
	return b if not b.is_empty() and home and home.gap(b[0]) >= OUT else []


## The bicycle, once it has been put in its rack: out again if it was out.
func bike_back() -> void:
	var b := _spot(_where.get("bike"))
	var home: Premises.Place = game.main.premises.find(game.bikes.home)
	if b.is_empty() or not _mine() or home == null or home.gap(b[0]) < OUT:
		return
	game.bikes.leave_at(b[0], b[1])
	if _where.get("riding", false):
		game.player.global_position = game.bikes.bike.beside()
		game.player.velocity = Vector3.ZERO


## [place, the way it faces], or [] when it is no place in this city.
static func _spot(v: Variant) -> Array:
	if not v is Array or v.size() != 4 or not v.all(func(x: Variant) -> bool: return (x is float or x is int) and is_finite(x) and absf(x) < Wire.FAR):
		return []
	return [Vector3(v[0], v[1], v[2]), Vector3(-sin(v[3]), 0, -cos(v[3]))]


# ---------------------------------------------------------------- telling the player

## A career has begun, and the player can see what is said.
func began(how: String) -> void:
	_guest = Saves.away is Dictionary
	_due = EVERY
	_last = -1
	if how == "practice":
		return
	if how == "new":
		_where = {}
		soon()
		return
	if Saves.fell.has(Saves.at(file())):
		Saves.fell.erase(Saves.at(file()))
		GameState.toast.emit("Your last save was damaged, so you're back at the one before it. You may have lost a few minutes.", "warn")
	if _gone != "":
		GameState.toast.emit(_gone, "warn")
		_gone = ""
	_take_up()
	if game.crew is DispatchTrade and not game.dispatch.calls.is_empty():
		var n: int = game.dispatch.calls.size()
		GameState.toast.emit("You're back at the console, with %s still open." % ("one call" if n == 1 else "%d calls" % n), "info")
	if _resumed != "":
		GameState.toast.emit(OVER % _resumed.to_lower(), "info")
		_resumed = ""


## What becomes of the call in hand when the player leaves now, or "" when there is none or nothing is kept.
func promise() -> String:
	var work: Node = game.work
	if work is DispatchTrade and not work.practice and not work.calls.is_empty() and not work.link.follows():
		return "If you leave now, your open calls will be here when you come back."
	if work.active.is_empty() or work.practice:
		return ""
	var whole := not half(work).is_empty()
	var own := _mine()
	if work.as_taken.is_empty() and (not whole or not own) or not own and Party.host:
		return "If you leave now, this call won't be kept."
	if not own:
		return "If you leave now, this call goes back on the list for %s, and starts over." % Party._name(Party._keeper(game.trade))
	if not whole:
		return "If you leave now, this call goes back on your list and starts over."
	return "If you leave now, you can pick this call up right where you left it."


## The same for a career that is about to be opened: where it was last, and the call it was left in, or "".
func waiting(c: Crew) -> String:
	var d := Saves.open(file_of(c))
	# With somebody else in the trade, the call in it is the one that they are on.
	if d.is_empty() or not _mine(c):
		return ""
	var was := str(d.get("map", GameState.map_id))
	if was != GameState.map_id:
		var here := _in_hand(turn(d, GameState.map_id), c)
		if not Maps.has(was):
			return "You were last in %s, which isn't installed here. Your money, grade and parts come along, and your calls there wait until you install it again.%s" % [Maps.name_of(was), " " + here if here != "" else ""]
		return "You were last in %s. Your money, grade and parts come along, and your calls there wait until you're back.%s" % [Maps.name_of(was), " " + here if here != "" else ""]
	if _rebuilt(d):
		return "The city has changed since you last played. Your career is all here, but you'll have new calls."
	return _in_hand(d, c)


func _in_hand(d: Dictionary, c: Crew) -> String:
	if d.get("city", "") != city():
		return ""
	if c is DispatchTrade:
		var shop: Variant = d.get("shop")
		var b := _native(shop.get("board")) if shop is Dictionary else {}
		var all: Variant = b.get("all")
		var count: int = all.calls.size() if all is Dictionary and all.get("calls") is Array else 0
		return "" if count == 0 else "You left with %s still open. You'll pick up right there." % ("one call" if count == 1 else "%d calls" % count)
	var whole := not _native(d.get("half")).is_empty()
	var j: Variant = d.get("held", {})
	var kept: bool = j is Dictionary and not j.is_empty()
	if not kept and not whole:
		return ""
	if kept and j.has("all"):
		j = _native(j.all)
	elif not kept:
		var own: Variant = _native(d.half).get("own")
		j = own.get("job", {}) if own is Dictionary else {}
	var title: String = str(j.get("title", "")) if j is Dictionary else ""
	if title == "":
		return ""
	if whole:
		return "You were in the middle of a call: %s. You'll pick it up right where you left it." % title.to_lower()
	return "You were in the middle of a call: %s. It starts over." % title.to_lower()


func file() -> String:
	return file_of(game.crews.get(GameState.trade) if not game.started else game.crew)


static func file_of(c: Crew) -> String:
	return c.file() if c else Jobs.FILE


## What the front page says about a career that cannot be opened, or "".
static func about(path: String) -> String:
	if Saves.newer(path):
		var by := Saves.writer(path)
		return "This career was saved by a newer version of the game%s. Update the game to carry on. Nothing in it has been changed." % (", " + by if by != "" else "")
	if Saves.lost(path):
		return "We couldn't read this saved career, sorry. If you start a new one, the damaged file stays in the save folder."
	return ""
