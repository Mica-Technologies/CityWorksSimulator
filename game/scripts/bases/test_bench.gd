class_name TestBench
extends Node3D
## The bench in the signal shop: a whole cabinet with no street behind it. A part that came out of a signal goes into
## its socket here, in place of the bench's own, and does here what it did out there. The cabinet, the controller and
## the monitor are the very ones that stand in the street; what drives past the loops is made up.

const DT := 0.1
const NEED := 30.0                  # seconds a part has to run before the bench says pass or fail
const BUILD := 24.0                 # nearer than this the bench is there
## What the bench can be wired as: [name, the controller, how the signal it is copied from sees its traffic]
const SETUPS := [
	["Shelf controller, loop cards", "shelf", ["loop"]],
	["Rack controller, video cards", "rack", ["bullet", "hybrid", "thermal"]],
	["Shelf controller, radar cards", "shelf", ["radar"]],
	["Rack controller, radio hub card", "rack", ["puck"]],
]
const TRAFFIC := ["no cars", "passing cars", "a car on every loop"]
const NOT_TESTED := ["card", "fl1"]
## What each fault is called when the bench finds it, by part and by what is wrong.
const FAULTS := {
	"controller": {"dead": "doesn't start", "screen": "screen stays blank"}, "monitor": {"dead": "doesn't start"},
	"supply": {"dead": "no 24 volts", "low": "24 volts is low", "tired": "24 volts sags as it warms up"}, "flasher": {"1": "circuit 1 doesn't flash", "2": "circuit 2 doesn't flash", "stuck1": "circuit 1 stays on", "stuck2": "circuit 2 stays on"},
	"relay": {"normal": "no contact in normal", "flash": "no contact in flash", "weld": "contacts are welded"},
	"contactor": {"open": "doesn't pull in"}, "surge": {"short": "burned through, trips the breaker", "dead": "used up"},
	"detector_card": {"dead": "doesn't see the car", "stuck": "calls with no car"}, "evp_card": {"dead": "no answer to TEST"}, "bbs": {"dead": "31 volts, one battery is dead"}, "rail_relay": {"open": "doesn't close"},
	"led": {"dead": "no light", "dim": "less than half the light", "few": "some of its LEDs are out", "part": "a good part of it stays dark", "nocount": "no numbers", "count": "countdown ends too soon"},
}

var signals: Signals
var at := Vector3.ZERO              # the middle of the cabinet's foot
var site: SignalSite                # the signal it thinks it is
var cab: Cabinet3D
var setup_n := 0
var traffic := 1
var yours := {}                     # socket -> the part of the technician's that is in it
var ran := {}                       # socket -> how long it has been on test
var said := ""                      # the last result
var readout: Label3D
var _acc := 0.0
var _t := 0.0


static func make(root: Node, list: Signals, where: Vector3) -> TestBench:
	var b := TestBench.new()
	b.name = "TestBench"
	b.signals = list
	b.at = where
	root.add_child(b)
	return b


## The console beside the cabinet: a readout and three things to work. `p` is the middle of its face, at the foot.
func console(p: Vector3) -> void:
	readout = Label3D.new()
	readout.font = UI.mono_font()
	readout.font_size = 40
	readout.outline_size = 0
	readout.pixel_size = 0.0006
	readout.modulate = Color(0.55, 1.0, 0.70)
	readout.shaded = false
	readout.double_sided = false
	readout.position = p + Vector3(0, 0.17, 0.004)
	readout.visibility_range_end = 6.0
	add_child(readout)
	Usable.make(self, p + Vector3(-0.19, 0.045, 0.02), Vector3(0.16, 0.08, 0.05), func() -> String: return "Bench wiring: %s" % called(setup_n), rewire, "Change it")
	Usable.make(self, p + Vector3(0.0, 0.045, 0.02), Vector3(0.16, 0.08, 0.05), func() -> String: return "Loop simulator: %s" % TRAFFIC[traffic], func() -> void:
		traffic = (traffic + 1) % TRAFFIC.size()
		_say(), "Change it")
	Usable.make(self, p + Vector3(0.19, 0.045, 0.02), Vector3(0.16, 0.08, 0.05), "LED module test leads" if not SignalGear.west() else "Test leads", lamps, func() -> String: return "Test the LED modules you carry" if Kit.carried.any(_is_lamp) else ("Test the batteries you carry" if Kit.carried.any(_by_leads) else ""))
	_say()


## The shop is put away while nobody is near it. A part left on the bench goes back to whoever left it there.
func _exit_tree() -> void:
	Kit.carried.append_array(yours.values())
	yours.clear()


# ---------------------------------------------------------------- the cabinet

