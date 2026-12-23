class_name MedicPages
extends CrewPages
## The medic's pages: the patient care report on the tablet, and what opens at the patient's side, where they are
## talked to, treated, measured, and where it is decided where they go.

const CARE := ["Talk", "Treat", "Monitor", "Record", "Hospital"]
const NAMES := {"Hospital": "Where next"}

var page := "Talk"
var t: MedicTrade:
	get: return crew as MedicTrade


func tab(name_: String, v: VBoxContainer) -> bool:
	if name_ == "Patient":
		_record(w._scroll(v))
		return true
	if name_ != "Jobs" or crew.active.is_empty():
		return super(name_, v)
	causes()
	_cause = crew.active.info.get("dx", "")
	super(name_, v)
	# The same choice as on the care report, kept in the same place.
	for b: Button in v.find_children("*", "Button", true, false):
		if b.has_meta("cause"):
			b.toggled.connect(func(yes: bool) -> void:
				if yes:
					note(b.get_meta("cause"))
					again.call_deferred())
	return true


## Opens the pages at the patient's side.
func care(name_: String) -> void:
	if t.patient == null or t.active.is_empty():
		return
	page = name_
	w.show_("care")
	var v := w._panel("%s, %d. %s" % [t.patient.name_, t.patient.age, t.patient.aware() if not t.patient.stopped else "No pulse"], 1120, 780)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	for n: String in CARE:
		row.add_child(_b("tab_" + n, NAMES.get(n, n), care.bind(n), n == page))
	v.add_child(row)
	match page:
		"Talk": _talk(w._scroll(v))
		"Treat": _treat(w._scroll(v))
		"Monitor": _monitor(v)
		"Record": _record(w._scroll(v))
		"Hospital": _next(w._scroll(v))


func _redo() -> void:
	if w.open_ == "care":
		care(page)
	else:
		again()


## A button with a name of its own, so that it can be found whatever it says.
func _b(id: String, text: String, act: Callable, main := false) -> Button:
	var b := w._button(text, act, main)
	b.set_meta("id", id)
	return b


func _flow(v: Control) -> HFlowContainer:
	var f := HFlowContainer.new()
	f.add_theme_constant_override("h_separation", 8)
	f.add_theme_constant_override("v_separation", 8)
	v.add_child(f)
	return f


func note(dx: String) -> void:
	t.active.info.dx = dx
	_cause = dx
	t.changed.emit()


func file(said: String) -> void:
	super(said if said != "" or t.active.is_empty() else str(t.active.info.get("dx", "")))


# ---------------------------------------------------------------- at the patient's side

func _talk(b: VBoxContainer) -> void:
	var p := t.patient
	b.add_child(w._words("They can answer you." if p.now.awake >= 0.5 and p.kind != "stroke" else ("%s can't tell you much. Whoever is with them answers when they can." % p.name_), 17, UI.MUTED))
	var asked: Dictionary = t.active.info.asked
	var f := _flow(b)
	for k: String in MedicKit.ASK:
		if not asked.has(k):
			f.add_child(_b("ask_" + k, MedicKit.ASK[k], func() -> void:
				t.ask(k)
				_redo()))
	for k: String in asked:
		b.add_child(w._words(MedicKit.ASK[k], 16, UI.MUTED))
		b.add_child(w._words("\"%s\"" % asked[k], 19))
	b.add_child(UI.label("Check them", 20, UI.TEXT, true))
	f = _flow(b)
	for q: Array in [["airway", "Check the airway"], ["breathing", "Watch the breathing"], ["pulse", "Feel the pulse"], ["look", "Look them over, head to toe"], ["fast", "Smile, arms up, say a sentence"]]:
		f.add_child(_b("check_" + q[0], q[1], func() -> void:
			t.check(q[0])
			_redo()))
	_found(b)


func _found(b: VBoxContainer) -> void:
	for k: String in t.active.info.get("found", {}):
		b.add_child(w._words(t.active.info.found[k], 17))


func _treat(b: VBoxContainer) -> void:
	var p := t.patient
	b.add_child(w._words("Give what the standing orders ask for. What isn't needed costs marks.", 17, UI.MUTED))
	if p.stopped:
		var f := _flow(b)
		f.add_child(_b("clear", "Everybody clear", func() -> void:
			t.stand_clear()
			_redo()) if t.helping else _b("cpr", "Start compressions", func() -> void:
			t.start_cpr()
			_redo(), true))
	for g: String in ["", "airway", "drugs", "splints", "monitor"]:
		var here := t.near_gear(g)
		b.add_child(UI.label(("With your hands" if g == "" else str(MedicKit.GEAR[g]).capitalize()) + ("" if here else ", still in the ambulance"), 20, UI.TEXT if here else UI.MUTED, true))
		if not here:
			continue
		for k: String in MedicKit.TREAT:
			var q: Array = MedicKit.TREAT[k]
			if q[2] != g:
				continue
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 14)
			var but := _b("give_" + k, q[0], func() -> void:
				t.treat(k)
				_redo())
			but.custom_minimum_size.x = 330
			but.alignment = HORIZONTAL_ALIGNMENT_LEFT
			row.add_child(but)
			var left := "" if q[1] == "" else "   %d left" % int(Kit.stock.get(q[1], 0))
			row.add_child(w._words(str(q[5]) + left + ("   Given" if p.has(k) else ""), 16, UI.GREEN if p.has(k) else UI.MUTED))
			b.add_child(row)


