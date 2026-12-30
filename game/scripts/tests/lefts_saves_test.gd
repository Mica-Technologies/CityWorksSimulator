extends Node
## Careers that were saved before the left turns of a signal were changed, opened in the city as it is now: each with a
## call in hand at such a signal and another one left altered. They have to open where they were left, with what was wrong
## still wrong and on something that is there, and once that is put right the call can be closed.
##   godot --headless --path game res://scenes/lefts_saves_test.tscn -- --test
## `--from=<folder>` opens other ones. They were made with the game and the map of before the change (0a6651e1) by
## `--eyes` opens those from the fifth pre-release (071906e9) instead, where other things saw the cars of some signals: the ones in
## `saves/eyes/<map>`, or in the folder it names.
##   ... -- --test --make=<folder> --signals=<id>,<id> [--kinds=led,yellow] [--maps=<folder of the older map>]

const HERE := "res://scripts/tests/saves/lefts"
const ARROW := {1: 13, 3: 14, 5: 15, 7: 16}

var bad := 0
var n := 0
var game: Game


func ok(c: bool, what: String) -> void:
	n += 1
	if not c:
		bad += 1
		print("FAIL ", what)


func _ready() -> void:
	var own := OS.get_temp_dir().path_join("city_works_lefts_%d" % OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(own)
	Saves.folder = own
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child.call_deferred(main)
	while game == null or not game.ready_:
		await get_tree().process_frame
		for c in main.get_children():
			if c is Game:
				game = c
	GameState.trade = "signal"
	if GameState.args.has("make"):
		await _make(own)
	elif GameState.args.has("eyes"):
		var from: String = GameState.args.eyes if DirAccess.dir_exists_absolute(str(GameState.args.eyes)) else "res://scripts/tests/saves/eyes".path_join(GameState.map_id)
		for f in DirAccess.get_files_at(from):
			if f.ends_with(".json"):
				await _open_eyes(from.path_join(f), own)
		ok(n > 0, "there are saves to open")
	else:
		var from: String = GameState.args.get("from", HERE)
		for f in DirAccess.get_files_at(from):
			if f.ends_with(".json"):
				await _open(from.path_join(f), own)
	print("saves from before the left turns changed: %d checks, %d failed" % [n, bad])
	game.keeper.forced = false
	Saves.finish()
	Saves.folder = Saves.HOME
	for f in DirAccess.get_files_at(own):
		DirAccess.remove_absolute(own.path_join(f))
	DirAccess.remove_absolute(own)
	get_tree().quit(1 if bad else 0)


func _begin(how: String) -> void:
	game.keeper.forced = false
	var jobs := game.jobs
	if not jobs.active.is_empty():
		jobs.heal(jobs.active.site)
	jobs.active = {}
	jobs.open.clear()
	Kit.reset()
	game.started = false
	await game.begin(how)


func _kind(s: SignalSite) -> String:
	for a: Dictionary in s.approaches:
		if int(a.leftPhase) > 0:
			return a.left
	return "none"


# ---------------------------------------------------------------- as it was then

func _make(own: String) -> void:
	DirAccess.make_dir_recursive_absolute(GameState.args.make)
	var ids := str(GameState.args.signals).split(",")
	for i in ids.size():
		var s := game.signals.site(int(ids[i]))
		var kinds := str(GameState.args.get("kinds", "led")).split(",") if GameState.args.get("kinds", "") != "all" else PackedStringArray(Jobs.kinds().keys())
		for k in kinds:
			if not Jobs.suits(k, s):
				continue
			await _begin("new")
			game.jobs.practice = false
			for q in game.signals.sites:
				if q.visited:
					game.jobs.heal(q)
			game.jobs.open.assign([game.jobs.make(k, s)])
			game.jobs.take(game.jobs.open[0])
			_alter(s, k == "led")
			# And one with no call, left with another program and a face turned aside.
			var o := game.signals.site(int(ids[(i + 1) % ids.size()]))
			if o != s:
				_alter(o, true)
				o.visited = true
				for h in o.d.heads.size():
					if o.d.heads[h].mount == "arm":
						o.turned[h] = 0.75
						break
				if o not in game.signals.awake:
					game.signals.awake.append(o)
			game.keeper.forced = true
			ok(game.save_now(), "%d %s: saved" % [s.id, k])
			Saves.finish()
			DirAccess.copy_absolute(own.path_join("career.json"), str(GameState.args.make).path_join("%s_%d_%s.json" % [_kind(s), s.id, k]))


## On the arrow of the first left turn: its light dead or out, its load switch pulled out and its wires lifted.
func _alter(s: SignalSite, arrow: bool) -> void:
	s.ctl.prog.min_green[2] = 23.0
	if not arrow:
		return
	for a: Dictionary in s.approaches:
		var lp := int(a.leftPhase)
		if lp == 0:
			continue
		var ch: int = ARROW[lp] if s.ctl.prog.fya[lp] else lp
		s.cab.ls[ch].in = false
		s.cab.lifted[ch] = true
		for l in s.lamps:
			if l.circuit == ch * 3 + 1:
				l.bad = "dead"
				return


# ---------------------------------------------------------------- as it is now

func _open(file: String, own: String) -> void:
	var who := file.get_file().get_basename()
	var text := FileAccess.get_file_as_string(file)
	var was: Dictionary = JSON.parse_string(text)
	if was.get("city", "") != game.keeper.city():
		print("%s: this map has other signals than the one it was saved on, and its calls are not kept" % who)
		return
	var jobs := game.jobs
	for s in game.signals.sites:
		if s.visited:
			jobs.heal(s)
	var f := FileAccess.open(own.path_join("career.json"), FileAccess.WRITE)
	f.store_string(text)
	f.close()
	await _begin("continue")
	for i in 600:
		if game.keeper._half.is_empty():
			break
		await get_tree().process_frame
	if jobs.active.is_empty():
		ok(false, "%s: the call in hand goes on" % who)
		return
	var s: SignalSite = jobs.active.site
	var kind: String = jobs.active.kind
	ok(jobs.active.kind == was.held.kind and s.id == int(was.held.site), "%s: it is the call in hand" % who)
	ok(not jobs.mended(jobs.active) or not s.dead_lamps().is_empty(), "%s: what was wrong is still wrong" % who)
	ok(s.ctl.prog.min_green[2] == 23.0 or not s.ctl.loaded(), "%s: the program is as it was left" % who)
	var there := _sound(who, s)
	if kind == "led":
		ok(not s.dead_lamps().is_empty() and there >= 2, "%s: the light is out, the load switch too, and the wires are lifted (%d)" % [who, there])
	for id: Variant in Keeper._native(was.signals) if was.has("signals") else {}:
		var o := game.signals.site(int(id))
		if o == s:
			continue
		_sound("%s, left at %d" % [who, o.id], o)
		var arms: bool = o.d.heads.any(func(h: Dictionary) -> bool: return h.mount == "arm")
		ok(o.ctl.prog.min_green[2] == 23.0 and o.turned.size() == int(arms) and o.turned.keys().all(func(h: int) -> bool: return o.d.heads[h].mount == "arm"), "%s: signal %d is as it was left" % [who, o.id])
		_works(who, o)
	# What a technician would do, one thing after the other, on what is there to be worked on.
	_repair(s)
	ok(jobs.mended(jobs.active) and s.dead_lamps().is_empty() and s.fallen.is_empty() and s.cab.lifted.is_empty() and Jobs._parts_in(s.cab), "%s: put right, it counts as mended: %s" % [who, jobs.checks()])
	_works(who, s)
	# Saved and opened again, nothing is fitted a second time.
	ok(jobs.pack_job().lefts == s.lefts(), "%s: the next save knows how the lefts are" % who)


## Card 1 was dead there, a loop open, one timing changed and the last camera or motion unit turned aside. At a signal where other
## things see the cars now, that is gone and all else has stayed. A call about any of it is given up, and every other one goes on.
func _open_eyes(file: String, own: String) -> void:
	var who := file.get_file().get_basename()
	var was: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(file))
	ok(was.get("city", "") == game.keeper.city(), "%s: from this city" % who)
	var jobs := game.jobs
	for s in game.signals.sites:
		if s.visited:
			jobs.heal(s)
	DirAccess.copy_absolute(ProjectSettings.globalize_path(file), own.path_join("career.json"))
	await _begin("continue")
	for i in 600:
		if game.keeper._half.is_empty():
			break
		await get_tree().process_frame
	var held := game.signals.site(int(was.held.site))
	var about: bool = held.resensed() and was.held.kind in ["loop", "det_card", "cam_dead", "cam_aim"] or held.made_over() and was.held.kind == "led"
	ok(jobs.active.is_empty() == about, "%s: the call in hand %s" % [who, "is given up" if about else "goes on"])
	if about:
		ok(held.dead_lamps().is_empty() and (not Jobs.suits(was.held.kind, held) or jobs.open.any(func(j: Dictionary) -> bool: return j.site == held and j.kind == was.held.kind)), "%s: and is on the list again, if it can be done there" % who)
	if not jobs.active.is_empty():
		ok(jobs.active.site == held and jobs.active.kind == was.held.kind and (not jobs.mended(jobs.active) or not held.dead_lamps().is_empty()), "%s: it is the same one, and what was wrong still is" % who)
	var seen := [held] if not about else []
	for id: Variant in Keeper._native(was.signals) if was.has("signals") else {}:
		if game.signals.site(int(id)) not in seen and (not about or int(id) != held.id):
			seen.append(game.signals.site(int(id)))
	ok(not seen.is_empty(), "%s: some signal was left altered" % who)
	for s: SignalSite in seen:
		var new_ := SignalSite.new(s.d, 0.0)
		var name_ := "%s, signal %d by %s" % [who, s.id, s.sees]
		ok(s.ctl.prog.min_green[2] == 23.0, "%s: its program is as it was left" % name_)
		ok(s.sees == new_.sees and s.sensors.size() == new_.sensors.size() and range(s.sensors.size()).all(func(i: int) -> bool: return s.sensors[i].type == new_.sensors[i].type and s.sensors[i].at.is_equal_approx(new_.sensors[i].at) and s.sensors[i].get("wire", []) == new_.sensors[i].get("wire", [])), "%s: what sees its cars is where it hangs now" % name_)
		ok(s.ctl.detectors.size() == new_.ctl.detectors.size() and range(s.ctl.detectors.size()).all(func(i: int) -> bool: return s.ctl.detectors[i].sensor == new_.ctl.detectors[i].sensor), "%s: and every detector has its own" % name_)
		ok(s.cab.cards.size() == new_.cab.cards.size(), "%s: with a card for each" % name_)
		if s.resensed():
			ok(s.cab.cards == new_.cab.cards and not s.blind() and not s.ctl.detectors.any(func(q: Dictionary) -> bool: return q.get("open_loop", false)), "%s: nothing is wrong with what is new" % name_)
		else:
			ok(s.cab.cards[1].bad.has("dead") and s.ctl.detectors[0].get("open_loop", false) and (s.sensors.is_empty() or s.sensors[-1].bad == "aim"), "%s: what was wrong still is" % name_)
		_sound(name_, s)
		if s != held or was.held.kind != "yellow":
			_works(name_, s)
	if not jobs.active.is_empty():
		ok(jobs.pack_job().lefts == held.lefts(), "%s: the next save knows what is there" % who)