## Every cabinet of the Southwest has a rack in it.
static func called(n: int) -> String:
	return SETUPS[n][0].replace("Shelf", "Rack") if SignalGear.west() else SETUPS[n][0]


## A street signal of the right kind to copy, with everything the bench has a socket for.
static func pattern(list: Signals, n: int) -> SignalSite:
	var best: SignalSite = null
	for s in list.sites:
		if s.d.cabinet.kind not in ["nema_p", "rack_west"] or s.sees not in SETUPS[n][2] or s.d.has("rail") or s.d.has("bike"):
			continue
		if best == null or best.evp.is_empty() and not s.evp.is_empty():
			best = s
	return best


func wire(n: int) -> bool:
	var from := pattern(signals, n)
	if from == null:
		return false
	if cab:
		remove_child(cab)
		cab.queue_free()
	setup_n = n
	yours.clear()
	ran.clear()
	said = ""
	var d: Dictionary = from.d.duplicate(true)
	d.id = -1 - n
	d.name = "Test bench"
	d.coordinated = false
	d.style = "galvanized"
	d.cabinet.erase("service")
	d.cabinet.erase("bbs")
	d.cabinet.p = [at.x, at.y, at.z]
	d.cabinet.face = [0.0, 1.0]
	site = SignalSite.new(d, signals.clock)
	site.cab.unit_kind = SETUPS[n][1] if d.cabinet.kind == "nema_p" else "rack"
	site.cab.battery = {}
	site.dusty = false
	site.awake = true
	cab = Cabinet3D.new(site)
	add_child(cab)
	# No generator, no police and no lock in here: the door stands open.
	_strip(["door"])
	cab.set_open(true, true)
	_strip(["papers", "filter"])
	for k: String in cab._parts:
		if k not in NOT_TESTED:
			_socket(k)
	site.ctl.power_up()
	for i in 300:
		_step()
	site.cab.events.clear()
	_say()
	return true


## Takes away what can be used on the outside of a cabinet in the street, and the inside things named.
func _strip(names: Array) -> void:
	for k: String in cab.uses.keys():
		var u: Variant = cab.uses[k]
		if not is_instance_valid(u) or k in names or cab._in == null:
			if is_instance_valid(u):
				(u as Usable).free()
			cab.uses.erase(k)
	if cab._in == null:
		for u: Node in cab.find_children("*", "StaticBody3D", true, false):
			if u is Usable:
				u.free()


## A socket that takes the technician's part in place of the bench's own, and gives it back.
func _socket(k: String) -> void:
	var u: Usable = cab.uses[k]
	var plain: Variant = u.label
	u.hold = 0.8
	u.label = func() -> String: return Usable.say(plain) + _state(k)
	u.second_hint = func() -> String:
		if yours.has(k):
			return "Take your part back"
		return "Put your %s on test" % Kit.low(u.part) if Kit.has(u.part) else ""
	u.second = func() -> void:
		if yours.has(k):
			take_back(k)
		else:
			put_on(k)
	if k.begins_with("det") and site.sees != "loop":
		# There is no street to show. A good card says so; a dead one says nothing.
		u.hint = "See if the card answers"
		u.act = func() -> void: GameState.toast.emit("The card doesn't answer." if site.cab.cards[int(k.substr(3))].bad.has("dead") else "The card answers, and shows the bench's test picture.", "info")


func _state(k: String) -> String:
	if not yours.has(k):
		return ""
	if yours[k].has("tested"):
		return ", yours: %s" % ("good" if yours[k].tested else "bad")
	return ", yours: testing, %d%%" % int(ran[k] / NEED * 100.0)


## Puts a part from the bag into its socket. The one in the hand goes first, then one that came out of a signal.
func put_on(k: String) -> bool:
	var type: String = cab.uses[k].part
	var can := range(Kit.carried.size()).filter(func(n: int) -> bool: return Kit.carried[n].type == type)
	var i: int = can[0] if not can.is_empty() else -1
	for n: int in can:
		if not Kit.carried[n].new:
			i = n
	if Kit.chosen in can:
		i = Kit.chosen
	if i < 0:
		GameState.toast.emit("You have no %s to test." % Kit.low(type), "warn")
		return false
	yours[k] = Kit.carried[i]
	yours[k].erase("tested")
	ran[k] = 0.0
	said = ""
	Kit.carried.remove_at(i)
	Kit.chosen = clampi(Kit.chosen, 0, maxi(0, Kit.carried.size() - 1))
	_fit(k, yours[k].bad.duplicate())
	return true


func take_back(k: String) -> bool:
	if Kit.carried.size() >= Kit.CARRY:
		GameState.toast.emit("Your hands are full. Put something back first.", "warn")
		return false
	Kit.carried.append(yours[k])
	Kit.chosen = Kit.carried.size() - 1
	yours.erase(k)
	ran.erase(k)
	_fit(k, {})
	return true


