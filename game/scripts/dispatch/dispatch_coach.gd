class_name DispatchCoach
extends CrewCoach
## The first calls at the console, one step at a time.


func _init() -> void:
	lessons = {"dispatch": ["Your first call", "Pick up, ask, choose who goes, and follow it to the end.", "crash_angle"]}


func _process(delta: float) -> void:
	if not crew.mine() or not game.started:
		return
	_t -= delta
	if _t <= 0.0:
		_t = 0.2
		refresh()


func refresh() -> void:
	step = {}
	known = []
	if not on:
		return
	_plan = []
	_make()
	for q: Dictionary in _plan:
		if not q.done:
			step = q
			return


func _make() -> void:
	var t := crew as DispatchTrade
	var c: Dictionary = t.chosen
	var ringing := t.calls.filter(func(x: Dictionary) -> bool: return x.state == "ringing")
	_add("sit", game.windows._tab == "Console" and game.windows.open_ == "tablet", ["use"], "Sit down at the console.", "Everything you need is on its screen: calls on the left, the call in hand in the middle, your units on the right.", "", _seat())
	if c.is_empty():
		if ringing.is_empty():
			_add("wait", false, ["wait", ""], "Wait for the phone.", "The list on the right shows where everybody is.")
		else:
			_add("answer", false, ["wait", "Click Answer"], "Answer call %d." % ringing[0].n, "A call should not ring for more than twelve seconds.")
		return
	if c.state == "open":
		_add("ask", not c.asked.is_empty() or c.kind == "none" or c.from != "phone", ["wait", "Click a question"], "Ask one question that changes what you send.", "Somebody hurt needs an engine too: its crew are the medics.")
		_add("send", false, ["wait", "Click the type, the priority, the units, then Send"], "Say what it is and how urgent, choose who goes, and send them." if c.kind != "none" else "Nobody is needed. Close the call.", "The crews that type of call is for move to the top of the list, the nearest one first.")
		return
	if t._lacks(c) != "":
		_add("more", false, ["wait", "Choose it, then Send"], "They need %s. Send it." % t._lacks(c), "The first unit there sees more than the caller did." if c.step == 0 else "The first crew has done its part, and the next one can start.")
		return
	_add("watch", false, ["wait", ""], "They are on it. The call closes by itself, and the next one may already be ringing.")


func _seat() -> Variant:
	var p := crew.base()
	if p == null or not p.map.base.has("console"):
		return null
	return p.at(p.map.base.console[0], p.map.base.console[1] + 0.3, p.map.base.console[2])


func how() -> String:
	return str(step.act[1]) if not step.is_empty() and step.act[0] == "wait" else super()