## Everything that is wrong at a signal is on something it has. Gives back how many things on its arrows are.
func _sound(who: String, s: SignalSite) -> int:
	var new_ := SignalSite.new(s.d, 0.0)
	ok(s.lamps.size() == new_.lamps.size() and range(new_.lamps.size()).all(func(i: int) -> bool: return s.lamps[i].circuit == new_.lamps[i].circuit and s.lamps[i].head == new_.lamps[i].head), "%s: its lights are those that hang there" % who)
	ok(s.head_lamps == new_.head_lamps and s.cab.load_n == new_.cab.load_n and s.cab.used == new_.cab.used and s.cab.flash_prog == new_.cab.flash_prog, "%s: and are wired as they are now" % who)
	if s.ctl.loaded():
		ok(s.ctl.prog.fya == new_.ctl.prog.fya and s.ctl.prog.no_backup == new_.ctl.prog.no_backup, "%s: the program knows which arrows flash" % who)
		for i in s.ctl.prog.patterns.size():
			ok(s.ctl.prog.patterns[i].splits == new_.ctl.prog.patterns[i].splits, "%s: plan %d has the green for the lefts" % [who, i + 1])
	var out := 0
	for ch in range(1, 17):
		var wrong: bool = not s.cab.ls[ch].in or not s.cab.ls[ch].bad.is_empty()
		ok(s.cab.used[ch] or not wrong and not s.cab.lifted.has(ch), "%s: nothing is wrong with channel %d, which is empty" % [who, ch])
		if ch % 2 == 1 and (ch < 9 or ch > 12):
			out += int(wrong) + int(s.cab.lifted.has(ch))
	for c: int in s.cab.grounded.keys() + s.cab.open_wire.keys():
		ok(s.cab.load_n[c] > 0, "%s: the wire %d leads to a light" % [who, c])
	for q: Array in s.cab.shorts:
		ok(q.all(func(c: int) -> bool: return s.cab.load_n[c] > 0), "%s: and so do %s" % [who, q])
	for pi: int in s.fallen:
		ok(range(s.lamps.size()).all(func(i: int) -> bool: return (s.pole_of(i) == pi) == (s.lamps[i].bad == "dead")), "%s: what is on the pole is dark, and nothing else" % who)
	return out


