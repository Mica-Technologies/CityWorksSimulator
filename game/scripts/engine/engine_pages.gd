class_name EnginePages
extends CrewPages
## The run on the tablet, and the run report on the station's computer: the times, the water and the people are
## already in it, so what is left to say is the cause.

var c: EngineCompany:
	get: return crew as EngineCompany


func _active(b: VBoxContainer) -> void:
	if c.ready_to_close():
		_run(b)
	super(b)
	if c.ready_to_close() and not c.at_desk():
		b.add_child(w._words("The whole form is on the computer in the watch office. From here it goes in short, and costs 5 marks.", 17, UI.MUTED))


func _run(b: VBoxContainer) -> void:
	var i := c.info()
	var clock := func(k: String) -> String: return "%d:%02d after the alarm" % [int(float(i[k]) / 60.0), int(float(i[k])) % 60] if i.has(k) else "-"
	var rows := [
		["Run", c.active.title],
		["On the scene", clock.call("scene_at")],
	]
	if c.active.kind in ["room_fire", "car_fire"]:
		rows.append(["Water on the fire", clock.call("water_at")])
		rows.append(["Water used", "%d gallons" % (roundi(c.truck.pump.used / 10.0) * 10)])
	if c.active.kind == "room_fire":
		rows.append(["Brought out", "%d, everybody accounted for" % c.did("rescued")])
		rows.append(["Sprinklers", "Valve found shut" if i.get("impaired", false) else ("Operated" if i.get("flowed", false) else "In service, did not operate")])
		if i.has("dry"):
			rows.append(["Dead hydrants", "%d, sent to the water department" % i.dry.size()])
	b.add_child(UI.label("Run report, Engine %d" % EngineCompany.UNIT, 20, UI.TEXT, true))
	w._facts(b, rows)
