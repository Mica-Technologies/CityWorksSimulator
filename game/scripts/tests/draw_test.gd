extends Node
## Which jobs come in, over a career: how often each kind, and how soon the same again.
##   godot --headless --path game res://scenes/draw_test.tscn -- --test   (--trade= for one of them)

const CALLS := 60

var bad := 0
var n := 0
var game: Game
var rng := RandomNumberGenerator.new()


func ok(c: bool, what: String) -> void:
	n += 1
	if not c:
		bad += 1
		print("FAIL ", what)


func _ready() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child.call_deferred(main)
	var end := Dice.msec() + 80000
	while Dice.msec() < end and (game == null or not game.ready_):
		await get_tree().process_frame
		for c in main.get_children():
			if c is Game:
				game = c
	ok(game != null and game.ready_, "the city opens")
	if game and game.ready_:
		await game.begin("practice")
		rng.seed = int(GameState.args.get("seed", 1))
		_alone()
		_kept()
		_careers()
		_desk()
	print("draw: %d checks, %d failed" % [n, bad])
	get_tree().quit(1 if bad else 0)


## The helper by itself, with kinds that are in no trade.
func _alone() -> void:
	var kinds := range(20).map(func(i: int) -> String: return "k%d" % i)
	var common := func(k: String) -> float: return 0.4 if k == "k0" else 1.0
	var mix := JobMix.new()
	var at := {}
	var soon := 0
	for i in 4000:
		var k := mix.pick(kinds, rng, common)
		mix.note(k)
		if at.has(k):
			soon += int(i - at[k][-1] < 5)
		at.get_or_add(k, []).append(i)
	ok(at.size() == 20 and soon < 40, "20 kinds: %d came, and %d of 4000 calls were the same as one of the last four" % [at.size(), soon])
	var part: float = at.k0.size() / (4000.0 / 19.4)
	ok(part > 0.28 and part < 0.52, "one that is 0.4 as common comes %.2f times as often" % part)
	ok(kinds.slice(1).all(func(k: String) -> bool: return absf(at[k].size() / (4000.0 / 19.4) - 1.0) < 0.12), "the others come equally often")
	# Work of the same sort does not follow on itself.
	mix = JobMix.new("signal")
	var all := Jobs.KINDS.keys()
	var together := 0
	var was := ""
	for i in 2000:
		var k := mix.pick(all, rng)
		mix.note(k)
		together += int(mix._kin.has(k) and was != "" and mix._kin.get(was, -1) == mix._kin[k])
		was = k
	var by_chance := 0.0
	for l: Array in JobMix.SAME.signal:
		by_chance += pow(l.filter(func(k: String) -> bool: return k in all).size() / float(all.size()), 2)
	ok(together < 2000 * by_chance * 0.6, "the same sort of work twice running: %d of 2000, %.0f by chance" % [together, 2000 * by_chance])
	ok(mix.pick([], rng) == "" and mix.pick(["only"], rng) == "only", "none to pick from, and one")
	for trade: String in JobMix.SAME:
		var table: Dictionary = Jobs.all_kinds().merged(Jobs.ORDERS) if trade == "signal" else (FireFaults.KINDS if trade == "fire" else (game.crews[trade].kinds() if game.crews.has(trade) else {}))
		var twice := {}
		for l: Array in JobMix.SAME[trade]:
			for k: String in l:
				ok(not twice.has(k), "%s: %s is in two lists" % [trade, k])
				twice[k] = true
				if not table.is_empty() and Maps.offers(trade) and GameState.map_id == "merrimack":
					ok(table.has(k) or trade == "signal", "%s: there is no kind %s" % [trade, k])


## What came lately is in the save, and comes back from it. An older save has none of it, and a spoilt one does no harm.
func _kept() -> void:
	for work: Node in [game.jobs, game.crews.water]:
		var kinds: Array = Jobs.KINDS.keys() if work is Jobs else work.kinds().keys()
		work.mix.clear()
		for i in 30:
			work.mix.note(work.mix.pick(kinds, rng))
		work.mix.done(kinds[2])
		work.mix.went(7)
		var was: Dictionary = work.mix.odds(kinds)
		var d: Dictionary = JSON.parse_string(JSON.stringify(game.keeper.common(work)))
		ok(Fit.written(d), "the save is one that others may be sent")
		work.mix.clear()
		ok(work.mix.odds(kinds) != was, "a new career has nothing behind it")
		work.mix.bring_back(d.get("lately"))
		var now: Dictionary = work.mix.odds(kinds)
		ok(kinds.all(func(k: String) -> bool: return is_equal_approx(now[k], was[k])) and work.mix.latest() == kinds[2] and work.mix._been == [7], "what came lately comes back from the save")
		for odd: Variant in [null, 3, [], {"pools": 3, "been": "x", "latest": 4}, {"pools": {"": 1, "a": {"n": -1, "last": {}}, "b": {"n": 4, "last": {"x": 9, "y": "z", "w": NAN}}}, "been": [null, {}, -3, INF]}]:
			work.mix.bring_back(odd)
			ok(work.mix._been.is_empty() and kinds.all(func(k: String) -> bool: return work.mix.odds(kinds)[k] == work.mix.odds(kinds)[kinds[0]]) if odd == null else work.mix.pick(kinds, rng) in kinds, "a save with %s" % [odd])
		work.mix.clear()