## The bench starts again after each change, as it does when its power is put back on.
func _fit(k: String, bad: Dictionary) -> void:
	cab._parts[k][1].bad = bad
	for b: String in site.cab.breaker:
		site.cab.breaker[b] = true
	site.cab.reset()
	cab.play("clunk")
	_say()


func rewire() -> void:
	if not yours.is_empty():
		GameState.toast.emit("Take your part off the bench first.", "warn")
		return
	# A city need not have every kind of signal there is to copy.
	for i in range(1, SETUPS.size()):
		if wire((setup_n + i) % SETUPS.size()):
			GameState.toast.emit("Bench wired for: %s." % called(setup_n).to_lower(), "info")
			return
	GameState.toast.emit("Every signal here is wired this way.", "info")


# ---------------------------------------------------------------- running

func _process(delta: float) -> void:
	if site == null:
		var p := GameState.player
		if p and p.global_position.distance_to(at) < BUILD:
			wire(0)
		return
	_acc = minf(_acc + delta, 0.5)
	while _acc >= DT:
		_acc -= DT
		_step()
	for e: String in site.cab.events:
		cab.play("clunk" if e == "breaker" else "relay")
	site.cab.events.clear()
	_t -= delta
	if _t <= 0.0:
		_t = 0.25
		_say()


func _step() -> void:
	for i in site.ctl.detectors.size():
		site.ctl.detectors[i].seen = traffic == 2 or traffic == 1 and fposmod(site.cab.t + i * 1.7, 11.0) < 2.5
	site.tick()
	for k: String in yours:
		if yours[k].has("tested"):
			continue
		ran[k] += DT
		if ran[k] >= NEED:
			_judge(yours[k])


func _judge(item: Dictionary) -> void:
	var why := verdict(item)
	item.tested = why == ""
	said = "PASS" if why == "" else "FAIL: " + why
	GameState.toast.emit("%s: %s." % [Kit.PARTS[item.type][0], "passed. Nothing wrong with it" if why == "" else "failed, " + why], "good" if why == "" else "warn")


## What is wrong with a part, in words. Empty when it is good.
static func verdict(item: Dictionary) -> String:
	if item.bad.is_empty():
		return ""
	var type: String = item.type
	if type == "load_switch":
		var c: String = item.bad.keys()[0]
		var color: String = {"R": "red", "Y": "yellow", "G": "green"}.get(c, "")
		if item.bad[c] == "weak":
			return "output is low, 74 volts"
		return "no %s output" % color if item.bad[c] == "open" else "%s output is stuck on" % color
	if _is_lamp(item):
		if item.bad.get("person", item.bad.get("lamp", "")) != item.bad.get("lamp", "") and "dead" in item.bad.values():
			return "no hand" if item.bad.lamp == "dead" else "no walking person"
		return FAULTS.led.get(item.bad.get("lamp", ""), "faulty")
	var row: Dictionary = FAULTS.get({"controller_rack": "controller", "video_card": "detector_card", "radar_card": "detector_card", "hub_card": "detector_card"}.get(type, type), {})
	return row.get(item.bad.keys()[0], "faulty")


static func _is_lamp(item: Dictionary) -> bool:
	return str(item.type).begins_with("led_") or item.type == "ped_module"


## Batteries have no socket on the bench: the leads tell a good set from a bad one.
static func _by_leads(item: Dictionary) -> bool:
	return _is_lamp(item) or item.type == "bbs"


## The leads on the console: each module that is carried is lit for a moment, and batteries are measured.
func lamps() -> void:
	var any := false
	for item in Kit.carried:
		if _by_leads(item) and not item.has("tested"):
			any = true
			_judge(item)
	if not any:
		GameState.toast.emit(("You have no LED module to test." if not SignalGear.west() else "You have no LED module or batteries to test.") if not Kit.carried.any(_by_leads) else "Those have been tested.", "info")
	_say()


func _say() -> void:
	if readout == null:
		return
	if site == null:
		readout.text = "TEST BENCH"
		return
	var rows := ["TEST BENCH", called(setup_n).to_upper(), "LOOPS: " + TRAFFIC[traffic].to_upper()]
	var on := yours.keys().filter(func(k: String) -> bool: return not yours[k].has("tested"))
	if not on.is_empty():
		rows.append("TESTING %s %d%%" % [str(Kit.PARTS[yours[on[0]].type][0]).to_upper(), int(ran[on[0]] / NEED * 100.0)])
	else:
		rows.append(said.to_upper() if said != "" else "READY")
	readout.text = "\n".join(rows)
