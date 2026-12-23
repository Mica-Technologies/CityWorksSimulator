class_name RadioPages
extends CrewPages
## The radio technician's own pages: the telephone, and the five sites as the network desk sees them.


func tab(name_: String, v: VBoxContainer) -> bool:
	match name_:
		"Phone": _phone(v)
		"Sites": _sites(v)
		_: return super(name_, v)
	return true


func _call(b: VBoxContainer, id: String, text: String, done: bool, said: String, lead := false) -> void:
	if done:
		b.add_child(w._words(said, 18, UI.GREEN))
		return
	var t := w._button(text, func() -> void:
		(crew as RadioTrade).tell(id)
		again(), lead)
	t.set_meta("id", id)
	t.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	b.add_child(t)


func _phone(v: VBoxContainer) -> void:
	var t := crew as RadioTrade
	var b := w._scroll(v)
	var j := t.active
	b.add_child(UI.label("Dispatch", 24, UI.TEXT, true))
	if j.is_empty():
		b.add_child(w._words("Nothing to tell them. You're not on a job.", 18, UI.MUTED))
		return
	var i: Dictionary = j.info
	if j.has("where"):
		var s := t.world.net.site(j.where)
		b.add_child(w._words("The door alarms ring at their desk, and they're the first to hear when a site goes quiet.", 17, UI.MUTED))
		_call(b, "told", "I'm going in at %s, and it may go off the air" % s.title, i.get("told", false), "They know you're working at %s." % s.title, true)
		if i.get("told", false):
			_call(b, "back", "I'm done at %s. Everything is back up" % s.title, i.get("back", false), "They know you're done.", t.fixed())
	else:
		_call(b, "told", "I'm going to press an emergency button. It's a test", i.get("told", false), "They're expecting an emergency alarm from the shop.", j.kind == "plug_emergency")
	if j.kind in ["door_lock", "door_wire"]:
		b.add_child(UI.label("Police desk", 24, UI.TEXT, true))
		b.add_child(w._words("They send a car to look before you go in. It takes about twelve minutes.", 17, UI.MUTED))
		_call(b, "police", "Please check the site first", i.get("police", false), "An officer walked through it. Nobody's there.", j.kind == "door_lock")
	if j.kind == "tower_light":
		b.add_child(UI.label("Aviation office", 24, UI.TEXT, true))
		b.add_child(w._words("They warn pilots about dark towers.", 17, UI.MUTED))
		_call(b, "light", "The light on our tower is out", t.art().site.rec.light.reported, "They have the outage on their list.", true)
		if t.art().site.rec.light.lamp:
			_call(b, "light_ok", "The light works again", i.get("light_ok", false), "They took it off the list.", true)


func _sites(v: VBoxContainer) -> void:
	var t := crew as RadioTrade
	var b := w._scroll(v)
	b.add_child(w._words("What the network desk sees. A site that's off the air shows nothing at all.", 17, UI.MUTED))
	for s in t.world.net.sites:
		var row := w._card(b)
		var c := VBoxContainer.new()
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(c)
		c.add_child(UI.label(s.title, 21, UI.TEXT, true))
		var mode: String = t.world.net.mode_of(s)
		c.add_child(w._words({"wide": "Wide area", "site": "Site trunking: it lost its link to the others", "failsoft": "Failsoft: its controller isn't running", "off": "Off the air"}.get(mode, mode), 18, UI.GREEN if mode == "wide" else UI.RED))
		var on: Array = s.alarms().map(func(k: String) -> String: return str(RadioSite.POINTS[k][0]) if RadioSite.POINTS.has(k) else k)
		c.add_child(w._words("No alarms" if on.is_empty() else ", ".join(on), 17, UI.MUTED if on.is_empty() else UI.AMBER))
		var far := Vector2(s.pos.x - game.player.global_position.x, s.pos.z - game.player.global_position.z).length()
		var d := w._words(Hud.distance(far), 17, UI.MUTED)
		d.custom_minimum_size.x = 110
		d.size_flags_horizontal = Control.SIZE_SHRINK_END
		row.add_child(d)
