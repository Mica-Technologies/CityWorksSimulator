class_name Keeper
extends Node
## Saves the career while it is being played, so that a crash or a power cut costs a few minutes at most: after an
## order, a purchase or a call that is taken or given up, every couple of minutes, and when the player goes to another
## window or closes the game. A finished call is saved by the trade itself. `Game.save_now` does it at once.
##
## A call in hand is not saved half done. It goes back on the list as it was before it was taken, with the parts that
## went into it back in the truck, and starts over.

const EVERY := 150.0                # seconds between saves when nothing else asks for one
const SOON := 20.0                  # after something small has changed
const OUT := 25.0                   # metres from the shop: nearer than this the truck is home

var game: Game
var forced := false                 # a test has turned it on
var _due := EVERY
var _guest := false                 # the career is kept in somebody else's company
var _where := {}                    # where the truck and the bicycle were, when that could last be said
var _resting := false               # between one day and the next
var _studies := false               # a timing study has changed
var _resumed := ""                  # the call that starts over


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
	var why := Saves.trouble()
	if why != "":
		GameState.toast.emit(why, "danger")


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
	Saves.cost = (Time.get_ticks_usec() - t) / 1000.0
	return true


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready():
		save_now()
	elif what == NOTIFICATION_WM_CLOSE_REQUEST and is_node_ready():
		save_now()
		Saves.finish()


# ---------------------------------------------------------------- what every trade saves the same way

## The parts, the calls and where the truck is. `work` is the trade's Jobs or Crew.
func common(work: Node) -> Dictionary:
	var busy: bool = not work.active.is_empty()
	var out := {"stock": BikeBag.kept(busy), "bag": _things(BikeBag.items, busy), "hands": _things(Kit.carried, busy), "map": GameState.map_id, "city": city(),
		"calls": work.open.map(pack_job.bind(work is Jobs)).filter(func(j: Dictionary) -> bool: return not j.is_empty()), "where": where()}
	if busy and not work.as_taken.is_empty():
		out.held = work.as_taken
	return out


## Puts it back. An older save has no list of calls: then there are new ones, as there always were.
func bring_back(work: Node, d: Dictionary) -> void:
	for k: String in d.get("stock", {}):
		if Kit.stock.has(k):
			Kit.stock[k] = int(d.stock[k])
	_take_out(d.get("bag", []), BikeBag.items, BikeBag.ROOM)
	_take_out(d.get("hands", []), Kit.carried, Kit.CARRY)
	_where = {}
	_resumed = ""
	# Another city, or this one built again: the same numbers are other streets now.
	if d.get("city", "") != city():
		return
	_where = d.get("where", {})
	var held := unpack_job(work, d.get("held", {}))
	if not held.is_empty():
		_resumed = held.title
		work.open.append(held)
	for q: Variant in d.get("calls", []):
		var j := unpack_job(work, q)
		if not j.is_empty():
			work.open.append(j)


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
		return {"kind": j.kind, "site": j.site.id, "title": j.title, "text": j.text, "limit": j.limit, "pay": float(j.pay)} if Jobs.KINDS.has(j.kind) else {}
	var d := j.duplicate()
	for k: String in ["uid", "desk"]:
		d.erase(k)
	var w: Variant = Party._wrap(d)
	return {"kind": j.kind, "all": JSON.from_native(w)} if Share.plain(w) else {}


func unpack_job(work: Node, q: Variant) -> Dictionary:
	if not q is Dictionary or not q.has("kind"):
		return {}
	if work is Jobs:
		if not Jobs.KINDS.has(q.kind):
			return {}
		for s in game.signals.sites:
			if s.id == int(q.get("site", -1)):
				if not Jobs.suits(q.kind, s):
					return {}
				return {"kind": q.kind, "site": s, "title": str(q.title), "text": str(q.text), "limit": int(q.limit), "pay": float(q.pay), "deeds": [], "started": false, "info": {}}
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
	_where = {"truck": _stand(game.truck)}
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
	var p: Premises.Place = game.crew.base() if game.crew else game.main.premises.find(ShopDay.HOME)
	if t.is_empty() or Party.on or p == null or p.gap(t[0]) < OUT:
		return false
	await game._travel("Back where you left off", t[0], false, func() -> Array: return t)
	return true


## The bicycle, once it has been put in its rack: out again if it was out.
func bike_back() -> void:
	var b := _spot(_where.get("bike"))
	var home: Premises.Place = game.main.premises.find(game.bikes.home)
	if b.is_empty() or Party.on or home == null or home.gap(b[0]) < OUT:
		return
	if _where.get("riding", false):
		var t := game.truck.global_transform
		game.bikes.leave_at(t * Vector3(2.2, 0, 1.6), -t.basis.z)
	else:
		game.bikes.leave_at(b[0], b[1])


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
	if how == "practice":
		return
	if how == "new":
		_where = {}
		soon()
		return
	if Saves.fell.has(Saves.at(file())):
		Saves.fell.erase(Saves.at(file()))
		GameState.toast.emit("Your last save was damaged, so you're back at the one before it. You may have lost a few minutes.", "warn")
	if _resumed != "":
		GameState.toast.emit("You were in the middle of a call: %s. It's back on your list, ready to start over." % _resumed.to_lower(), "info")
		_resumed = ""


func file() -> String:
	return file_of(game.crews.get(GameState.trade) if not game.started else game.crew)


static func file_of(c: Crew) -> String:
	return c.file() if c else Jobs.FILE


## What the front page says about a career that cannot be opened, or "".
static func about(path: String) -> String:
	if Saves.newer(path):
		return "This career was saved by a newer version of the game. Update the game to carry on. Nothing in it has been changed."
	if Saves.lost(path):
		return "We couldn't read this saved career, sorry. If you start a new one, the damaged file stays in the save folder."
	return ""
