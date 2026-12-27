class_name CellPages
extends CrewPages
## The cell technician's own pages: the network desk on the phone, the network as the desk sees it, and what the
## laptop shows at a site.


func tab(name_: String, v: VBoxContainer) -> bool:
	match name_:
		"Phone": _phone(v)
		"Network": _network(v)
		_: return super(name_, v)
	return true


func _call(b: VBoxContainer, id: String, text: String, done: bool, said: String, lead := false) -> void:
	if done:
		b.add_child(w._words(said, 18, UI.GREEN))
		return
	var t := w._button(text, func() -> void:
		(crew as CellTrade).tell(id)
		again(), lead)
	t.set_meta("id", id)
	t.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	b.add_child(t)


func _phone(v: VBoxContainer) -> void:
	var t := crew as CellTrade
	var b := w._scroll(v)
	b.add_child(UI.label("Network desk", 24, UI.TEXT, true))
	var j := t.active
	if j.is_empty():
		b.add_child(w._words("Nothing to tell them. You're not on a job.", 18, UI.MUTED))
		return
	b.add_child(w._words("They watch every alarm in the network. Tell them before you touch a site, or they'll send somebody else to it.", 17, UI.MUTED))
	var i: Dictionary = j.info
	_call(b, "told", "I'm starting work at %s" % j.spot, i.get("told", false), "They know you're working there.", true)
	if i.get("told", false):
		_call(b, "back", "I'm done. Everything is back up", i.get("back", false), "It looks clean on their end, and they closed the ticket.", t.fixed())


func _network(v: VBoxContainer) -> void:
	var t := crew as CellTrade
	var b := w._scroll(v)
	var here := t.world.phone(game.player.global_position)
	b.add_child(w._words("Your own phone has %s here%s." % ["%d of 4 bars" % here.bars if here.bars else "no service", ", %.0f dBm from %s" % [here.dbm, (t.world.net.site(here.site).title + ", sector " + str(here.sector).to_upper()) if here.site != "" else "a small cell"] if here.bars else ""], 18))
	for q in t.world.net.sites:
		var s := q as CellSite
		var on := s.alarms()
		_row(b, s.title, "On the air" if CellSite.SECTORS.all(func(k: String) -> bool: return s.sending(k)) else "Off the air" if not CellSite.SECTORS.any(func(k: String) -> bool: return s.sending(k)) else "Part of it is off", on.map(func(k: String) -> String: return CellSite.words(k)), s.pos)
	for c: Dictionary in (t.world.net as CellNet).small:
		if not c.breaker or not c.modem:
			_row(b, "Small cell %s, %s" % [str(c.id).trim_prefix("s"), c.street], "Off the air", ["DOES NOT ANSWER"], c.at)
	b.add_child(w._words("%d small cells on street lights. Only those with an alarm are listed." % (t.world.net as CellNet).small.size(), 17, UI.MUTED))


func _row(b: VBoxContainer, title: String, says: String, alarms: Array, at: Vector3) -> void:
	var row := w._card(b)
	var c := VBoxContainer.new()
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(c)
	c.add_child(UI.label(title, 21, UI.TEXT, true))
	c.add_child(w._words(says, 18, UI.GREEN if says == "On the air" else UI.RED))
	c.add_child(w._words("No alarms" if alarms.is_empty() else ", ".join(alarms), 17, UI.MUTED if alarms.is_empty() else UI.AMBER))
	var d := w._words(Hud.distance(Vector2(at.x - game.player.global_position.x, at.z - game.player.global_position.z).length()), 17, UI.MUTED)
	d.custom_minimum_size.x = 110
	d.size_flags_horizontal = Control.SIZE_SHRINK_END
	row.add_child(d)


## The laptop on the baseband: alarms, and the three sectors with a lock on each.
func laptop(a: CellArt) -> void:
	var t := crew as CellTrade
	var s := a.cell
	w.show_("laptop")
	var v := w._panel("%s, on the laptop" % s.title, 940, 0)
	var on := s.alarms()
	v.add_child(w._words("No alarms" if on.is_empty() else ", ".join(on.map(func(k: String) -> String: return CellSite.words(k))), 19, UI.GREEN if on.is_empty() else UI.AMBER))
	v.add_child(w._words("Light in %.1f dBm. Direct current %.1f V. %d satellites. %.0f °F inside." % [s.link_level(), s.rec.power.dc, s.rec.clock.sats, s.rec.air.temp * 1.8 + 32.0], 17, UI.MUTED))
	for k: String in CellSite.SECTORS:
		var r: Dictionary = s.rec.sectors[k]
		var row := w._card(v)
		var c := VBoxContainer.new()
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(c)
		c.add_child(UI.label("Sector %s, toward %d°" % [k.to_upper(), r.plan], 21, UI.TEXT, true))
		var dead: bool = not r.radio or not r.breaker
		var says: String = "Radio isn't answering" if dead else "Locked. It sends nothing" if r.locked else "Sending, 80 W" if s.sending(k) else "Waiting for the network"
		c.add_child(w._words(says, 18, UI.RED if dead else UI.GREEN if s.sending(k) else UI.AMBER))
		c.add_child(w._words("VSWR --, no readings" if dead else "VSWR %.1f. Noise from the phones %s. Tilt and heading %s." % [s.vswr(k), "%.0f dBm" % (-93.0 if s.pim(k) > CellSite.PIM_LIMIT else -108.0), "off plan" if s.off_plan(k) else "as planned"], 17, UI.MUTED))
		var b := w._button("Unlock" if r.locked else "Lock", func() -> void: t.lock(a, k), false)
		b.set_meta("id", "lock_" + k)
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		b.custom_minimum_size.x = 120
		row.add_child(b)
	v.add_child(w._words("A locked sector sends nothing. Never work in front of one that isn't locked.", 17, UI.MUTED))
	t.looked(a)
	w._focus.call_deferred()
