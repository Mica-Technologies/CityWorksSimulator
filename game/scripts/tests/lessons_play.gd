class_name LessonsPlay
extends RefCounted
## Every guided lesson that the menu offers on this map can be started: there is a place for the job it teaches. Those that the
## map has no place for are not offered, and are named here. It needs no screen: --auto=lessons, with --only= for some trades.

var t: Node
var game: Game


func _init(test: Node) -> void:
	t = test
	game = t.game


func call_() -> void:
	var sites := game.signals.sites
	var here := Coach.here(sites)
	t.ok(not here.is_empty(), "signal: %d lessons" % here.size())
	print("  signal: %d of %d lessons, not here: %s" % [here.size(), Coach.all().size(), Coach.all().keys().filter(func(id: String) -> bool: return not here.has(id))])
	for id: String in game.crews:
		if not Maps.offers(id) or GameState.args.has("only") and id not in str(GameState.args.only).split(","):
			continue
		var c: Crew = game.crews[id]
		game.started = false
		GameState.trade = id
		await game.begin("practice")
		game.windows.close()
		await t.frames(3)
		var l := c.lessons()
		var lost := []
		for lesson: String in l:
			c._rng.seed = 7
			var j := c.make(l[lesson][2])
			# A dispatcher sits at a desk.
			if c.spot(j).name == "" and id != "dispatch":
				lost.append(lesson)
		print("  %s: %d lessons" % [id, l.size()])
		t.ok(not l.is_empty() and lost.is_empty(), "%s: a place for each lesson, but not for %s" % [id, lost])