## Sixty calls of a trade as a player would do them: one off the list, then the list is filled again.
func _career(work: Node, level: int, trade: String) -> Array:
	work.practice = false
	work.active = {}
	work.open.clear()
	work.mix.clear()
	work.done_count = Jobs.STEPS[level] if work is Jobs else work.steps[level]
	var out := []
	var twice := 0
	for i in CALLS:
		work.fill(game.player.global_position)
		if work.open.is_empty():
			break
		var on := {}
		for j: Dictionary in work.open:
			twice += int(on.has(j.kind))
			on[j.kind] = true
		var j: Dictionary = work.open[rng.randi() % work.open.size()]
		work.open.erase(j)
		work.mix.done(j.kind)
		out.append(j.kind)
	ok(twice == 0, "%s: %d times two of a kind on one list" % [trade, twice])
	work.open.clear()
	return out


func _careers() -> void:
	for trade: String in ["signal"] + game.crews.keys():
		if trade in ["dispatch", "roam"] or GameState.args.get("trade", trade) != trade:
			continue
		var work: Node = game.jobs if trade == "signal" else game.crews[trade]
		var was: Array = [work.done_count, work.practice]
		for level in 5:
			_say("%s level %d" % [trade, level], _career(work, level, trade))
		work.done_count = was[0]
		work.practice = was[1]
		work.mix.clear()


## What the calls of a career were like: with many kinds the same one does not come soon again.
func _say(name_: String, l: Array) -> void:
	var at := {}
	var gaps := []
	for i in l.size():
		if at.has(l[i]):
			gaps.append(i - at[l[i]].back())
		at.get_or_add(l[i], []).append(i)
	gaps.sort()
	ok(l.size() == CALLS, "%s: %d calls came" % [name_, l.size()])
	if gaps.is_empty():
		ok(at.size() == l.size(), "%s: all different" % name_)
		gaps = [CALLS]
	var tenth: int = gaps[gaps.size() / 10]
	ok(at.size() < 3 or gaps[0] >= 2, "%s: the same twice running" % name_)
	# Counted against all the calls: with sixty kinds only one or two come twice at all, and one early repeat is no habit.
	var soon := gaps.filter(func(g: int) -> bool: return g < at.size() * 0.3).size()
	ok(at.size() < 6 or soon <= CALLS / 12, "%s: %d kinds, and %d of the calls were like one of the last %d" % [name_, at.size(), soon, int(at.size() * 0.3)])
	ok(at.size() > 12 or at.values().all(func(q: Array) -> bool: return q.size() <= CALLS * 1.7 / at.size()), "%s: one comes much too often: %s" % [name_, at.keys().map(func(k: String) -> int: return at[k].size())])
	var most := at.keys()
	most.sort_custom(func(a: String, b: String) -> bool: return at[a].size() > at[b].size())
	print("DRAW %s: %d calls, %d kinds, gap least %d, a tenth under %d, middle %d: %s" % [name_, l.size(), at.size(), gaps[0], tenth, gaps[gaps.size() / 2], ", ".join(most.map(func(k: String) -> String: return "%s %d" % [k, at[k].size()]))])


## The calls that ring in at the dispatch desk, and the work in them.
func _desk() -> void:
	var desk: DispatchTrade = game.crews.dispatch
	var was: Array = [desk.done_count, desk.practice]
	desk.practice = false
	desk.done_count = desk.steps[4]
	desk.mix.clear()
	var l := []
	for i in CALLS:
		var k := desk._pick()
		if k != "none":
			l.append(k)
	var least := CALLS
	for i in l.size():
		var q := l.find(l[i], i + 1)
		if q > 0:
			least = mini(least, q - i)
	ok(least >= 3, "dispatch: the same call after %d others" % least)
	print("DRAW dispatch: %d calls, gap least %d" % [l.size(), least])
	desk.done_count = was[0]
	desk.practice = was[1]
	desk.mix.clear()
