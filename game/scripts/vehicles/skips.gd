class_name Skips
extends RefCounted
## What it costs to be somewhere at once instead of driving there. Every button that leaves out a drive asks `way` for
## its words and for what it does, so what the button says is what is paid. The first one of a day is cheap, with each
## call it costs twice as much, and in the morning it starts over. All the skips of one call are one step: a round has many stops. The company pays, and as with fuel and parts its
## account may go below zero for it: nobody is ever left standing somewhere.

const FILE := "user://skips.json"
const NEAR := 60.0                  # metres: this close it is only a few steps, and free
const MILE := 1609.0
const START := 6.0                  # dollars for the first one of a day
const EACH := 12.0                  # and for each mile of it
const GROWS := 2.0                  # how many times as much the next one costs
const MOST := 300.0                 # about what a usual job pays: no trip costs more
const SHARE := 0.9                  # nor more than this much of what the call in hand pays
const USUAL := 250.0                # what counts as pay with no call in hand
const MANY := 12                    # it is at the most long before this

var game: Game
var _all := {}                      # what is in the file: every trade's
var _key := ""                      # the career that is played


func setup(g: Game) -> void:
	game = g
	game.jobs.finished.connect(_done)
	for c: Crew in game.crews.values():
		c.finished.connect(_done)


# ---------------------------------------------------------------- between sessions

## Each player has a count of their own for each trade, on their own computer: also in somebody else's company.
func begin(how: String) -> void:
	if how == "practice":
		return
	_key = game.trade + (" away" if Saves.away is Dictionary else "")
	if Saves.on():
		_all = Saves.open(FILE, true)
	if how == "new" and _all.erase(_key):
		_save()


func _save() -> void:
	if Saves.on():
		Saves.save(FILE, _all, true)


## This player's day so far: {day, n: how often the price went up, trips: how many were paid for, cost, kind and call: what the call in hand has cost}.
func today() -> Dictionary:
	# A night on call and the day after it are two.
	var day := "%d%s" % [game.desk.day(), " night" if game.desk.night else ""]
	var d: Variant = _all.get(_key)
	if not d is Dictionary or str(d.get("day", "")) != day:
		d = {"day": day}
		_all[_key] = d
	d.n = maxi(0, int(d.get("n", 0)))
	d.trips = maxi(0, int(d.get("trips", 0)))
	d.cost = maxf(0.0, float(d.get("cost", 0.0)))
	d.kind = str(d.get("kind", ""))
	d.call = maxf(0.0, float(d.get("call", 0.0)))
	# A call that was given up. One that is about to be taken up again from a save is still in hand.
	if d.kind != "" and _call()[0] == "" and game.keeper._half.is_empty():
		d.kind = ""
		d.call = 0.0
	return d


# ---------------------------------------------------------------- the price

## What a trip costs: how far it is, how often the price went up today, what the call pays and what it has cost already. A round
## with many stops never costs more than it pays, however many of them are skipped.
static func price(metres: float, n: int, pay := 0.0, had := 0.0) -> float:
	if metres < NEAR:
		return 0.0
	var p := (START + EACH * metres / MILE) * pow(GROWS, clampi(n, 0, MANY))
	p = minf(p, minf(MOST, (pay if pay > 0.0 else USUAL) * SHARE))
	return floorf(maxf(0.0, minf(roundf(p), pay - had))) if pay > 0.0 else roundf(p)


## What getting there from here costs now. `home`: to where the day begins and ends.
func cost(at: Vector3, home := false) -> float:
	if is_free(home):
		return 0.0
	var c := _call()
	var d := today()
	var same := _same(d, c[0])
	return price(Vector2(at.x - game.player.global_position.x, at.z - game.player.global_position.z).length(), d.n - int(same), c[1], d.call if same else 0.0)


## Whether something was paid for the call in hand already: then the price has gone up for it.
static func _same(d: Dictionary, kind: String) -> bool:
	return kind != "" and d.kind == kind and d.call > 0.0


## Practice and lessons, the first steps of a new player, a truck that is out of fuel, the way home once the shift is
## over, and a ride that somebody else drives.
func is_free(home := false) -> bool:
	return not game.started or game.work.practice or game.first.on or game.truck.dry and not game.bikes.by_bike() or home and game.desk.shift_over() or game.crew != null and game.crew.is_driven()


## The work in hand and its pay: ["", 0.0] when there is none.
func _call() -> Array:
	var j: Dictionary = game.work.active
	if not j.is_empty():
		return [str(j.kind), float(j.get("pay", 0.0))]
	return ["storm", Storms.PAY] if game.crew == null and not game.storms.active.is_empty() else ["", 0.0]


# ---------------------------------------------------------------- the buttons

## A button for a trip: {text, act, cost, why}. `why` is a line for the page, once there is something to explain.
func way(text: String, at: Vector3, go: Callable, home := false) -> Dictionary:
	var c := cost(at, home)
	return {"text": text if c <= 0.0 else "%s ($%d)" % [text, int(c)], "cost": c, "why": _why(c, home), "act": func() -> void:
		if game._moving:
			return
		_pay(c)
		go.call()}


func _why(c: float, home: bool) -> String:
	var d := today()
	if c > 0.0:
		return "Skips cost more with every call you use them on. The price starts over in the morning." if d.n > 0 else ""
	var q := _call()
	return "Your skips have cost all that this call pays, so the rest of them are free." if not is_free(home) and q[0] != "" and d.kind == q[0] and q[1] - d.call < 1.0 else ""


## The company's money, for the trade in hand.
func _pay(c: float) -> void:
	if c <= 0.0:
		return
	game.work.money -= c
	if game.desk.today.has("money"):
		game.desk.today.money -= c
	var d := today()
	var q := _call()
	if d.kind != q[0]:
		d.kind = q[0]
		d.call = 0.0
	d.n += int(not _same(d, q[0]))
	d.trips += 1
	d.call += c
	d.cost += c
	_save()
	# The money and the count go into their files together.
	game.keeper.soon()


# ---------------------------------------------------------------- what it came to

## A call is done: its report says what was skipped for it.
func _done(r: Dictionary) -> void:
	if game.work.practice:
		return
	# It is not in hand anymore, so what it has cost is looked up before the day is.
	var d: Dictionary = _all.get(_key, {})
	if str(d.get("kind", "")) == str(r.get("kind", "")) and float(d.get("call", 0.0)) > 0.0:
		r.skipped = float(d.call)
	if str(d.get("kind", "")) != "":
		d.kind = ""
		d.call = 0.0
		_save()


## For the line of figures under a report.
static func on_report(r: Dictionary) -> String:
	return "    Skipped drives $%s" % Hud.money(r.skipped) if r.get("skipped", 0.0) > 0.0 else ""


## On the page that ends the day.
func day_done(v: VBoxContainer) -> void:
	var d := today()
	if not game.work.practice and d.trips > 0:
		game.windows._facts(v, [["Skipped drives", "%d, for $%s" % [d.trips, Hud.money(d.cost)]]])
