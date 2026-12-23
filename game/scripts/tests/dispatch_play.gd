class_name DispatchPlay
extends RefCounted
## The dispatcher at the console, one call for every trade, by clicking what is on the screen and by the keys:
## answered, named, given a priority, sent and followed until it closes.

const ONE := ["flash", "false_alarm", "water_main", "sunk", "pothole", "pickup", "radio_site", "feeder", "cell_down", "crash_pole"]

var t: Node
var game: Game
var c: DispatchTrade


func _init(test: Node) -> void:
	t = test
	game = test.game
	c = game.crew as DispatchTrade


## The part of the screen the console is on.
func _root() -> Node:
	var s := game.devices.screen()
	return s.root if s else game.windows._root


## Presses the button with this on it, or this name.
func click(what: String) -> bool:
	for i in 30:
		for b: Button in _root().find_children("*", "Button", true, false):
			if b.is_visible_in_tree() and not b.disabled and b.get_meta("id", b.text) == what:
				if b.toggle_mode:
					b.button_pressed = not b.button_pressed
				else:
					b.pressed.emit()
				await t.frames(2)
				return true
		await t.frames(2)
	t.ok(false, "there is a \"%s\" to press" % what)
	return false


func trades() -> void:
	await t.frames(60)
	c._next = 1e9
	if game.devices.on() and game.player.target != null:
		game.player.use()
		await t.frames(60)
	else:
		game.windows._tab = "Console"
		game.windows.show_("tablet")
	await t.frames(20)
	for kind: String in ONE:
		await one(kind)
	# The keys do it too.
	var k := c.ring_in("street_light")
	await t.frames(20)
	await t.key(KEY_A)
	t.ok(k.state == "open", "A answers")
	await t.key(KEY_3)
	t.ok((c.pages as DispatchPages)._prio == 3, "3 makes it routine")
	await t.frames(20)
	await click("Power")
	await click("Street light out")
	await click("unit Line 5")
	await t.key(KEY_S)
	t.ok(k.sent and k.units.size() == 1, "and S sends")
	await t.frames(20)
	await t.pic("disp_b_end")


func one(kind: String) -> void:
	var x := c.ring_in(kind)
	t.ok(not x.is_empty() and x.kind == kind, "a %s comes in" % kind)
	if x.is_empty():
		return
	for u: String in x.jobs:
		t.ok(x.jobs[u].has("kind"), "%s: a real job for %s, %s" % [kind, u, x.jobs[u].get("title", "")])
	await t.frames(20)
	await click("answer %d" % x.n)
	await t.frames(20)
	t.ok(is_same(c.chosen, x), "%s is on the screen" % kind)
	await click(Incidents.group_of(kind))
	await t.frames(20)
	await click(Incidents.title(kind))
	await click("%d  %s" % [x.urgent, Incidents.PRIORITY[x.urgent]])
	await t.frames(20)
	await _pick(x)
	await t.pic("disp_b_" + kind)
	await click("Send")
	t.ok(x.sent and x.more == "", "%s has who it needs: %s" % [kind, x.more])
	Engine.time_scale = 60.0
	var end := Time.get_ticks_msec() + 60000
	while x in c.calls and Time.get_ticks_msec() < end:
		if x.step > 0 and x.more != "":
			Engine.time_scale = 1.0
			await t.frames(20)
			await _pick(x)
			await t.pic("disp_b_%s_next" % kind)
			await click("Send")
			Engine.time_scale = 60.0
		await t.get_tree().process_frame
	Engine.time_scale = 1.0
	t.ok(x not in c.calls, "%s is cleared" % kind)
	t.ok(int(x.get("stars", 0)) >= 4, "%s: %s stars, %s" % [kind, x.get("stars"), x.get("notes")])
	await t.frames(10)


## Ticks the nearest free units of each kind still needed.
func _pick(x: Dictionary) -> void:
	for k: String in x.need:
		var l := c.units.filter(func(u: DispatchTrade.Unit) -> bool: return u.kind == k and u.ready())
		l.sort_custom(func(a: DispatchTrade.Unit, b: DispatchTrade.Unit) -> bool: return c._far(a, x.at) < c._far(b, x.at))
		for u: DispatchTrade.Unit in l.slice(0, int(x.need[k]) - c.board.have(x, k)):
			await click("unit " + u.name)