func _monitor(v: VBoxContainer) -> void:
	var p := t.patient
	if not t.near_gear("monitor"):
		v.add_child(w._words("The cardiac monitor is still in the ambulance.", 18, UI.AMBER))
		return
	var s := RhythmStrip.new()
	s.trade = t
	s.custom_minimum_size = Vector2(0, 330)
	v.add_child(s)
	var b := w._scroll(v)
	var f := _flow(b)
	for k: String in MedicKit.MEASURE:
		f.add_child(_b("measure_" + k, MedicKit.MEASURE[k][0], func() -> void:
			t.measure(k)
			_redo()))
	f.add_child(_b("check_twelve", "Take a 12-lead", func() -> void:
		t.check("twelve")
		_redo()))
	if p.stopped or p.has("pads"):
		b.add_child(UI.label("Defibrillator", 20, UI.TEXT, true))
		f = _flow(b)
		if not p.has("pads"):
			f.add_child(_b("give_pads", "Put the pads on", func() -> void:
				t.treat("pads")
				_redo(), true))
		else:
			if t.helping:
				f.add_child(_b("clear", "Everybody clear", func() -> void:
					t.stand_clear()
					_redo()))
			elif p.stopped:
				f.add_child(_b("cpr", "Start compressions", func() -> void:
					t.start_cpr()
					_redo()))
			f.add_child(_b("shock", "Shock", func() -> void:
				t.shock()
				_redo(), p.shockable() and not t.helping))
			if p.stopped and p.good > 0:
				b.add_child(w._words("Compressions since the last shock: %d of %d seconds" % [int(p.pressed), int(Patient.CPR_ROUND)], 17, UI.MUTED))
	_vitals(b)


func _vitals(b: VBoxContainer) -> void:
	var got: Dictionary = t.active.info.got
	for k: String in MedicKit.MEASURE:
		if got.has(k):
			b.add_child(w._words("%s:  %s" % [MedicKit.MEASURE[k][1], ",  ".join((got[k] as Array).map(func(q: Array) -> String: return "%s at %d min" % [q[1], int(q[0])]))], 17))


## The patient care report.
func _record(b: VBoxContainer) -> void:
	if t.active.is_empty() or t.patient == null:
		b.add_child(w._words("No patient right now. The care report opens with the next call."))
		return
	var i: Dictionary = t.active.info
	var p := t.patient
	b.add_child(UI.label("Patient care report", 24, UI.TEXT, true))
	if not i.has("t_there"):
		b.add_child(w._words("You haven't reached the patient yet.", 17, UI.MUTED))
		return
	w._facts(b, [
		["Patient", p.who()],
		["Called for", "\"%s\"" % t.active.text],
		["Times", "Arrived at %d min%s%s" % [int(i.t_there), ", left at %d min" % int(i.t_left) if i.has("t_left") else "", ", at the hospital at %d min" % int(i.t_in) if i.has("t_in") else ""]],
		["Condition", t.outcome() if i.stage in ["given", "released"] else (p.aware() if not p.stopped else "No pulse")],
	])
	b.add_child(UI.label("What they said and what you found", 20, UI.TEXT, true))
	for k: String in i.asked:
		b.add_child(w._words("%s \"%s\"" % [MedicKit.ASK[k], i.asked[k]], 17))
	_found(b)
	b.add_child(UI.label("Vital signs", 20, UI.TEXT, true))
	if i.got.is_empty():
		b.add_child(w._words("None yet.", 17, UI.MUTED))
	_vitals(b)
	b.add_child(UI.label("Treatment", 20, UI.TEXT, true))
	var done := p.given.keys().map(func(k: String) -> String: return "Compressions" if k == "cpr" else str(MedicKit.TREAT[k][0]))
	b.add_child(w._words(", ".join(done) if not done.is_empty() else "None yet.", 17, UI.TEXT if not done.is_empty() else UI.MUTED))
	b.add_child(UI.label("Working diagnosis", 20, UI.TEXT, true))
	var f := _flow(b)
	for k: String in causes():
		f.add_child(_b("dx_" + k, crew.cause(k), func() -> void:
			note(k)
			_redo(), i.get("dx", "") == k))


## Hospital or home.
func _next(b: VBoxContainer) -> void:
	var i: Dictionary = t.active.info
	if i.stage == "scene" and not i.on:
		b.add_child(UI.label("Do they need the hospital?", 22, UI.TEXT, true))
		b.add_child(w._words("If they do, bring the stretcher from the back of the ambulance. If they are well, wide awake and their numbers are normal, they can sign and stay.", 17, UI.MUTED))
		_flow(b).add_child(_b("release", "They can stay here", func() -> void:
			t.release()
			w.close()))
	b.add_child(UI.label("Call Millyard General", 22, UI.TEXT, true))
	if i.get("told", "") != "":
		b.add_child(w._words("They know you're coming. %s." % MedicKit.TEAMS[i.told], 17, UI.GREEN))
	else:
		b.add_child(w._words("Tell them who should be waiting at the door.", 17, UI.MUTED))
		var f := _flow(b)
		for k: String in MedicKit.TEAMS:
			f.add_child(_b("team_" + k, MedicKit.TEAMS[k], func() -> void:
				t.call_ahead(k)
				_redo()))
	if i.stage == "aboard":
		b.add_child(UI.label("Go", 22, UI.TEXT, true))
		var f := _flow(b)
		for q: Array in [["hot", "Lights and siren", true], ["cold", "No siren", false]]:
			f.add_child(_b("go_" + q[0], q[1], func() -> void:
				w.close()
				t.transport(q[2]), i.get("told", "") != ""))
		b.add_child(w._words(Keys.fill("Your partner can drive, or close this and drive there yourself. {siren} changes the lights and siren."), 17, UI.MUTED))