func _repair(s: SignalSite) -> void:
	for pi: int in s.fallen.keys():
		s.stand_up(pi)
	for i in s.dead_lamps():
		s.lamps[i].bad = ""
	if s.bad_splice >= 0:
		s.splice()
	for ch in range(1, 17):
		if s.cab.used[ch]:
			s.cab.ls[ch] = {"in": true, "bad": {}}
			s.cab.lifted.erase(ch)
	var j := game.jobs.active
	var kind: String = j.kind
	if kind not in ["led", "ls_open", "ls_short", "splice", "ground", "pole", "walk_led", "walk_half", "count_dark", "count_wrong"]:
		game.jobs.heal(s)
	if kind == "loop":
		s.ctl.detectors[j.info.det].failed = true
		s.ctl.prog.recall[s.ctl.detectors[j.info.det].phase] = true


## A quarter of an hour of it with cars on every side: no fault, and no yellow trap.
func _works(who: String, s: SignalSite) -> void:
	var o := SignalSite.new(s.d, 43000.0)
	for k: String in s.ctl.prog:
		o.ctl.prog[k] = s.ctl.prog[k].duplicate(true) if s.ctl.prog[k] is Array or s.ctl.prog[k] is Dictionary else s.ctl.prog[k]
	ok(o.ctl.audit().is_empty(), "%s: its timing passes the check: %s" % [who, o.ctl.audit()])
	var opposed := {}
	for a: Dictionary in o.approaches:
		var q: int = {2: 6, 6: 2, 4: 8, 8: 4}.get(int(a.phase), 0)
		if q > 0 and "L" in a.moves and a.left not in ["protected", "fya"] and o.ctl.prog.in_use[q]:
			opposed[int(a.phase)] = q
	var before := o.ctl.out.duplicate()
	var traps := 0
	for i in 9000:
		if i % 37 == 0:
			for q in o.ctl.detectors:
				q.on = (i / 37 + int(q.phase) * 5) % 4 == 0
		o.tick()
		for q: int in opposed:
			traps += int(before[q] == Controller.G and o.ctl.out[q] == Controller.Y and o.ctl.out[opposed[q]] == Controller.G)
		before = o.ctl.out.duplicate()
	ok(o.cab.healthy() and traps == 0, "%s: it runs without a fault (%s %s) and without a yellow trap (%d)" % [who, o.cab.fault, o.cab.fault_ch, traps])
