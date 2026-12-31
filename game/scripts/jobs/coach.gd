class_name Coach
extends Node
## The walk-through: an experienced hand at your shoulder. For the call in hand it works out the one
## next thing to do and why, from the state of the signal and what has been done so far, in the order a
## good technician would go. It can be turned on and off at any time. The lessons are practice calls
## with it switched on.
##
## A step is {id, done, do, why, act, know}. `act` is [verb, place, more]: what the hands do, and where.
## `know` is what is learned by it. Places are "cab:<part>", "view:<thing>" and "truck:<thing>".

## id: [title, what it teaches, kind of call]
const QUIET := 90.0                  # seconds to wait for a car that calls for a new light, before recall does it
const LESSONS := {
	"cabinet": ["The cabinet", "What everything in it is for. A signal left in flash after a crash.", "police_flash"],
	"red_fail": ["All flash: a channel with no light", "Reading the monitor, and changing a load switch.", "ls_open"],
	"cvm": ["All flash: the controller is down", "Power, or the controller? Change it and load its program.", "controller_dead"],
	"volts": ["All flash: 24 volts", "Following the power with a meter.", "supply"],
	"wires": ["All flash: load switch or field wire", "They look the same from the monitor. How to tell them apart.", "splice"],
	"dark": ["Dark: a breaker that trips", "Finding a wire on ground.", "ground"],
	"bucket": ["A light out", "Truck, cones and bucket.", "led"],
	"head": ["A broken signal head", "Lowering the old one, and hanging, wiring and aiming the new one.", "head"],
	"timing": ["Yellow too short", "Checking the timing and changing it at the panel.", "yellow"],
	"detection": ["Never get a green", "Loops and detector cards.", "det_card"],
	"preempt": ["Railroad preemption", "The wire between a crossing and a signal, and what a broken one does.", "rail_stuck"],
	"pole": ["Pole down", "Making it safe, clearing it and setting a new one.", "pole"],
	"hybrid": ["The crosswalk beacon that rests dark", "Reading a hybrid beacon through its round, and giving people more time to cross.", "ped"],
	"beacon_power": ["A dark school beacon", "It makes its own power. Panel, battery and controller, with a meter and a ladder.", "sz_battery"],
	"beacon_clock": ["A school beacon's clock", "An hour off, at both ends of the zone. Reading the controller and setting it right.", "sz_clock"],
	"rapid": ["A crossing whose posts don't agree", "Two posts that talk by radio, and one on the wrong channel.", "rb_link"],
	"flasher": ["The flasher over the stop signs", "A light that should blink and doesn't. Finding out why with a meter.", "fl_solid"],
}


## The lessons by the names their parts have here, and those about hardware only this map has.
static func all() -> Dictionary:
	if not SignalGear.west():
		return LESSONS
	var out := {}
	var l := LESSONS.merged(SignalGear.LESSONS)
	for id: String in l:
		out[id] = [SignalGear.say(l[id][0]), SignalGear.say(l[id][1]), l[id][2]]
	return out


## Those that can be had at one of these signals: a city without a railroad beside a signal has none about it.
## The lessons that this map has a place for.
static func here(sites: Array) -> Dictionary:
	var out := {}
	var l := all()
	for id: String in l:
		if Roadside.of_kind(l[id][2]):
			if not Roadside.fit_for(l[id][2]).is_empty():
				out[id] = l[id]
		elif sites.is_empty() or sites.any(func(s: SignalSite) -> bool: return fits(id, l[id][2], s)):
			out[id] = l[id]
	return out


## A hybrid beacon has a lesson of its own. The others are about signals at corners.
static func fits(id: String, kind: String, s: SignalSite) -> bool:
	return Jobs.suits(kind, s) and Hybrid.is_one(s.d) == (id == "hybrid")


## What gave each fault away, in a sentence or two.
const TELLS := {
	"stop_time": "The monitor was happy and the signal was not in flash, but the controller's status page said STOP TIME: its timers were being held. The switch on the door does that.",
	"police_flash": "The monitor said LOCAL FLASH. That means no fault at all: a switch was calling for flash. The one on the door was normal, which left the police panel.",
	"police_off": "The monitor and the controller were both running, so there was power. Only the lamps had none, and the police SIGNALS switch is the one that cuts just the lamps.",
	"controller_off": "CVM FAULT means the controller isn't reporting healthy. Its screen was dark with 120 volts in the cabinet, and its switch was off.",
	"controller_dead": "CVM FAULT means the controller isn't reporting healthy. The cabinet had 120 volts and the controller's switch was on, so the controller itself was dead.",
	"card": "The monitor spelled it out: PROGRAM CARD. Without the card it doesn't know which greens can be on together, so it won't let the signal run.",
	"card_dirty": "The monitor said NOT SEATED about a card that was in all the way. It can only tell that it can't read the card, and dirty contacts look the same to it as an empty slot.",
	"card_wrong": "The monitor called a conflict between two greens that belong together here, and both had been asked for. It was going by the card in its face, and the number on that card was another signal's.",
	"door_flash": "The monitor said LOCAL FLASH, so nothing had tripped and a switch was calling for it. It was the technician's own, inside the cabinet.",
	"police_manual": "The monitor was happy and the controller was running, but its status page said MANUAL CONTROL. It was waiting for an officer to press the hand button, and the officer had gone.",
	"breaker": "There was power at MAIN and none past SIGNAL. No field wire read low to ground, and the breaker held when it was turned on. The surge that tripped it was long over.",
	"transfer": "The street had power and the cabinet's own line had none. Between the two sits the transfer switch, and it was still on GEN with no generator there.",
	"power_dip": "The monitor had stored low line voltage and no fault of the signal's own, and the controller's log said POWER UP at the same time. A signal that loses its power for a moment starts again in flash. This one did what it should.",
	"walk_short": "The database check showed a walk of 4 seconds. People need about 7 to see it and step off the curb.",
	"ped_recall": "There was a walk call with nobody at the curb, but the button's terminal had its full voltage, so no button was held in. The call came from the program: RECALL.",
	"free_run": "The clock was right and the plan was good, but the controller wasn't following either. Its MODE said FREE, so it ran on its own and ignored its neighbors.",
	"max_recall": "The status page showed an M for the side street where a waiting car would show a D. The detectors were fine. The program itself was asking for the longest green there is.",
	"omit": "The lamps, the detector and the timing were all good. The controller had been told never to serve that phase.",
	"passage": "The green ended on GAP with cars still coming. Each car only added half a second, and the timing sheet gives it more.",
	"ls_open": "RED FAIL named a channel with no light on it. The controller had asked for a color and nothing reached the terminals. The load switch is the part between the two.",
	"ls_short": "The monitor saw a green the controller never asked for. With the field wires lifted it still tripped, so the voltage came from inside the cabinet: the load switch.",
	"supply": "24V in the monitor's message is the cabinet power supply. 120 volts went in and nothing came out.",
	"monitor": "A dead monitor puts the signal in flash and stores nothing. Its screen was blank while the controller beside it was running, so it had power and wasn't using it.",
	"contactor": "RED FAIL on every channel at once. Load switches don't all fail together, so it had to be the one part that feeds them all: the signal bus contactor.",
	"surge": "There was power at the line but none past MAIN, and MAIN wouldn't hold with every other breaker off. The surge protector sits right behind it, and its window had turned red.",
	"splice": "The monitor saw two colors joined. With that channel's field wires lifted the signal ran, so the problem was out in the street: a wet splice in the handhole.",
	"ground": "The breaker held in flash and tripped when one street got its green. With it open, the meter found that street's green wire at almost no ohms to ground.",
	"flasher": "Everything ran, and in flash half the lights were dark. One lamp on the flasher never blinked. Each of its two circuits feeds half of the signal, so half the flasher was dead.",
	"relay_flash": "Both lamps on the flasher blinked, so it was good, and yet two channels were dark in flash. Those two share one flash transfer relay, and nothing else.",
	"relay_open": "RED FAIL on two channels at once, and the controller had asked for both reds. Two load switches don't fail in the same second. What those two channels share is one flash transfer relay.",
	"supply_weak": "The monitor had stored one 24 volt fault after another, and each cleared itself. The supply gave its 24 volts cold and sank below 20 as it warmed up.",
	"walk_led": "The rest of the walk signals on that phase worked, so the load switch and the wires were good and one module was dead.",
	"walk_half": "One half of it still lit, so the signal had power and its own module was bad. The hand and the walking person are two lights in one module.",
	"count_dark": "The hand flashed and the numbers beside it stayed dark. Nothing in the cabinet runs the numbers: they come from the module itself.",
	"count_wrong": "The controller's time to cross was right, and the numbers ran out before it. The module counts by itself, and this one counted wrong.",
	"led": "The other lights on the same circuit still worked, so the circuit was good and one module was dead.",
	"led_part": "The light still came on, and the monitor had stored nothing: it only checks for voltage, and the voltage was right. LEDs hang on strings, and some of the strings in this module had died.",
	"relamp": "Nothing had failed. An LED needs about a tenth of the power of a bulb, lasts for years, and doesn't look lit when the low sun shines into it.",
	"housings": "Nothing had failed yet. Once the paint is gone the housing goes next, and then the lens falls out. Beside the old one, the new one could prove itself first.",
	"masts": "Nothing had fallen yet. But a mast arm is held up by its weld, and once that begins to crack, the wind does the rest.",
	"borders": "Nothing had failed. At night, or in a power failure, headlights light up the border and drivers can still see where the signal is.",
	"relamp_all": "Nothing had failed. An LED needs about a tenth of the power of a bulb, lasts for years, and doesn't look lit when the low sun shines into it.",
	"turned": "The timing and the lights were right. The head was pointing at the wrong street.",
	"head": "The timing was right and the wires were good. The housing itself was broken, and no module or bolt mends that. It takes a new head, the same as the old one.",
	"walk_head": "The timing was right and the wires were good. The box itself was broken, and no module mends that. It takes a new one.",
	"button_dead": "Pressing it brought no call. The voltage was there at the button and didn't drop when it was pressed, so the wire was good and the contact wasn't.",
	"button_wire": "The cabinet sent out its voltage for the buttons, and none of it got to this one. The button itself was fine.",
	"button_stuck": "The PED CALL row showed a call all the time, with nobody at the button. The voltage only came back with that button's wire off.",
	"clock": "The plan for each time of day was right. The controller's clock was wrong, so it ran them at the wrong hours.",
	"yellow": "The controller's own database check showed a yellow and red shorter than the speed and the width of the crossing need.",
	"ped": "The database check showed less clearance time than the crossing's length divided by 3.5 feet a second.",
	"bike_min": "The database check showed a green too short for a rider to push off and get to the far side.",
	"split": "The arrow always ended on MAX, and that maximum was far below the timing sheet in the door.",
	"det_card": "Cars stood on the loop and the card's light never came on.",
	"loop": "One detector light never went out with the lane empty, while the other light on the same card worked. That's a broken loop. The controller now ignores it and serves the phase every cycle until the road can be cut.",
	"cam_dead": "The card said VIDEO LOSS and held a call on every zone of one street. The other cards had good pictures, so it was that one camera and not the rack.",
	"cam_dirty": "There was a picture, but it was gray and smeared. A card that can't tell a car from the road holds a call, so the street got a green every time.",
	"cam_aim": "The picture was sharp and showed the wrong place. A card that sees nothing in its zones never calls, so that street never got a green.",
	"zones": "The picture was good and the cars were beside the boxes, not in them. Nothing on the arm was wrong. The zones needed to be redrawn.",
	"fish_dead": "Every phase called at once. One camera covers the whole intersection here, so when it dies every street gets a call.",
	"radar_aim": "The radar tracked cars well, but its dots ran beside the lanes on the plan. It was aimed a little to one side.",
	"radar_dead": "NO DATA on one card and good tracks on the others: that one unit was dead, and its card held a call.",
	"puck_flat": "One line of the hub's list was red: 2.3 volts, last heard eleven days ago. The lane beside it worked.",
	"puck_hub": "Every sensor went quiet in the same minute. They don't all die at once, but the hub that listens to them can.",
	"evp_dead": "The card's own power light was dark, and TEST on its face did nothing. The detectors on the arms have no other way to call.",
	"evp_stuck": "The card showed a call for one phase with no engine on the street. The others on the same card were quiet, so the card was good and that one detector was bad.",
	"rail_stuck": "The controller said TRAIN with no train. The railroad's own circuit had 24 volts on it, so the railroad was saying there wasn't one. The relay between them had dropped out.",
	"rail_short": "The track green was 3 seconds. A queue from the stop line back over the track needs a lot longer than that to get moving and get clear.",
	"pole": "The pole was on the ground, and its wires could still be live. The breaker comes first, then the saw.",
}

var game: Game
var on := false
var lesson := ""
var step := {}                      # the step to do now; empty when there is nothing to say
var known: Array[String] = []       # what has been worked out so far
var _seen := {}
var _job := {}
var _here := false                  # at the signal, until they are a good way off again
var _off := false                   # a way off from the cabinet
var _side := 1.0                    # the side of the truck the mark is on
var _n := 0                         # deeds looked at
var _t := 0.0
var _fault := ""
var _fault_ch: Array = []
var _was_on := false                # the player has turned the signal breaker on
var _held := -1.0                   # since when it has run with field wires lifted
var _sheet: Dictionary = {}         # the approved timing
var _watched := -1.0                 # since when the new lights are waited for, by the cabinet's clock
var _plan: Array = []


func _ready() -> void:
	GameState.paper.connect(func(_s: SignalSite) -> void: _seen.paper = true)
	on = GameState.walk


func turn(yes: bool) -> void:
	on = yes
	if lesson == "":
		GameState.walk = yes
		GameState.save_settings()
	refresh()
	game.hud._t = 0.0


## Marks a step that only had to be read.
func go_on() -> void:
	if on and not step.is_empty() and step.act[0] == "read":
		_seen[step.id] = true
		refresh()
		game.hud._t = 0.0


func _process(delta: float) -> void:
	var j := game.jobs.active
	if not is_same(j, _job):
		_job = j
		_seen = {}
		_here = false
		_n = 0
		_fault = ""
		_fault_ch = []
		_was_on = false
		_held = -1.0
		_sheet = {}
		_watched = -1.0
		known = []
		step = {}
		if j.is_empty():
			lesson = ""
			on = GameState.walk
	if j.is_empty() or not game.started:
		return
	_watch()
	_t -= delta
	if _t <= 0.0:
		_t = 0.15
		refresh()


## Notes what the player has seen and done, whether or not the walk-through is on.
func _watch() -> void:
	if not _job.site is SignalSite:
		if game.player.reading != "" and game.player.target and game.player.target.info.has("point"):
			_seen["v:" + Usable.say(game.player.target.info.point)] = true
		return
	var s: SignalSite = _job.site
	var c := s.cab
	var pl := game.player
	for i in range(_n, _job.deeds.size()):
		var d: Array = _job.deeds[i]
		match d[0]:
			"looked": _seen["look:" + str(d[1]).trim_suffix("_rack")] = true
			"monitor_help": _seen["look:monitor"] = true
			"found", "pressed": _seen[d[0]] = true
			"reset":
				if not c.lifted.is_empty():
					_seen.tried = true
					_held = -1.0
			"breaker":
				if d[1][0] == "main" and d[1][1]:
					_seen.main_tried = true
				if d[1][0] == "signal":
					_was_on = d[1][1]
	_n = _job.deeds.size()
	if Hybrid.is_one(s.d):
		HybridJobs.see(self, s)
	if c.fault != "":
		_fault = c.fault
		_fault_ch = c.fault_ch.duplicate()
	# Tripping counts once the player has turned it on: that it went before they came tells nobody anything.
	if _was_on and not c.breaker.signal:
		_was_on = false
		_seen.tripped = true
	if _seen.has("tried"):
		if c.m_state == Cabinet.M_FAULT:
			_seen.still = true
		if not c.healthy() or c.lifted.is_empty():
			_held = -1.0
		elif _held < 0.0:
			_held = c.t
		elif c.t - _held > 8.0:
			_seen.held = true
	if pl.reading != "" and pl.target and pl.target.info.has("probe"):
		var p: String = pl.target.info.probe.call()
		_seen["v:" + p] = true
		if p.begins_with("field:") and c.filtered_v() < 80.0:
			_seen["ohm:" + p] = true
	if pl.reading != "" and pl.target and pl.target.info.has("point"):
		var at := Usable.say(pl.target.info.point)
		_seen["v:" + at] = true
		if at.begins_with("button:") and s.unhooked.has(int(at)):
			_seen["loose:" + at] = true
	var cab := _cab()
	if cab and _near_ctl():
		_seen["page:" + cab.panel.path] = true


func _cab() -> Cabinet3D:
	return game.signals.cabs.get(_job.site.id)


func _view() -> SiteView:
	return game.signals.views.get(_job.site.id)


func _near_ctl() -> bool:
	var u := game.player.close_up
	return u != null and is_instance_valid(u) and u.part.begins_with("controller")


func refresh() -> void:
	step = {}
	known = []
	if not on or _job.is_empty() or game.jobs.active.is_empty():
		return
	_plan = []
	_make()
	for q: Dictionary in _plan:
		if not q.done:
			step = q
			return
		if q.know != "":
			known.append(q.know)


## Where the step's place is in the world, or null.
func where() -> Variant:
	if step.is_empty() or _job.is_empty():
		return null
	var at: Variant = place(step.act[1]) if step.act.size() > 1 and str(step.act[1]) != "" else null
	if at != null or step.act[0] == "report":
		return at
	if step.act[0] == "go" or not _here or _cab() == null:
		return _job.site.at + Vector3(0, 1.4, 0)
	# A step with no place, from a way off: to the cabinet, where the work begins.
	var c: Variant = place("cab:door")
	_off = c != null and game.player.global_position.distance_to(c) > (18.5 if _off else 25.0)
	return c if _off else null


func place(id: String) -> Variant:
	var kind := id.get_slice(":", 0)
	var rest := id.trim_prefix(kind + ":")
	if kind == "cab":
		return _cab().point(rest) if _cab() else null
	if not _job.site is SignalSite and kind == Roadside.of(_job.site).PLACE:
		return Roadside.of(_job.site).point(_job, rest)
	if kind == "view":
		return _view().point(rest) if _view() else null
	if rest == "bag":
		return game.bikes.bike.global_position + Vector3(0, 0.9, 0)
	if rest == "bins":
		var tr := game.truck
		# The side they are on, and not the other as soon as they pass behind it.
		var x := tr.to_local(game.player.global_position).x
		if absf(x) > 0.5:
			_side = signf(x)
		return tr.global_transform * Vector3(1.12 * _side, 1.25, 1.2)
	if rest == "spot":
		return _spot + Vector3(0, 1.4, 0)
	return game.truck.global_transform * Vector3(0, 1.2, 3.75)


## The line that says which key does it.
func how() -> String:
	if step.is_empty():
		return ""
	var pl := game.player
	var verb: String = step.act[0]
	var id: String = step.act[1] if step.act.size() > 1 else ""
	if verb == "read":
		return "{go_on}  continue"
	if pl.close_up and is_instance_valid(pl.close_up):
		var mine := id.begins_with("cab:ctl") and _near_ctl() or id.begins_with("cab:mmu") and pl.close_up.part == "monitor" or id.begins_with("sz:key") or id.begins_with("st:key")
		if not mine and verb != "wait":
			return "{step_back} to step back first"
	if not pl.perch.is_empty() and verb in ["fetch", "order", "cones", "drive"]:
		return "{down} to come down first"
	match verb:
		"use": return "Point at it, {use}" if pl.close_up == null else "Click it"
		"look": return "Point at it, {use} to look closely"
		"hold": return "Point at it, hold {work}"
		"unhook": return "{meter} for the meter, then point at it and hold {work}"
		"meter": return "{meter} for the meter, then point at it"
		"key": return "Click the key, or use the keyboard"
		"fetch" when id == "truck:bag": return "Point at the bike, hold {work}"
		"fetch", "order", "drive", "cones": return "" if pl.truck else "Point at it, {use}"
		"lower": return "{down}"
		"zones": return "Point at the card, {use}"
		"report": return "{tablet}"
	return ""


# ---------------------------------------------------------------- building the list

func _add(id: String, done: bool, act: Array, do: String, why := "", know := "") -> void:
	if _job.site is SignalSite and Hybrid.is_one(_job.site.d):
		var other := HybridJobs.says(_job.kind, id, int(_job.info.get("phase", 0)))
		if not other.is_empty():
			do = do if other[0] == "" else other[0]
			why = other[1]
			know = other[2] if other.size() > 2 else know
	if SignalGear.west():
		var here: Array = SignalGear.STEPS.get(id, ["", ""])
		do = SignalGear.say(do if here[0] == "" else here[0])
		why = SignalGear.say(why if here[1] == "" else here[1])
		know = SignalGear.say(know)
	_plan.append({"id": id, "done": done, "act": act, "do": do, "why": why, "know": know})


## Something to read and think about.
func _read(id: String, at: String, do: String, why: String, know := "") -> void:
	_add(id, _seen.has(id), ["read", at] if at != "" else ["read"], do, why, know)


func _make() -> void:
	if not _job.site is SignalSite:
		Roadside.of(_job.site).steps(self)
		return
	var s: SignalSite = _job.site
	var pl := game.player
	var far := Vector2(s.at.x - pl.global_position.x, s.at.z - pl.global_position.z).length()
	_here = far <= 90.0 * (CrewCoach.SLACK if _here else 1.0)
	if not _here or _cab() == null:
		_add("go", false, ["go"], "Go to %s." % s.d.name, "The box at the top left shows how far and which way. You can skip the drive from the tablet ({tablet}).")
		return
	if _job.kind == "inspect":
		_inspect(s, s.cab)
		if _plan.all(func(q: Dictionary) -> bool: return q.done):
			_finish(s, s.cab)
		return
	if game.jobs.mended(_job) and s.dead_lamps().is_empty() and s.fallen.is_empty() and Jobs._parts_in(s.cab):
		for pj: int in s.unhooked:
			_add("hook", false, ["unhook", "view:button:%d" % pj], "Hook this button's wire back up.", "Until then nobody can call the walk with it.")
		if _job.info.has("lamps"):
			_new_lights()
		_shine(s)
		_finish(s, s.cab)
		return
	if lesson == "cabinet":
		_read("walk", "cab:door", "Walk with {move}, look with {look_with}, {run} to run.", "The orange ring shows where to go or what to touch. {coach} hides and shows this help. The checklist on the left shows what's needed before you can close the call.")
	if lesson == "hybrid":
		HybridJobs.read_round(self)
	call("_" + _job.kind, s, s.cab)
	_put_back(s.cab)


func _street(ph: int) -> String:
	for a: Dictionary in _job.site.approaches:
		if int(a.phase) == ph:
			return "%s %s" % [a.street, a.bound]
	return "phase %d" % ph


func _open() -> void:
	var cab := _cab()
	_add("open", cab.open, ["use", "cab:door"], "Open the cabinet.", "It takes the %s. If you're holding a different key, press {next_key} to switch." % Kit.key_name(cab._l.key))
	if lesson == "cabinet" and _job.kind == "police_flash":
		_tour()


func _tour() -> void:
	_read("t_ctl", "cab:ctl", "This is the controller.", "The brain. It counts out green, yellow and red, listens for cars and buttons, and asks for lights. It never touches the 120 volts that feed the lamps.")
	_read("t_ls", "cab:ls2", "These are the load switches.", "The muscle. Each one is a channel: it takes the controller's small signal and switches 120 volts to the red, yellow and green of one movement. When one fails, that movement goes wrong.")
	_read("t_mmu", "cab:mmu", "This is the malfunction monitor.", "The watchdog. It reads the voltage on every lamp circuit. If two crossing greens come on, or a movement has no light at all, it takes over from the controller and puts the signal in flash. It remembers why, so always read it first.")
	_read("t_fl", "cab:fl0", "This is the flasher. The clear boxes below are the flash transfer relays.", "In flash the relays drop out and connect the lamps to the flasher instead of the load switches. That way flash still works when the controller is dead.")
	_read("t_sup", "cab:supply", "This is the cabinet power supply.", "It makes the 24 volts that the controller, the load switches and the detectors talk with. Without it you only get flash.")
	_read("t_brk", "cab:breaker:signal", "These are the breakers.", "MAIN feeds everything. SIGNAL feeds the lamps, the controller and the monitor. Power runs from here through the contactor to the load switches, and from them to the street.")
	_read("t_term", "cab:terms", "These are the field terminals.", "Every wire to the street lands here, three to a channel. This is the dividing line: if the voltage is right here and the light is wrong, the problem is outside.")
	_read("t_det", "cab:det1", "These are the detector cards.", "Each one watches two loops of wire in the road. A light comes on when a car is over the loop.")
	_read("t_door", "cab:sw:SIGNALS", "And the switches on the door.", "CONTROLLER turns it on and off. STOP TIME freezes it. SIGNALS puts it in flash by hand. The papers below are the signal plan, the approved timing and the log book.")


func _look_mmu(do := "Read the monitor before you touch anything.", why := "It stored what tripped it. RESET would wipe that out, and you'd lose the reason.") -> void:
	_add("mmu", _seen.has("look:monitor"), ["look", "cab:mmu"], do, why)


func _power(know := "120 volts at the SIGNAL breaker, so the cabinet has power.") -> void:
	_add("power", _seen.has("v:filtered"), ["meter", "cab:breaker:signal"], "Meter the SIGNAL breaker.", "Before you blame a part, make sure it has power. About 120 volts means power is getting this far.", know)


func _item(id: String) -> Dictionary:
	var c: Cabinet = _job.site.cab
	if id.begins_with("ls"): return c.ls[int(id)]
	if id.begins_with("ftr"): return c.ftr[int(id)]
	if id.begins_with("det"): return c.cards[int(id)]
	return {"evp": c.evp, "link": c.link, "fl0": c.flasher, "supply": c.supply, "ctl": c.unit, "mmu": c.mmu, "contactor": c.contactor, "surge": c.surge, "bbs": c.bbs}[id]


func _fetch(type: String, done: bool, many := "") -> void:
	var have := Kit.carried.any(func(k: Dictionary) -> bool: return k.type == type and k.new)
	var name_: String = Kit.low(type)
	if not have and not done and Kit.carried.size() >= Kit.CARRY - 1:
		_add("room", false, ["fetch", "truck:bins"], "Put something back in the truck.", "You're carrying too much. You need room for %s and the old one." % Kit.an(name_))
	if BikeBag.has(type) and not have:
		_add("fetch", done, ["fetch", "truck:bag", type], "Take the new %s out of the bike's supply bag." % name_, many)
		return
	_add("fetch", have or done, ["fetch", "truck:bins", type], "Get a new %s from the parts bins on the truck." % name_, many)


func _change(id: String, type: String, why: String, safe := "The signal is in flash, so nothing on the street changes.") -> void:
	var item := _item(id)
	var good: bool = item.in and item.bad.is_empty()
	var name_: String = Kit.low(type)
	_fetch(type, good, why)
	_add("pull", not item.in or good, ["hold", "cab:" + id], "Pull the old %s out." % name_, safe)
	_add("fit", good, ["hold", "cab:" + id], "Put the new one in the empty socket.")


## Anything else that was pulled and left out.
func _put_back(c: Cabinet) -> void:
	for i in range(1, 17):
		if c.used[i] and not c.ls[i].in:
			_missing("ls%d" % i, "load_switch")
	for i in range(1, 7):
		if not c.ftr[i].in:
			_missing("ftr%d" % i, "relay")
	for i in range(1, 9):
		if not c.cards[i].in:
			_missing("det%d" % i, _job.site.card_part())
	for q: Array in [["fl0", "flasher"], ["supply", "supply"], ["ctl", "controller_rack" if c.unit_kind == "rack" else "controller"], ["mmu", "monitor"], ["contactor", "contactor"], ["surge", "surge"], ["evp", "evp_card"], ["link", "rail_relay"]]:
		if not _item(q[0]).in:
			_missing(q[0], q[1])
	if not c.bbs.in:
		_missing("bbs", "bbs")
	if c.bypass:
		_add("bbs_on", false, ["use", "cab:bypass"], "Turn the backup's switch back to NORMAL.", "In BYPASS the batteries can't help when the power goes out.")
	if not c.mmu.card:
		_add("card_in", false, ["hold", "cab:card"], "Reseat the monitor's program card.")


func _missing(id: String, type: String) -> void:
	var name_: String = Kit.low(type)
	if id != "bbs":
		_open()
	if not Kit.has(type):
		_add("fetch", false, ["fetch", "truck:bins", type], "Get a %s from the truck." % name_, "One was pulled, and its socket is still empty.")
	_add("back", false, ["hold", "cab:" + id], "Put the %s back in its socket." % name_)


# ---------------------------------------------------------------- the controller's keys

## Looks at the controller from close up, then the way to a page, key by key.
func _page(id: String, name_: String, do: String, why: String, know := "") -> void:
	var p := _cab().panel
	var page: String = p.places()[name_]
	var done := _seen.has("page:" + page)
	var act := _key(page, "", "")
	_add(id, done, act, do, _booting(act, why), know)


## The next key toward a page, a field on it and a value in it.
func _key(page: String, field: String, want: String) -> Array:
	var cab := _cab()
	var p := cab.panel
	if not _near_ctl():
		return ["look", "cab:ctl"]
	if _job.site.ctl.state == Controller.BOOT:
		return ["wait", "cab:ctl"]
	var k := ""
	if p.path != page:
		k = page[p.path.length()] if p.path.length() < 2 and page.begins_with(p.path) else "MAIN"
	elif field != "":
		var at := -1
		for i in p._f.size():
			if p._f[i].name == field:
				at = i
		if at < 0:
			k = "PAGE"
		else:
			var f := p._f[clampi(p.cursor, 0, p._f.size() - 1)]
			var g := p._f[at]
			if f.r != g.r:
				k = "DOWN" if g.r > f.r else "UP"
			elif p.cursor != at:
				k = "RIGHT" if at > p.cursor else "LEFT"
			elif g.kind in ["act", "flag", "pick"] or p.typed == want:
				k = "ENTER"
			elif want.begins_with(p.typed):
				k = want[p.typed.length()]
			else:
				k = "CLEAR"
	return ["key", "cab:ctl/" + k] if k != "" else ["read", "cab:ctl"]


func _enter(id: String, page: String, field: String, want: String, done: bool, do: String, why: String, know := "") -> void:
	var act := _key(_cab().panel.places()[page], field, want)
	if not done and act[0] == "key":
		why = "Next key: %s.  %s" % [_cab().key_name(act[1].get_slice("/", 1)), why]
	_add(id, done, act, do, _booting(act, why), know)


func _booting(act: Array, why: String) -> String:
	return "It's running its self test. The keys will work in a few seconds.  " + why if act[0] == "wait" else why


# ---------------------------------------------------------------- truck and bucket

func _reach(at: Vector3, what: String, else_ := "") -> void:
	var tr := game.truck
	if tr.kind == "crew":
		tr.too_high = at
		_add("reach", false, ["drive", "truck:bins"], "Get the bucket truck.", "The pickup doesn't have a bucket. On the Jobs page you can have the bucket truck brought, or swap at the shop.")
		return
	var there := tr.can_reach(at)
	if not there:
		_find_spot(at)
	var marked: bool = not there and _spot.is_finite()
	_add("reach", there, ["drive", "truck:spot" if marked and game.player.truck else "truck:bins"], "Bring the truck within 40 feet of the %s." % what, "Get in at the cab door. {drive} to drive and brake, {jump} to stop. The boom has to reach it." + (" The marker shows a good place, where the bucket hangs over as little traffic as possible." if marked else "") + else_)
	_add("cones", tr.cones, ["cones", "truck:cones"], "Set out the cones.", "They are at the back of the truck. Working over traffic without cones is how people get hurt, and it costs you points.")


var _spot := Vector3.INF             # where to park for `_spot_for`
var _spot_for := Vector3.INF


## Looks for it once, as soon as the player is near enough that the lanes there are known.
func _find_spot(at: Vector3) -> void:
	if _spot_for.distance_to(at) < 0.5 or game.truck.cones or game.player.global_position.distance_to(at) > 90.0:
		return
	_spot_for = at
	_spot = Vector3.INF
	var q := await BucketSpot.find(game.truck, at, game.before(at), game.get_tree(), 0.3)
	if not q.is_empty() and _spot_for == at:
		_spot = q[0]


func _up(hi: int) -> void:
	var up: bool = not game.player.perch.is_empty() and game.player.perch.at.distance_to(_view().head_at[hi]) < 3.0
	_add("up", up, ["use", "view:head:%d" % hi], "Go up in the bucket.", "Point at the signal head from the ground and press {use}.")


# ---------------------------------------------------------------- the faults that flash

func _police_flash(_s: SignalSite, c: Cabinet) -> void:
	var cab := _cab()
	_read("see", "view:near", "Look at the signal.", "Every light flashes, yellow for one street and red for the other, or red all around. That's flash: something took the signal away from the controller. On every flash call, the question is what.")
	_open()
	_look_mmu()
	_read("means", "cab:mmu", "It says LOCAL FLASH, and no fault.", "If the monitor had tripped, it would give the reason. LOCAL FLASH means a switch is calling for flash. Somebody left one on.", "LOCAL FLASH: no fault. A switch is calling for it.")
	_read("inside", "cab:sw:SIGNALS", "This switch on the door says AUTO.", "SIGNALS is the technician's own flash switch. It's in the normal position, so it isn't this one. There's one more: the police have their own small panel on the outside of this door.", "The technician's flash switch is normal.")
	_add("pol", cab.police_open or not c.sw.police_flash, ["use", "cab:police"], "Open the little police door on the outside.", "It has its own key, the police panel key.")
	_add("fix", not c.sw.police_flash, ["use", "cab:police:FLASH"], "Switch FLASH back to AUTO.", "An officer put it in flash to work a crash, and nobody switched it back.")


func _door_flash(_s: SignalSite, c: Cabinet) -> void:
	_read("see", "view:near", "Look at the signal.", "Every light flashes. Something took the signal away from the controller, and the question is what.")
	_open()
	_look_mmu()
	_read("means", "cab:mmu", "It says LOCAL FLASH, and no fault.", "If the monitor had tripped, it would give the reason. LOCAL FLASH means a switch is calling for flash.", "LOCAL FLASH: no fault. A switch is calling for it.")
	_add("fix", not c.sw.flash, ["use", "cab:sw:SIGNALS"], "This switch says FLASH. Put SIGNALS back on AUTO.", "It's the technician's own flash switch. Somebody worked in here, put the signal in flash first, as you should, and then forgot about it.")


func _police_manual(_s: SignalSite, c: Cabinet) -> void:
	_read("see", "view:near", "Watch the signal.", "It isn't flashing and it isn't dark. One street has its green, and it never moves on.")
	_open()
	_look_mmu("Read the monitor.", "Always first, even when it isn't flashing.")
	_read("means", "cab:mmu", "It says MONITOR OK.", "What the street sees is safe, it just doesn't change. Changing is the controller's job, so look there.", "The monitor is happy.")
	_page("status", "status", "Open the controller's status page.", "It shows what each ring is doing right now.")
	_read("hand", "cab:ctl", "It says MANUAL CONTROL.", "The police can run a signal by hand: each press of a button on a cord moves it on by one step. The controller is waiting for that press.", "MANUAL CONTROL: the controller is waiting for somebody's hand button.")
	_add("pol", _cab().police_open or not c.sw.police_manual, ["use", "cab:police"], "Open the little police door on the outside.", "It has its own key, the police panel key.")
	_add("fix", not c.sw.police_manual, ["use", "cab:police:CONTROL"], "Switch CONTROL back to AUTO.", "The officer directed traffic from here, and left without giving it back.")


func _controller_off(_s: SignalSite, c: Cabinet) -> void:
	_cvm()
	_add("fix", c.sw.controller, ["use", "cab:sw:CONTROLLER"], "The CONTROLLER switch on the door is OFF. Turn it on.", "There's power, but the controller isn't getting it. This switch is the only thing between them, and somebody left it off.")


func _cvm() -> void:
	_read("see", "view:near", "Look at the signal.", "All flash. The monitor, a switch or a dead controller could do this, and they all look the same from the street.")
	_open()
	_look_mmu()
	_read("means", "cab:mmu", "It says CVM FAULT.", "CVM is the controller voltage monitor: a line the controller holds steady while it's healthy. It has dropped out. So the lamps, the load switches and the wires are not the problem. The controller is off, has no power, or has failed. Three things to tell apart.", "CVM FAULT: the controller isn't reporting healthy.")
	_add("ctl", _seen.has("look:controller"), ["look", "cab:ctl"], "Look at the controller.", "Is its screen lit?", "The controller's screen is dark.")
	_power()


func _controller_dead(s: SignalSite, c: Cabinet) -> void:
	_cvm()
	_read("switch", "cab:sw:CONTROLLER", "Its switch on the door is ON.", "It has power, it's switched on, and it still does nothing. That leaves the controller itself. Only change it once you've ruled out the other two, like you just did.", "Its switch is on. So the controller itself is dead.")
	_change("ctl", "controller_rack" if c.unit_kind == "rack" else "controller", "Take the same type this cabinet has. Shelf and rack units don't swap.")
	_enter("load", "load", "LOAD NOW", "", s.ctl.loaded(), "Load this signal's program from the data key.", "A brand new controller knows nothing about this street: no phases, no timing.", "New controller, with this signal's own timing in it.")


func _card(_s: SignalSite, c: Cabinet) -> void:
	_read("see", "view:near", "Look at the signal.", "All flash. It started right after somebody worked in the cabinet. Keep that in mind.")
	_open()
	_look_mmu()
	_read("means", "cab:mmu", "It says PROGRAM CARD, NOT SEATED.", "The card tells the monitor which greens can be on together at this intersection. With no card it can't tell what's safe, so it only allows flash.", "PROGRAM CARD: the monitor can't read its card.")
	_add("fix", c.mmu.card, ["hold", "cab:card"], "Push the card all the way in. It's on the front of the monitor, low on the right.", "It's sticking out of its slot.")


func _card_dirty(_s: SignalSite, c: Cabinet) -> void:
	_read("see", "view:near", "Look at the signal.", "All flash, and somebody has been in the cabinet.")
	_open()
	_look_mmu()
	_read("means", "cab:mmu", "It says PROGRAM CARD, NOT SEATED.", "The card tells the monitor which greens can be on together at this intersection. When it can't read the card, it only allows flash.", "PROGRAM CARD: the monitor can't read its card.")
	_read("in", "cab:card", "But the card is in, all the way.", "The monitor can't see its card. It only knows that the contacts give it nothing. A loose card does that, and so does a dirty one.", "The card is seated, so its contacts must be bad.")
	_add("out", not c.mmu.card, ["hold", "cab:card"], "Pull the card and look at its contacts.", "The signal is in flash already, so nothing changes on the street.")
	_add("fix", false, ["hold", "cab:card"], "They're dull and dirty. Clean them and put the card back.")


func _card_wrong(s: SignalSite, c: Cabinet) -> void:
	var on: Array = _job.info.get("pair", [2, 6])
	_read("see", "view:near", "Look at the signal.", "All flash. If you catch it starting up, it gets as far as a green and drops right back.")
	_open()
	_look_mmu()
	_read("means", "cab:mmu", "It says CONFLICT on channels %d and %d." % on, "It saw both of them green at once and stopped the signal. So ask the first question: may those two be green together here?", "CONFLICT: %d and %d were green together." % on)
	_page("sent", "monitor", "Open the controller's MONITOR page.", "Look for a light in FIELD that isn't in SENT. A stuck load switch or two wires touching would show there.", "SENT and FIELD agree: no light came on by itself.")
	_read("may", "cab:ctl", "Phases %d and %d are the two directions of one street." % on, "They're meant to have their green together. The controller is right, the lamps are right, and still the monitor objects. What tells the monitor which greens go together?", "Greens %d and %d belong together here." % on)
	_add("out", not c.mmu.card, ["hold", "cab:card"], "Read the number on the program card, then pull it.", "This is signal %04d, and that isn't the number on the card. Each card is made for one intersection." % (s.id + 1), "The program card is for another signal.")
	_add("fix", false, ["hold", "cab:card"], "Put in the card with this signal's number.", "It was still in the cabinet, in the pouch on the door. Two cards were mixed up. Never change the pairs on a card to make a conflict go away.")


func _supply(_s: SignalSite, _c: Cabinet) -> void:
	var low: bool = _c.supply.bad.has("low")
	_read("see", "view:near", "Look at the signal.", "All flash, the same from every side.")
	_open()
	_look_mmu()
	_read("means", "cab:mmu", "It says +24V MONITOR, and how many volts there are.", "The controller, the load switches and the detectors talk to each other with 24 volts. It comes from one box, the cabinet power supply. Without it, nothing can tell the load switches what to do.", "+24V: the low voltage is missing.")
	_add("dc", _seen.has("v:24v"), ["meter", "cab:tp24"], "Meter the test point on the power supply.", "Never rely on just one reading. It should show about 24 volts DC.", "No 24 volts at the supply's own terminals." if not low else "Far less than 24 volts at the supply's own terminals.")
	_power("120 volts goes in and no 24 volts comes out: the supply is dead." if not low else "120 volts goes in, and what comes out is too low: the supply is worn out.")
	_change("supply", "supply", "Power in and nothing out means the box itself has failed." if not low else "The screen is lit and the lamps on its front glow, but this isn't enough for a load switch to turn on.")


func _monitor(_s: SignalSite, _c: Cabinet) -> void:
	_read("see", "view:near", "Look at the signal.", "All flash. The last technician's reset didn't hold.")
	_open()
	_look_mmu("Read the monitor.", "It should tell you what tripped it.")
	_read("means", "cab:mmu", "It says nothing. The screen is blank.", "A monitor with no power and a monitor that has died both look like this, and either one drops the signal to flash. The DIAG light beside the screen is red, which points to the second. Now prove it.", "The monitor's screen is blank.")
	_add("ctl", _seen.has("look:controller"), ["look", "cab:ctl"], "Look at the controller.", "It's on the same breaker as the monitor. Is it running?", "The controller, on the same feed, is running.")
	_power("120 volts here too. The monitor has power but doesn't work.")
	_change("mmu", "monitor", "The monitor itself has failed. Move its program card over to the new one.")


func _ls_open(s: SignalSite, c: Cabinet) -> void:
	var ph: int = _job.info.phase
	if not _job.info.has("green"):
		_job.info.green = c.ls[ph].bad.has("G")
	var g: bool = _job.info.green
	_read("see", "view:near", "Look at the signal.", "All flash. One bad part in one movement is enough to do this to the whole intersection.")
	_open()
	_look_mmu()
	_read("means", "cab:mmu", "It says RED FAIL on channel %s." % _chs(ph), "Every movement must always have at least one light lit. Channel %d (%s) had none: no red, no yellow, no green. The monitor won't leave drivers facing a dark signal, so it went to flash." % [ph, _street(ph)], "RED FAIL on channel %d: it had no light at all." % ph)
	_page("sent", "monitor", "Compare what was sent with what arrived. Open the controller's MONITOR page.", "SENT is what the controller asked for. FIELD is what the monitor measured.")
	_read("cmp", "cab:ctl", "Channel %d has an X in SENT %s and none in FIELD." % [ph, "GRN" if g else "RED"], "The controller did its part: it asked for %s. Nothing came out. The part between the controller and the wire is load switch %d." % ["green" if g else "red", ph], "The controller asked for %s on %d, but no voltage came out." % ["green" if g else "red", ph])
	_change("ls%d" % ph, "load_switch", "Load switches wear out. They switch lamps all day and all night.")


func _chs(ph: int) -> String:
	return _job.site.cab.channels_text(_fault_ch) if not _fault_ch.is_empty() else str(ph)


## Lifting the wires tells a bad load switch from bad field wires.
func _joined(ph: int, c: Cabinet) -> void:
	_read("see", "view:near", "Look at the signal.", "All flash. The caller may have seen the moment it happened: too many lights at once.")
	_open()
	_look_mmu()
	var two := _fault == "DUAL IND"
	_read("means", "cab:mmu", "It says %s on channel %s." % [_fault if _fault != "" else "CONFLICT", _chs(ph)], ("Two colors were lit at once on one signal. " if two else "Two movements that cross each other had a green or a yellow at the same time. The monitor stopped it in under half a second. ") + "A green had voltage it shouldn't have. Two things can do that: a load switch stuck on, or two field wires touching. The monitor can't tell you which.", "%s: voltage on a light that should be off." % (_fault if _fault != "" else "CONFLICT"))
	_page("sent", "monitor", "Open the controller's MONITOR page.", "Look for a channel with an X in FIELD and none in SENT.", "Channel %d is the one: FIELD has a light that SENT doesn't." % ph)
	var told := _seen.has("held") or _seen.has("still")
	_add("lift", told or c.lifted.has(ph), ["hold", "cab:terms/%d" % ph], "Lift the field wires of channel %d." % ph, "This is how you tell them apart. With its wires off, the street can't be the cause. Only lift them while the signal is in flash or dead.")
	_add("try", told or _seen.has("tried"), ["use", "cab:mmu/reset"], "Press RESET on the monitor and watch.", "If it trips again with the wires off, the fault is in the cabinet. If it runs, the fault is out in the street.")
	_add("wait", told, ["wait", "cab:mmu"], "Give it a few seconds.", "It goes through its start-up, then tries to run.")


func _ls_short(_s: SignalSite, c: Cabinet) -> void:
	var ph: int = _job.info.phase
	_joined(ph, c)
	_read("so", "cab:ls%d" % ph, "It tripped again with the wires off.", "So it isn't the street. The voltage comes from load switch %d: it's stuck on, no matter what the controller asks for." % ph, "It tripped with the field wires off, so the voltage comes from load switch %d." % ph)
	_change("ls%d" % ph, "load_switch", "A shorted load switch can't be repaired.")


func _splice(s: SignalSite, c: Cabinet) -> void:
	var ph: int = _job.info.phase
	_joined(ph, c)
	_read("so", "cab:terms/%d" % ph, "It runs with the wires off.", "So the cabinet is good and the load switch is good. Somewhere between here and the heads on %s two wires are touching. It's raining, and the splices are in a handhole at the foot of the pole." % _street(ph), "It runs with channel %d's wires off: the fault is in the street." % ph)
	_handhole(s)


func _handhole(s: SignalSite) -> void:
	var pi := s.bad_splice
	_add("dead", not s.pole_live(pi), ["use", "cab:breaker:signal"], "Open the SIGNAL breaker.", "You're about to put your hands in a wet splice with 120 volts on it. The intersection goes dark for a few minutes, and drivers treat it as a stop.")
	_fetch("splice", false)
	_add("hole", _seen.has("found"), ["use", "view:handhole:%d" % pi], "Look in the handhole at the foot of the pole that carries those heads.", "Every wire that goes up the pole is joined here.", "The splice in the handhole is wet, and its wires have rubbed through.")
	_add("fix", false, ["hold", "view:handhole:%d" % pi], "Redo the splice.")


func _flasher(_s: SignalSite, c: Cabinet) -> void:
	_read("see", "view:near", "Watch the signal for a cycle.", "It runs fine. The trouble only shows in flash, so you'll have to put it there to see it.")
	_open()
	_look_mmu("Read the monitor.", "Always first. It has nothing to say here: it watches the lights while the signal runs, not in flash.")
	if not _seen.has("half"):
		_add("try", c.sw.flash, ["use", "cab:sw:SIGNALS"], "Put SIGNALS on FLASH, and look at the street.", "This is the switch to test flash with. A signal should be able to flash at any moment: it's what everything falls back on.")
		_read("half", "view:near", "Some of the lights flash. The others are dark.", "Go by which ones. If one light were bad, one would be dark. Here it's every light on the same side of the flasher.", "In flash, half the lights are dark.")
		return
	_read("lamp", "cab:fl0", "Look at the two lamps on the flasher.", "It has two circuits that take turns, and each lamp blinks with one of them. One of these lamps stays dark.", "One of the flasher's two circuits is dead.")
	_add("off", not c.sw.flash, ["use", "cab:sw:SIGNALS"], "Put SIGNALS back on AUTO before you change it.", "The flasher does nothing while the signal runs. Pull it out in flash and the whole street goes dark.")
	_change("fl0", "flasher", "Its contacts switch the lamps once a second for as long as it flashes.", "The signal runs without it, so nothing on the street changes.")


## "2 and 6"
func _pair(n: int) -> String:
	return " and ".join(_job.site.cab.on_relay(n).map(func(ch: int) -> String: return str(ch)))


func _relay_flash(_s: SignalSite, c: Cabinet) -> void:
	var n: int = _job.info.relay
	_read("see", "view:near", "Watch the signal for a cycle.", "It runs fine. The trouble only shows in flash, so you'll have to put it there to see it.")
	_open()
	_look_mmu("Read the monitor.", "Always first. It has nothing to say here: it watches the lights while the signal runs, not in flash.")
	_add("try", c.sw.flash or _seen.has("half"), ["use", "cab:sw:SIGNALS"], "Put SIGNALS on FLASH, and look at the street.", "This is the switch to test flash with. A signal should be able to flash at any moment: it's what everything falls back on.")
	_read("half", "view:near", "Channel %s doesn't flash. Everything else does." % _pair(n), "Write down which ones are dark. It's what they have in common that you're after.", "In flash, channel %s is dark." % _pair(n))
	_read("lamp", "cab:fl0", "Look at the two lamps on the flasher.", "Both blink, one after the other. So the flasher is good, and power for the flashing lights is leaving it.", "The flasher works on both sides.")
	_read("so", "cab:ftr%d" % n, "Relay K%d is the one for channel %s." % [n, _pair(n)], "The flash transfer relays switch the lamps between the load switches and the flasher, two channels to a relay. This one lets go of the load switches and never touches the flasher.", "Relay K%d makes no contact on its flash side." % n)
	_add("on", c.sw.flash or _item("ftr%d" % n).bad.is_empty() and _item("ftr%d" % n).in, ["use", "cab:sw:SIGNALS"], "Leave SIGNALS on FLASH while you change it.", "While the signal runs, the lamps get their power through this relay. Pull it then and the monitor trips.")
	_change("ftr%d" % n, "relay", "It's a small plug-in part. Its contacts burn a little every time it switches.", "Those lights are dark in flash already, so nothing gets worse.")


func _relay_open(_s: SignalSite, _c: Cabinet) -> void:
	var n: int = _job.info.relay
	_read("see", "view:near", "Look at the signal.", "All flash. The caller saw their own street go dark first.")
	_open()
	_look_mmu()
	_read("means", "cab:mmu", "It says RED FAIL on channel%s." % (" " + str(_fault_ch[0]) if _fault_ch.size() == 1 else "s " + _pair(n)),
		"The other channel on that relay had green just then, so only one was missed. A relay takes the red of both." if _fault_ch.size() == 1 else "Neither had any light at all. One channel would point to its load switch. Two in the same second means looking for something they share.",
		"RED FAIL on channels %s, together." % _pair(n) if _fault_ch.size() != 1 else "RED FAIL on channel %s." % _fault_ch[0])
	_page("sent", "monitor", "Compare what was sent with what arrived. Open the controller's MONITOR page.", "SENT is what the controller asked for. FIELD is what the monitor measured.")
	_read("cmp", "cab:ctl", "Both have an X in SENT RED and none in FIELD.", "So the controller asked for both reds, and they got lost on the way to the street.", "The controller asked for both reds, and neither came out.")
	_read("so", "cab:ftr%d" % n, "Relay K%d carries channels %s." % [n, _pair(n)], "Between the load switches and the field wires sit the flash transfer relays, two channels to a relay. In flash those two streets do light up, so its flash side is good. The contacts for normal running are burned.", "Channels %s go through one relay, K%d." % [_pair(n), n])
	_change("ftr%d" % n, "relay", "It's a small plug-in part. Its contacts burn a little every time it switches.", "Its two streets are dark until the new one is in, so have it ready in your hand.")


func _supply_weak(_s: SignalSite, _c: Cabinet) -> void:
	_read("see", "view:near", "Watch the signal for a few minutes.", "It runs for a while, drops to flash, and comes back by itself. Most faults stay put until somebody resets them. This one clears itself.")
	_open()
	_look_mmu("Read the monitor.", "If it's running right now, press HELP on the monitor: it lists the last faults it stored.")
	_read("means", "cab:mmu", "It has stored +24V faults, one after another.", "The monitor drops the signal to flash when the 24 volts gets too low, and lets it run again when they're back. No RESET needed, so nobody ever finds it tripped.", "The 24 volts keeps dropping out and coming back.")
	_add("dc", _seen.has("v:24v"), ["meter", "cab:tp24"], "Hold the meter on the supply's test point while the signal runs.", "Give it a minute. One quick reading of 23 volts would tell you it's fine.")
	_read("sag", "cab:tp24", "The voltage sinks as the supply warms up, and climbs again in flash.", "Below 20 volts the monitor trips. In flash the supply has less to do, so it cools and recovers. A healthy one stays near 24 all day.", "The supply sags as it warms up.")
	_power("120 volts goes in, steady. So it's the supply, and not what feeds it.")
	_change("supply", "supply", "It works until it's warm. That's as bad as dead, only harder to find.", "The signal goes to flash the moment it's out, and starts by itself with the new one in.")


func _walk_led(s: SignalSite, c: Cabinet) -> void:
	_led(s, c)


func _walk_half(s: SignalSite, _c: Cabinet) -> void:
	_walk_module(s, "Find the walk signal that goes blank, and watch it through a full cycle.", "One half never lights: the hand or the walking person. The other half does, so it has power. Both are in one module, so you change the whole thing.")


func _count_dark(s: SignalSite, _c: Cabinet) -> void:
	_walk_module(s, "Find the walk signal with no numbers, and watch it while the hand flashes.", "The hand flashes, so it has power. The cabinet sends no numbers. The module makes them itself, so it's the module.")


func _count_wrong(s: SignalSite, _c: Cabinet) -> void:
	_read("early", "view:mod:%d" % _bad_walk(s), "Find the walk signal whose numbers run out first, and watch it while the hand flashes.", "It gets to zero and the hand goes on flashing. Either the time to cross is set wrong, or this one counts wrong. The controller can tell you which.", "The numbers get to zero before the hand stops flashing.")
	_open()
	_page("check", "check", "Open the controller's DATABASE CHECK.", "If the time to cross were too short, it would be listed here.")
	_read("good", "cab:ctl", "Nothing is listed.", "The timing is right, and the other end counts right with the same timing. The numbers are made in the module itself, so the module is bad.", "The time to cross is right in the controller.")
	_walk_module(s)


func _bad_walk(s: SignalSite) -> int:
	return s.dead_lamps()[0] if not s.dead_lamps().is_empty() else 0


func _walk_module(s: SignalSite, see := "", why := "") -> void:
	var i := _bad_walk(s)
	if see != "":
		_read("see", "view:mod:%d" % i, see, why)
	_fetch(s.part_of(i), false)
	_add("pull", s.lamps[i].bad == "out", ["hold", "view:mod:%d" % i], "Take the bad module out.")
	_add("fit", false, ["hold", "view:mod:%d" % i], "Put in the new one.")


func _contactor(_s: SignalSite, _c: Cabinet) -> void:
	_read("see", "view:near", "Look at the signal.", "All flash. The caller saw it try to start, go dark for a blink, and drop back to flash.")
	_open()
	_look_mmu()
	_read("means", "cab:mmu", "It says RED FAIL, on every channel.", "RED FAIL on one channel is a load switch. All of them at once isn't twelve bad load switches. Think about what they share: they all get their power through one part, the signal bus contactor.", "RED FAIL on every channel at once: something they all share.")
	_power("120 volts reaches the breaker, just before the contactor.")
	_read("bus", "cab:contactor", "The contactor's light is out.", "It pulls in to feed the load switches and drops out for flash, so in flash it is out anyway. But when the monitor let the signal try, no channel got any voltage. Power goes in here and doesn't come out.", "The contactor gets power but never passes it on.")
	_change("contactor", "contactor", "One cheap part can take the whole intersection down.")


# ---------------------------------------------------------------- dark or stuck

func _stop_time(_s: SignalSite, c: Cabinet) -> void:
	_read("see", "view:near", "Watch the signal.", "It isn't flashing and it isn't dark. One movement has its green and it never moves on.")
	_open()
	_look_mmu("Read the monitor.", "Always first, even when it isn't flashing.")
	_read("means", "cab:mmu", "It says MONITOR OK.", "No conflict, no missing light, good voltages. What the street sees is safe, it just doesn't change. Changing is the controller's job, so look there.", "The monitor is happy.")
	_page("status", "status", "Open the controller's status page.", "It shows what each ring is doing right now.")
	_read("stop", "cab:ctl", "It says STOP TIME, and the timers are frozen.", "The controller is healthy but something is telling it to hold. Technicians use STOP TIME to freeze the signal while they work.", "STOP TIME: the controller is being told to hold.")
	_add("fix", c.sw.stop_time == "AUTO", ["use", "cab:sw:STOP TIME"], "Switch STOP TIME on the door back to AUTO.", "Somebody left it on.")


func _police_off(_s: SignalSite, c: Cabinet) -> void:
	_read("see", "view:near", "Look at the signal, then at the street.", "Every light is out. The street lights and shops are on, so it isn't a power outage. The problem is in this cabinet.")
	_open()
	_look_mmu("Read the monitor.", "Is anything in here alive?")
	_read("means", "cab:mmu", "It's running, and so is the controller.", "So the cabinet has power: the breakers are on and the supply works. Only the lamps don't. What can switch off the lamps and nothing else?", "The monitor and controller have power. Only the lamps are off.")
	_add("pol", _cab().police_open or c.sw.police_signals, ["use", "cab:police"], "Open the little police door on the outside of the big one.", "The police can turn the whole signal off to direct traffic by hand. That switch cuts only the lamps.")
	_add("fix", c.sw.police_signals, ["use", "cab:police:SIGNALS"], "Switch SIGNALS back to ON.")


func _breaker(_s: SignalSite, c: Cabinet) -> void:
	_read("see", "view:near", "Look at the signal, then at the street.", "Every light is out, and the rest of the street has power. The problem is ours.")
	_open()
	_look_mmu("Look at the monitor.", "Is anything in here alive?")
	_read("means", "cab:mmu", "Everything is dead: monitor, controller, all of it.", "Follow the power from where it comes in until it stops.", "Nothing in the cabinet has power.")
	_add("main", _seen.has("v:main"), ["meter", "cab:breaker:main"], "Meter the MAIN breaker.", "This is where the power comes in.", "120 volts at MAIN, so the power reaches the cabinet.")
	_add("sig", _seen.has("v:filtered") or c.breaker.signal, ["meter", "cab:breaker:signal"], "Meter the SIGNAL breaker.", "Power goes in at the top. Does it come out?", "Nothing past the SIGNAL breaker: it has tripped.")
	_add("ohm", c.breaker.signal or _seen.keys().any(func(k: Variant) -> bool: return str(k).begins_with("ohm:")), ["meter", "cab:terms/2/2"], "Run the meter along the field terminals before you turn it on.", "With the breaker open it reads ohms to ground. OL is good: no path. A short would read almost nothing, and you'd be switching 120 volts into it.", "The field wires read OL: no short out there.")
	_add("fix", c.breaker.signal, ["use", "cab:breaker:signal"], "Turn the SIGNAL breaker on, once.", "A surge can trip a breaker and leave no other damage. If it holds, that was it. If it trips again, something is still wrong.")


func _transfer(_s: SignalSite, c: Cabinet) -> void:
	_read("see", "view:near", "Look at the signal, then at the street.", "Every light is out, and the street has power again. So the outage is over for everybody else.")
	_open()
	_look_mmu("Look at the monitor.", "Is anything in here alive?")
	if _cab().uses.has("line"):
		_add("line", _seen.has("v:line"), ["meter", "cab:line"], "Meter the incoming line, above the breakers.", "Follow the power from the street until it stops.", "No power on the incoming line.")
	else:
		_add("main", _seen.has("v:main"), ["meter", "cab:breaker:main"], "Meter the MAIN breaker.", "This is where the power comes in. Follow it from here.", "MAIN is on, and it gets no power.")
	_read("box", "cab:transfer", "Look at the box on the outside of the cabinet.", "The UTILITY lamp is lit, so the street's power gets this far. The transfer switch decides which source feeds the cabinet: the street or a generator. It says GEN, and there's no generator.", "The transfer switch is on GEN, with no generator there.")
	_add("fix", c.inlet == "LINE", ["use", "cab:transfer"], "Throw the transfer switch back to LINE.", "It ran on a generator in the outage. Somebody took that away and forgot the switch.")


func _power_dip(_s: SignalSite, _c: Cabinet) -> void:
	_read("see", "view:near", "Watch the signal.", "It runs, and every light is right. A signal that flashed and came back can be a fault that comes and goes, or nothing at all. The cabinet remembers which.")
	_open()
	_add("help", _job.info.has("monitor"), ["use", "cab:mmu/help"], "Press HELP on the monitor.", "It lists the last things it stored. A conflict or a missing light would mean a real fault that will come back.", "The monitor stored low line voltage, and no fault of the signal's own.")
	_page("log", "log", "Open the controller's EVENT LOG.", "It writes down when it started. Compare the times.", "The log says POWER UP at the same time.")


## Nothing has been reported. The whole signal is looked over while it runs.
func _inspect(s: SignalSite, c: Cabinet) -> void:
	var seen: Dictionary = _job.info.seen
	var flaw: String = _job.info.flaw
	var early := not game.jobs.mended(_job)
	if flaw in ["dim", "few"] and early:
		_led(s, c)
		return
	if not game.player.perch.is_empty():
		_add("down", false, ["lower"], "Come down.")
	_read("walk", "view:near", "Walk around and look at every light.", "They should all be equally bright and point at their own street. A dim module is about to go dark.", "The lights look right.")
	_fetch("filter", not s.dusty, "It lets the cabinet breathe and keeps the dust out. A clogged one cooks the electronics in August.")
	var cab := _cab()
	var left: Array = game.jobs.checks().filter(func(q: Array) -> bool: return q.size() > 2 and not q[1])
	if not left.is_empty() or early:
		_open()
	_look_mmu("Read the monitor.", "MONITOR OK is what you want. If a signal trips now and then and clears itself, this is the only place it shows: press HELP for the last faults it stored.")
	_add("volts", seen.has("volts"), ["meter", "cab:breaker:main"], "Meter the MAIN breaker.", "Between 110 and 125 volts is good. Low voltage kills power supplies.", "The supply voltage is good.")
	var rest := Jobs._outputs(s).filter(func(ch: int) -> bool: return not seen.has(ch))
	if not rest.is_empty():
		var ch: int = rest[0]
		var col := range(3).filter(func(k: int) -> bool: return c.volts[ch * 3 + k] > 20.0)
		_add("outs", false, ["meter", "cab:terms/%d/%d" % [ch, col[0]]] if not col.is_empty() else ["wait"], "Meter channel %d at its %s terminal: the one that's lit now." % [ch, ["red", "yellow", "green"][col[0]] if not col.is_empty() else "lit"], "A healthy output is within a few volts of the supply. One at 70 or 80 still lights the lamp today, but it won't next month.")
	for ch in range(1, 9):
		if c.used[ch] and (not c.ls[ch].bad.is_empty() or not c.ls[ch].in):
			_add("safe", c.sw.flash or not c.ls[ch].in and c.sw.flash, ["use", "cab:sw:SIGNALS"], "Channel %d is low. Put SIGNALS on FLASH before you touch it." % ch, "Pulling a load switch out of a running signal leaves a movement with no light. In flash the heads get their power another way.")
			_change("ls%d" % ch, "load_switch", "Better to do it now, in daylight, than at two in the morning.")
	_add("unflash", not c.sw.flash, ["use", "cab:sw:SIGNALS"], "Put SIGNALS back on AUTO.")
	if flaw == "det" and early:
		var n: int = _job.info.card
		_read("card", "cab:det%d" % n, "Watch the lights on the detector cards.", "Each one blinks when a car comes. Card %d never does, even with cars sitting there." % n, "Detector card %d sees nothing." % n)
		_change("det%d" % n, _job.site.card_part(), "It fails quietly, and people sit at a red until somebody calls it in.")
	if not seen.has("clock"):
		_page("time", "clock", "Open the controller's clock page.", "Compare it with the time at the top left of the screen. Being off by a few minutes is enough to spoil the green wave.")
	if flaw == "drift" and early:
		_enter("fix", "clock", "SYNC NOW", "", false, "The clock is minutes off. Set it from the network.", "Clocks drift, and the clock is all that keeps a street's signals in step.")
	_add("filter", not s.dusty, ["hold", "cab:filter"], "Change the air filter, low on the inside of the door.")
	_put_back(c)
	if cab == null:
		return


func _surge(_s: SignalSite, c: Cabinet) -> void:
	_read("see", "view:near", "Look at the signal, then at the street.", "Every light is out, and the houses have power again. So the outage is over, and this one has its own problem.")
	_open()
	_look_mmu("Look at the monitor.", "Is anything in here alive?")
	_add("line", _seen.has("v:line"), ["meter", "cab:line"], "Meter the incoming line, above the breakers.", "Follow the power from the street until it stops.", "120 volts comes in from the street.")
	_add("main", _seen.has("v:main"), ["meter", "cab:breaker:main"], "Meter the MAIN breaker.", "Power at the line but none past MAIN means MAIN is open.", "MAIN has tripped.")
	_add("try", _seen.has("main_tried") or c.surge.bad.is_empty(), ["use", "cab:breaker:main"], "Turn MAIN on, once.", "Lightning can trip a breaker without doing any harm. If it holds, you're done. If it trips again, there's a short close behind it.", "It trips again at once: a short right behind MAIN.")
	_read("so", "cab:surge", "Look at the surge protector. Its window has turned red.", "It sits across the line behind MAIN and takes the hit from lightning for everything else. This one took it, and burned through to a short.", "The surge protector died saving the rest.")
	_change("surge", "surge", "It's cheap compared to what it saves.")
	_add("on", c.breaker.main, ["use", "cab:breaker:main"], "Turn MAIN on.", "With the short gone, it holds.")


func _ground(s: SignalSite, c: Cabinet) -> void:
	var ph: int = _job.info.phase
	_read("see", "view:near", "Look at the signal, then at the street.", "Every light is out, and the shop on the corner has power. The problem is ours.")
	_open()
	_look_mmu("Look at the monitor.", "Is anything in here alive?")
	_read("means", "cab:mmu", "Everything is dead: monitor, controller, all of it.", "Follow the power from where it comes in until it stops.", "Nothing in the cabinet has power.")
	_add("main", _seen.has("v:main"), ["meter", "cab:breaker:main"], "Meter the MAIN breaker.", "This is where the power comes in.", "120 volts at MAIN, so the power reaches the cabinet.")
	# Which wire it is follows from the fault itself.
	var col: int = int(c.grounded.keys()[0]) % 3 if not c.grounded.is_empty() else 2
	var name_: String = ["red", "yellow", "green"][col]
	var ohm := "ohm:field:%d:%d" % [ph, col]
	var trip := _seen.has("tripped") or _seen.has(ohm)
	_add("on", trip or c.breaker.signal, ["use", "cab:breaker:signal"], "The SIGNAL breaker is off. Turn it on once, and watch.", "A breaker trips for a reason. Trying it once is a test. Trying it over and over is how wires burn.", "")
	_add("watch", trip, ["wait", "cab:breaker:signal"], "Watch it, and remember which street has the green when it goes dark.", "It holds in flash, so the wires that flash are good. Now each street gets its turn. The bad wire is on the one that takes the breaker with it.", "The SIGNAL breaker holds in flash and trips when a street gets its green: a short out in the field.")
	_add("ohm", _seen.has(ohm), ["meter", "cab:terms/%d/%d" % [ph, col]], "With the breaker open, run the meter along the %s field terminals." % name_, "The wires are dead now, so the meter reads ohms to ground. A good wire reads OL: no path. One of them reads almost nothing.", "Channel %d %s reads almost no ohms to ground." % [ph, name_])
	_read("so", "cab:terms/%d/%d" % [ph, col], "Channel %d %s is touching ground." % [ph, name_], "It feeds the heads on %s. When a wire goes bare, it's usually at the splice at the foot of the pole." % _street(ph))
	_handhole(s)


# ---------------------------------------------------------------- out in the street

func _led_part(s: SignalSite, c: Cabinet) -> void:
	_led(s, c)


func _led(s: SignalSite, _c: Cabinet) -> void:
	var i := s.dead_lamps()[0] if not s.dead_lamps().is_empty() else 0
	var l := s.lamps[i]
	var type := s.part_of(i)
	var name_: String = Kit.low(type)
	if l.head < 0:
		_read("see", "view:mod:%d" % i, "Find the dark pedestrian signal.", "The others on the same circuit work, so the wires are good and one module is dead.")
		_fetch(type, false)
		_add("pull", l.bad == "out", ["hold", "view:mod:%d" % i], "Take the dead module out.")
		_add("fit", false, ["hold", "view:mod:%d" % i], "Put in the new one.")
		return
	if _job.kind == "led_part" or _job.kind == "inspect" and _job.info.flaw == "few":
		_read("see", "view:mod:%d" % i, "Find the light with dark patches in it.", "The LEDs in a module hang on strings. When a string dies, its LEDs go dark and the others stay on. The cabinet can't tell: the voltage is still right, so the monitor is happy. You can't mend it up here. The whole module gets changed: a %s." % name_.trim_suffix(" module"), "One %s is dark in part. The cabinet hasn't noticed." % name_)
	else:
		_read("see", "view:mod:%d" % i, "Find the dark one.", "Watch a full cycle. One light never comes on, while the others of the same color on that approach do. They share one circuit, so the load switch and the wires are good. It's the module: a %s." % name_.trim_suffix(" module"), "One %s is dead. The rest of its circuit works." % name_)
	_fetch(type, false, "Read the label: the color has to match, and so does ball, arrow or bicycle.")
	if not SignalSite.is_bike(s.d.heads[l.head]):
		_reach(_view().head_at[l.head], "head")
		_up(l.head)
	_add("pull", l.bad == "out", ["hold", "view:mod:%d" % i], "Take the bad module out.", "The signal can keep running. Point at the lens itself.")
	_add("fit", false, ["hold", "view:mod:%d" % i], "Put in the new module.")


func _relamp_all(s: SignalSite, c: Cabinet) -> void:
	_relamp(s, c)


## Head by head: all the modules for one come up in one go.
func _relamp(s: SignalSite, _c: Cabinet) -> void:
	var todo: Array = _job.info.lamps.filter(func(i: int) -> bool: return not s.leds.has(i) or s.lamps[i].bad != "")
	if todo.is_empty():
		return
	var hi: int = s.lamps[todo[0]].head
	# The one that is open comes first, wherever it is.
	for i: int in todo:
		if s.lamps[i].bad == "out":
			hi = s.lamps[i].head
			break
	var mine := todo.filter(func(i: int) -> bool: return s.lamps[i].head == hi)
	var i: int = mine[0]
	for k: int in mine:
		if s.lamps[k].bad == "out":
			i = k
			break
	_read("see", "view:mod:%d" % i, "Look at the light. It still has a bulb.", "Ribbed glass, a warm, uneven light, and it fades out instead of snapping off. A bulb burns out every year or two and uses ten times the power of an LED.")
	var need := Jobs.modules(s, mine)
	var short := 0
	for type: String in need:
		short += maxi(0, need[type] - Kit.carried.filter(func(k: Dictionary) -> bool: return k.type == type and k.new).size())
	var perch := game.player.perch
	if not perch.is_empty() and (short > 0 or hi < 0 or perch.at.distance_to(_view().head_at[hi]) >= 3.0):
		_add("down", false, ["lower"], "Come down.", "The next one is another head.")
	if short > 0 and Kit.carried.size() + short > Kit.CARRY:
		_add("room", false, ["fetch", "truck:bins"], "Put something back in the truck.", "You need room for %d modules." % short)
	for type: String in need:
		var have := Kit.carried.filter(func(k: Dictionary) -> bool: return k.type == type and k.new).size()
		_add("fetch", have >= need[type], ["fetch", "truck:bins", type], "Get %s from the parts bins on the truck." % (Kit.a(type) if need[type] == 1 else "%d %ss" % [need[type], Kit.low(type)]), "Take everything for this head at once, and you only go up once. The color has to match, and so does ball or arrow.")
	if hi >= 0:
		_reach(_view().head_at[hi], "head")
		_up(hi)
	_add("pull", s.lamps[i].bad == "out", ["hold", "view:mod:%d" % i], "Take out the bulb, mirror and lens.", "The signal keeps running, and the other heads on this approach still show drivers what to do. The old parts go in the scrap.")
	_add("fit", false, ["hold", "view:mod:%d" % i], "Fit the %s." % Kit.low(s.part_of(i)), "Seat its gasket in the door, and connect its two wires where the bulb's were.")


## The first visit is for the list and the order. Later ones change one approach: always the new one up before the old one down.
func _housings(s: SignalSite, _c: Cabinet) -> void:
	if _job.info.first:
		_read("see", "view:near", "Look at the signal heads.", "The paint is coming off in flakes, and what's under it has begun to rust. One new head would only stand out. This signal gets a whole new set, and first the yard has to know what to order.")
		var have := game.jobs.listed()
		for g: Array in Renewal.groups(s):
			if not g[0] in have and g[1][0] >= 0:
				_add("list%d" % g[0], false, ["hold", "view:head:%d" % g[1][0]], "Write down what hangs over this approach.", "How many heads there are, which lights each one has, and the walk signals that go with it.")
				return
		_add("order", false, ["order", "truck:bins"], "Order the set at the truck.", "Add up what you wrote down. All the housings get the same color. A reflective border on the backplates costs little when they're new anyway.")
		return
	if _job.info.get("crate", false):
		_add("crate", false, ["crate", "truck:bins"], "Load the new heads.", "They're in the parts room at the shop. If you're already out here, the yard can bring them to the truck.")
		return
	var todo: Array = _job.info.heads.filter(func(k: int) -> bool: return Renewal.todo(s, k))
	var h: int = todo[0]
	for k: int in todo:
		if Renewal.at(s, k) != Renewal.TODO:
			h = k
			break
	var at := "view:" + HeadSwap.name_of(h)
	var st := Renewal.at(s, h)
	var want := HeadSwap.right(s, h)
	var part: String = HeadSwap.PARTS[want.type]
	var held := Kit.carried.any(func(k: Dictionary) -> bool: return k.type == part and k.new and _fits(k, want))
	var perch := game.player.perch
	if not perch.is_empty() and (h < 0 or st == Renewal.TODO and not held or perch.at.distance_to(_view().head_at[h]) >= 3.0):
		_add("down", false, ["lower"], "Come down.")
	if st == Renewal.TODO:
		if not held and Kit.carried.size() >= Kit.CARRY:
			_add("room", false, ["fetch", "truck:bins"], "Put something back in the truck.", "You need both hands for the new head.")
		_add("fetch", held, ["fetch", "truck:bins", part, want], "Get the new head from the truck: %s." % Kit.low(part), "Ask for it the way it was ordered: %s." % HeadSwap.describe(want))
	if h >= 0:
		_reach(_view().head_at[h], "head")
		_up(h)
	if Renewal.misfit(s, h):
		_add("wrong", false, ["hold", at], "Take the wrong one down again.", "Side by side you can see it. It should be: %s." % HeadSwap.describe(want))
	elif st == Renewal.TODO:
		_add("hang", false, ["hold", at], "Hang the new head beside the old one.", "The signal keeps running. Every approach needs at least two faces for its main movement, so the old one stays until the new one can take over.")
	elif st == Renewal.HUNG:
		_add("plug", false, ["hold", at], "Plug its wires in at the old one.", "The plugs are covered, so nothing live is in your hand. Then both get the same wires, and show the same.")
	elif st == Renewal.PLUGGED:
		_add("bare", false, ["hold", at], "Take the cover off.", "Watch both of them for a moment.")
	elif st == Renewal.OPEN:
		_add("old", false, ["hold", at], "Take the old one down.", "The new one shows the same, so nobody misses the old one. Then the new one moves over to its place.")
	else:
		_add("aim", false, ["hold", at], "Aim it and tighten the bolts.", "It should face the people who wait for it, and no one else.")


func _masts(s: SignalSite, c: Cabinet) -> void:
	var all := MastWork.masts(s)
	if _job.info.survey:
		_read("see", "view:near", "Look at the mast arms.", "Each one carries the heads for one approach, and all of its weight hangs on one weld. These have had their years of wind. The new poles go four feet behind the old ones, so the signal can stay in service while the concrete hardens.")
		var checked := game.jobs.corners("surveyed")
		var marked := game.jobs.corners("marked")
		for pi: int in _near_first(s, all):
			_add("measure", pi in checked, ["hold", "view:mast:%d" % pi], "Check this pole and measure its arm.", "Look at the weld, measure out to the end of the arm, and look up: a crane has to stay ten feet away from power lines.")
			_add("mark", pi in marked, ["hold", "view:spot:%d" % pi], "Mark where the new foundation goes.", "White paint tells the utilities where somebody is going to dig. They mark what they have there in their own colors.")
		_add("order", false, ["order", "truck:bins"], "Order the new arms at the truck.", "They come in steps of five feet. Take the shortest one that reaches as far as you measured.")
		return
	if not _job.info.has("corner"):
		_read("see", "view:near", "Look at the marks around the holes.", "Red is electric, yellow is gas, orange is telephone. The drill kept clear of all of them. Now it's about the holes: once the concrete is in, nothing can be changed.")
		for pi: int in _near_first(s, all.filter(func(q: int) -> bool: return MastWork.at(s, q) < MastWork.FULL)):
			var at := "view:spot:%d" % pi
			var st := MastWork.at(s, pi)
			_add("depth", st > MastWork.HOLE, ["hold", at], "Measure how deep the hole is.", "The foundation is all that keeps a pole with a long arm from tipping over. The plan wants 12 feet.")
			_add("deeper", st != MastWork.SHALLOW, ["use", at], "Send the crew back to digging.", "It isn't deep enough yet.")
			_add("turn", st >= MastWork.TURNED, ["hold", at], "Turn the bolts in line with the arm.", "The pole stands on these four bolts, and they decide which way the arm points.")
			_add("pour", st >= MastWork.FULL, ["hold", at], "Have the concrete poured.")
		return
	var pi: int = _job.info.corner
	var st := MastWork.at(s, pi)
	var at := "view:mast:%d" % pi
	var foot := MastWork.place(s.d.poles[pi])
	_read("see", "view:pole:%d" % pi, "Look at the corner.", "Today this arm comes down and the new one goes up behind it. The approach it stands for has no signal in the meantime, so it gets STOP signs, and the rest of the intersection flashes.")
	if st < MastWork.WIRED and MastWork.live(s, pi) or st == MastWork.OLD:
		_open()
		_add("flash", c.sw.flash, ["use", "cab:sw:SIGNALS"], "Put SIGNALS on FLASH.", "With one approach dark, the signal can't take turns any more.")
	_add("stop", st > MastWork.OLD, ["hold", at], "Have STOP signs put out for this approach.", "They go out before its heads go dark. Drivers must never come up to nothing at all.")
	if st < MastWork.WIRED:
		for ch: int in _channels(s, pi):
			if not c.lifted.has(ch) and MastWork.live(s, pi):
				_open()
				_add("lift", false, ["hold", "cab:terms/%d" % ch], "Lift the field wires of channel %d." % ch, "In flash the wires to this arm still carry 120 volts.")
	_add("apart", st > MastWork.SIGNED, ["hold", at], "Take the wires of the arm apart at the foot of the pole.", "Every one gets a cap and a tag with its color.")
	if st < MastWork.HUNG:
		_reach(foot, "new foundation", " The crane truck parks in line with yours.")
		if _view().crane == null and game.truck.cones:
			_add("again", false, ["cones", "truck:cones"], "Pick the cones up and set them out again closer to the corner.", "The crane comes when there's room for it inside the cones.")
	_add("down", st > MastWork.LOOSE, ["hold", at], "Have the crane take the arm down.", "Stay out from under it. Nobody walks below a load.")
	_add("pole", st > MastWork.NO_ARM, ["hold", at], "Have the crane take the pole down.")
	_add("footing", st > MastWork.CUT, ["hold", at], "Break out the old foundation with the jackhammer.", "What stays in the ground there would heave up in a hard winter, and someone would trip over it. If you let go, it goes on where you stopped.")
	_add("stand", st > MastWork.BARE, ["hold", at], "Have the crane set the new pole.", "It comes down over the four bolts, and the nuts underneath level it.")
	_add("nuts", st > MastWork.STOOD, ["hold", at], "Tighten the nuts with the impact wrench, corner to corner.", "Going around in a circle would pull the pole to one side.")
	_add("arm", st > MastWork.TIGHT, ["hold", at], "Have the crane hang the new arm.", "Its heads, the street name sign and whatever watches the traffic were put on while it lay on the ground.")
	if st == MastWork.HUNG and MastWork.live(s, pi):
		_read("live", "cab:terms", "Somebody has connected the wires again.", "Lift them before you touch the other end.")
	_add("join", st > MastWork.HUNG, ["hold", at], "Join the wires at the foot of the new pole.")
	for h: int in MastWork.heads(s, pi):
		if absf(HeadSwap.off(s, h)) > 0.01:
			if not game.player.perch.is_empty() and game.player.perch.at.distance_to(_view().head_at[h]) >= 3.0:
				_add("down", false, ["lower"], "Come down.")
			_reach(_view().head_at[h], "head")
			_up(h)
			_add("aim", false, ["hold", "view:head:%d" % h], "Aim it and tighten the bolts.", "It was put on lying down. It should face the drivers who wait for it, and no one else.")
			return


static func _channels(s: SignalSite, pi: int) -> Array:
	var out := []
	for h: int in MastWork.heads(s, pi):
		for ch: int in HeadSwap.channels(s, h):
			if not ch in out:
				out.append(ch)
	return out


## The one that was begun stays the next, and else the nearest one is.
func _near_first(s: SignalSite, l: Array) -> Array:
	var from := game.player.global_position
	var out := l.duplicate()
	out.sort_custom(func(a: int, b: int) -> bool: return MastWork.place(s.d.poles[a]).distance_squared_to(from) < MastWork.place(s.d.poles[b]).distance_squared_to(from))
	return out


## Plate by plate, one approach after another. What was begun comes first.
func _borders(s: SignalSite, _c: Cabinet) -> void:
	var todo: Array = _job.info.plates.filter(func(h: int) -> bool: return not Strips.done(s, h))
	var h: int = todo[0]
	for k: int in todo:
		if Strips.at(s, k) != Strips.TODO:
			h = k
			break
	var at := "view:head:%d" % h
	var st := Strips.at(s, h)
	_read("see", at, "Look at the backplate. It's plain black.", "By day it sets the lights off against a bright sky. At night it disappears. If the power is out as well, nothing tells a driver that there's a signal here.")
	var perch := game.player.perch
	var mine := todo.filter(func(k: int) -> bool: return s.d.heads[k].leg == s.d.heads[h].leg and Strips.at(s, k) != Strips.LAID).size()
	var have := Kit.carried.filter(func(k: Dictionary) -> bool: return k.type == Strips.PART and k.new).size()
	var need := have > 0 or st == Strips.LAID
	if not perch.is_empty() and (not need or perch.at.distance_to(_view().head_at[h]) >= 3.0):
		_add("down", false, ["lower"], "Come down.", "The next one is out of reach from here.")
	if not need and Kit.carried.size() >= Kit.CARRY:
		_add("room", false, ["fetch", "truck:bins"], "Put something back in the truck.", "You need room for the strips.")
	# Down here one takes them for all the heads that can be reached in one go.
	var want := mini(mine, Kit.CARRY - Kit.carried.size() + have) if perch.is_empty() else mini(have, 1)
	_add("fetch", need and have >= want, ["fetch", "truck:bins", Strips.PART], "Get %s from the parts bins on the truck." % ("a set of backplate strips" if want < 2 else "%d sets of backplate strips" % want), "One set goes around one plate: two inches wide, yellow, and it throws light back to where it came from.")
	_reach(_view().head_at[h], "head")
	_up(h)
	if st == Strips.LOOSE:
		_add("peel", false, ["hold", at], "Pull the strips off again.", "They went on over dirt, and they won't hold.")
	elif st == Strips.TODO:
		_add("wipe", false, ["hold", at], "Wipe the edge of the plate clean.", "Years of soot and road salt. Tape sticks to the dirt, and the dirt to nothing. The signal keeps running the whole time.")
	elif st == Strips.CLEAN:
		_add("lay", false, ["hold", at], "Put the yellow strips on, all four sides.", "Right along the edge, so that drivers see a clean rectangle at night.")
	else:
		_add("press", false, ["hold", at], "Press the strips down and close the corners.", "A gap or a lifted corner lets the water in, and the first winter takes it off.")


## The borders are on. Do they do at night what they are there for?
func _shine(s: SignalSite) -> void:
	for h: int in _job.info.get("plates", []):
		if Strips.at(s, h) == Strips.ON:
			if not game.player.perch.is_empty():
				_add("down", false, ["lower"], "Come down.")
			_add("shine%d" % h, false, ["hold", "view:head:%d" % h], "Shine your light on the new borders of this approach.", "Hold it next to your eye, the way headlights are to a driver's. It should shine back bright and even all the way around, also in daylight.")
			return


## After the last one: do they all light, and does the cabinet get along with them?
func _new_lights() -> void:
	var l: Array = game.jobs.checks()
	var seen: Array = l.filter(func(q: Array) -> bool: return q.size() > 2)
	if not seen[1][1]:
		if not game.player.perch.is_empty():
			_add("down", false, ["lower"], "Come down.")
		_open()
		if _job.kind in HeadSwap.KINDS or _job.kind == "masts":
			_lights_back()
		_add("after", false, ["look", "cab:mmu"], "Read the monitor.", "The lights have been off their wires. MONITOR OK means every channel feeds what it should again." if _job.kind in HeadSwap.KINDS or _job.kind == "masts" else "LEDs draw very little current. A load switch or a monitor that has only ever known bulbs can take a dark light for a lit one, or the other way around. MONITOR OK now means they get along.")
	# Nobody else may come along to ask for a walk.
	var s: SignalSite = _job.site
	if not seen[0][1] and (s.cab.mode != Cabinet.NORMAL or s.ctl.state != Controller.RUN):
		_add("run", false, ["wait", "view:near"], "Wait for the signal to run again.", "It flashes for a few seconds as it starts. A button does nothing until it runs.")
	for i: int in _job.info.lamps:
		var l_ := s.lamps[i]
		if l_.head >= 0 or l_.section != 1 or _job.info.seen.has(i) or not s.d.peds[-1 - l_.head].get("button", false):
			continue
		var ph := int(s.d.peds[-1 - l_.head].phase)
		_add("press%d" % i, s.ctl.ped_call[ph] == 1 or s.ctl.ped[ph] != Controller.DONT_WALK, ["use", "view:button:%d" % (-1 - l_.head)], "Press the button for the new walk signal.", "The walking person only lights when somebody asks for it.")
	if seen[0][1] or s.cab.mode != Cabinet.NORMAL or s.ctl.state != Controller.RUN:
		_watched = -1.0
	elif _watched < 0.0 or _watched > s.cab.t:
		_watched = s.cab.t
	elif s.cab.t - _watched > QUIET:
		for i: int in _job.info.lamps:
			var ph := _phase_of(s, i)
			if ph == 0 or _job.info.seen.has(i):
				continue
			var red_or_yellow := int(s.lamps[i].circuit) % 3 != 2
			if red_or_yellow and _recalled(s, ph) and _across(s, ph) > 0:
				# It has its green already and rests in it. It only leaves that for somebody who crosses.
				var q := _across(s, ph)
				if not _recalled(s, q):
					_open()
				_enter("rec%d" % q, "options", "MIN RECALL %d" % q, "", _recalled(s, q), "Put phase %d on MIN RECALL." % q, "Phase %d stays green until somebody wants to cross, and nobody has come along. With the other street on recall it has to turn yellow and red every cycle, and you see the new light without waiting for a car." % ph)
				continue
			if not _recalled(s, ph):
				_open()
			_enter("rec%d" % ph, "options", "MIN RECALL %d" % ph, "", _recalled(s, ph), "Put phase %d on MIN RECALL." % ph, "Nobody has come along to call for it. On recall it gets its turn every cycle, and you see the new light without waiting for a car.")
	_add("lit", seen[0][1], ["wait", "view:near"], "Watch until every new light has come on once.", "A wire that isn't seated shows up now, and not on the way home. An arrow may have to wait for a car.")


## The phase that has to run for a light for traffic to come on, or 0. A flashing arrow comes with the green across from it.
static func _phase_of(s: SignalSite, i: int) -> int:
	var ch := int(s.lamps[i].circuit) / 3
	var ph := ch if ch < 9 else (ch - 13) * 2 + 2 if ch in range(13, 17) else 0
	return ph if s.lamps[i].head >= 0 and ph > 0 and s.ctl.prog.in_use[ph] else 0


static func _recalled(s: SignalSite, ph: int) -> bool:
	return s.ctl.prog.recall[ph] or s.ctl.prog.max_recall[ph]


## A phase of the other street, one for traffic straight ahead if there is one, or 0.
static func _across(s: SignalSite, ph: int) -> int:
	for q: int in [4, 8, 2, 6, 3, 7, 1, 5]:
		if Controller.GROUP[q] != Controller.GROUP[ph] and s.ctl.prog.in_use[q] and not s.ctl.prog.omit[q]:
			return q
	return 0


## Recall that was only for the work comes off again, unless the timing sheet has it or a broken loop needs it.
func _recall_off(s: SignalSite, phases: Array, why: String) -> void:
	if _sheet.is_empty():
		_sheet = SignalSite.new(s.d, game.signals.clock).ctl.prog
	for ph: int in phases:
		var deaf := s.ctl.detectors.any(func(d: Dictionary) -> bool: return int(d.phase) == ph and d.get("failed", false))
		if ph > 0 and s.ctl.prog.recall[ph] and not _sheet.recall[ph] and not deaf:
			_add("open", _cab().open, ["use", "cab:door"], "Go back to the cabinet and open it.")
			_enter("rec_off%d" % ph, "options", "MIN RECALL %d" % ph, "", false, "Take phase %d off MIN RECALL." % ph, why)


func _turned(s: SignalSite, _c: Cabinet) -> void:
	var hi: int = s.turned.keys()[0]
	_read("see", "view:head:%d" % hi, "Find the head that points the wrong way.", "The lights and the timing are right. This one got knocked around, so its own drivers can't see it and another street's drivers might obey it. That's worse than dark.", "One head is pointing the wrong way.")
	_reach(_view().head_at[hi], "head")
	_up(hi)
	_add("fix", false, ["hold", "view:head:%d" % hi], "Turn it back to face its own approach, and tighten it.", "Point at the top edge of its housing, above the lenses.")


func _walk_head(s: SignalSite, c: Cabinet) -> void:
	_head(s, c)


## The old head down, and the new one up. The signal flashes meanwhile and the wires to it are off in the cabinet.
func _head(s: SignalSite, c: Cabinet) -> void:
	var h: int = _job.info.hurt.head
	var at := "view:" + HeadSwap.name_of(h)
	var st: int = s.broken[h].stage if s.broken.has(h) else -1
	var want := HeadSwap.right(s, h)
	var part: String = HeadSwap.PARTS[want.type]
	var bad := HeadSwap.misfit(s, h)
	_read("see", at, "Find the broken %s." % ("signal head" if h >= 0 else "walk signal"), {
		"visor": "Its visor is torn. Without one the sun washes the light out, and drivers from the side can see it.", "door": "The door that holds its lens hangs open. Rain gets in, and the next truck can shake it off.",
		"crack": "It's cracked through. Water gets in, and pieces come down on the road.", "tilt": "It's hanging by what's left of its bolts. That can come down."}[_job.info.hurt.what] + " The housing can't be mended up there. The whole head gets changed.", "The housing is broken. It needs a new head.")
	_read("note", at, "Write down what kind it is.", "The new one has to match: %s." % HeadSwap.describe(want), "It takes %s." % HeadSwap.describe(want))
	var chs := HeadSwap.channels(s, h)
	if HeadSwap.live(s, h):
		_open()
		_add("flash", c.sw.flash, ["use", "cab:sw:SIGNALS"], "Put SIGNALS on FLASH.", "Drivers get a flashing light to go by while this head is gone. If it ran, one street would be without a signal.")
		for ch in chs:
			_add("lift", c.lifted.has(ch), ["hold", "cab:terms/%d" % ch], "Lift the field wires of channel %d." % ch, "In flash the wires to that head still carry 120 volts. With them off here, they're dead up there. The other heads on this channel go dark too, so don't take longer than you need.")
	if bad and st < 0:
		_read("misfit", at, "This isn't the right one.", "It should be: %s. It has to come down again." % HeadSwap.describe(want))
	var have := Kit.carried.any(func(k: Dictionary) -> bool: return k.type == part and k.new and _fits(k, want))
	# The only one of its kind may be the wrong one up there: then it comes down first, and can be asked for again.
	if st >= 0 and not s.fresh.has(h) or bad and (have or int(Kit.stock.get(part, 0)) > 0):
		if not have and Kit.carried.size() >= Kit.CARRY:
			_add("room", false, ["fetch", "truck:bins"], "Put something back in the truck.", "You need room for the new head.")
		if not have and int(Kit.stock.get(part, 0)) <= 0:
			_read("none", "truck:bins", "There's no such head left on the truck.", "Order one at the parts bins, or on the tablet. A courier brings it today.")
		_add("fetch", have, ["fetch", "truck:bins", part, want], "Get the new head from the truck: %s." % Kit.low(part), "Ask for it the way you wrote it down: %s." % HeadSwap.describe(want))
	if h >= 0:
		_reach(_view().head_at[h], "head")
		_up(h)
	if st == HeadSwap.HUNG or bad and st < 0:
		_add("unwire", false, ["hold", at], "Take its wires off.", "Open the back of the top section. Every wire goes to its own terminal, and they're marked by color.")
	elif st == HeadSwap.LOOSE:
		_add("lower", false, ["hold", at], "Unbolt it and lower it to the truck.", "Tie the rope on before you take the last bolt out. It weighs as much as a big dog.")
	elif st == HeadSwap.GONE:
		_add("hang", false, ["hold", at], "Hang the new head on the bracket.", "Leave the bolts a little loose. You aim it later.")
	elif s.fresh.has(h):
		_wires(s, h)
		_add("aim", absf(HeadSwap.off(s, h)) < 0.01, ["hold", at], "Aim it and tighten the bolts.", "It should face the drivers who wait for it, and no one else." if h >= 0 else "It should face the people across the street.")


func _fits(k: Dictionary, want: Dictionary) -> bool:
	return HeadSwap.clean(k.get("spec"), want.type) == want


## Each wire to its own light, from the top.
func _wires(s: SignalSite, h: int) -> void:
	var w: Array = s.fresh[h].wires
	var on := HeadSwap.lamps(s, h)
	for k in w.size():
		if w[k] >= 0 and w[k] != k:
			_add("cross", false, ["hold", "view:mod:%d" % on[k]], "Take the %s wire off again." % HeadSwap.wire(s, h, w[k]), "It's on the wrong light. The cabinet would never notice, but every driver would." if h >= 0 else "It's on the wrong one. People would get the walk when they should wait, and the cabinet would never notice.")
			return
	for k in w.size():
		if w[k] < 0:
			var it := HeadSwap.wire(s, h, k)
			_add("pick%d" % k, HeadSwap.held(s, h) == k, ["use", "view:mod:%d" % on[k]], "Pick the %s wire." % it)
			_add("join%d" % k, false, ["hold", "view:mod:%d" % on[k]], "Join the %s wire." % it, "Each one goes to the light it's named for, from the top down. Crossed wires show the wrong color, and nothing in the cabinet can tell." if h >= 0 else "The hand and the walking person each have their own. Crossed, they'd send people out in front of cars, and nothing in the cabinet can tell.")
			return


## The wires go back on in the cabinet before anything can be seen lit.
func _lights_back() -> void:
	var c: Cabinet = _job.site.cab
	for ch: int in c.lifted:
		_add("land", false, ["hold", "cab:terms/%d" % ch], "Reconnect the field wires of channel %d." % ch, "Do it while the signal is still in flash.")
	for k: String in ["main", "signal"]:
		_add("brk", c.breaker[k], ["use", "cab:breaker:" + k], "Turn the %s breaker on." % k.to_upper())
	_add("sw", not c.sw.flash, ["use", "cab:sw:SIGNALS"], "Put SIGNALS on AUTO.", "It runs again, and you can see the new head work.")
	if c.m_state == Cabinet.M_FAULT and c.fault in Cabinet.LATCHED:
		_look_mmu("Read the monitor before you clear it.", "It tripped while the wires were off.")
		_add("reset", false, ["use", "cab:mmu/reset"], "Press RESET on the monitor.")


func _button_dead(s: SignalSite, _c: Cabinet) -> void:
	var pj := _no_call(s)
	_add("volts", _seen.has("v:button:%d" % pj), ["meter", "view:button:%d" % pj], "Hold the meter on the button's wire.", "The cabinet sends a small voltage out to every button. If it gets here, the wire is good.")
	_read("so", "view:button:%d" % pj, "About %d volts, and it stays there when you press." % s.rest_volts(), "A good button pulls it down to almost nothing for as long as it's pressed. This one's contact never closes.", "The wire is good. The button's contact doesn't close.")
	_fetch("push_button", false)
	_add("fix", false, ["hold", "view:button:%d" % pj], "Change the button.")


## The press that brings no call. Returns the button.
func _no_call(s: SignalSite) -> int:
	var pj: int = s.stuck_button.keys()[0]
	var ph := int(s.d.peds[pj].phase)
	_add("press", _seen.has("pressed"), ["use", "view:button:%d" % pj], "Press the button the caller reported.", "The controller should get a call for the walk on phase %d." % ph)
	_open()
	_page("status", "status", "Open the controller's status page.", "Pedestrian calls show here as they come in.")
	_read("none", "cab:ctl", "There's no P under phase %d." % ph, "A good button leaves a call here until the walk is served. This one left nothing, so the press never got through.", "Pressing the button brings no call for phase %d." % ph)
	return pj


func _button_wire(s: SignalSite, _c: Cabinet) -> void:
	var pj := _no_call(s)
	var ph := int(s.d.peds[pj].phase)
	_add("out", _seen.has("v:walk:%d" % ph), ["meter", "cab:walks/%d" % ph], "Meter the button terminal for phase %d." % ph, "The buttons' wires come in here. The cabinet puts about %d volts on them, and a press pulls that down." % s.rest_volts(), "The cabinet sends out its voltage for the buttons.")
	_add("volts", _seen.has("v:button:%d" % pj), ["meter", "view:button:%d" % pj], "Now meter the wire at the button.", "If the same voltage gets here, the button is bad. If not, it's the way here.")
	_read("so", "view:button:%d" % pj, "Nothing gets here.", "It leaves the cabinet and never arrives. The other buttons still work, so the break is in this one's own wire, where it's joined behind the button. A new button wouldn't help.", "The voltage never gets to the button: its wire is broken.")
	_fetch("splice", false)
	_add("fix", false, ["hold", "view:button:%d" % pj], "Mend the wire.")


func _button_stuck(s: SignalSite, _c: Cabinet) -> void:
	var pj: int = s.stuck_button.keys()[0]
	var ph := int(s.d.peds[pj].phase)
	_open()
	_page("status", "status", "Open the controller's status page.", "Somebody, or something, is calling for the walk. See which.")
	_read("p", "cab:ctl", "There's always a P under phase %d." % ph, "It comes straight back after every walk, with nobody at the curb. A button on that crossing is stuck in.", "Phase %d has a walk call that never clears." % ph)
	_add("out", _seen.has("v:walk:%d" % ph), ["meter", "cab:walks/%d" % ph], "Meter the button terminal for phase %d." % ph, "At rest it has about %d volts, and a press pulls it down to almost nothing. It's down now, with nobody there." % s.rest_volts(), "Something holds the button wires of phase %d down." % ph)
	_add("off", s.unhooked.has(pj) or _seen.has("loose:button:%d" % pj), ["unhook", "view:button:%d" % pj], "Take the wire off the button that looks pushed in.", "All the buttons for phase %d share one circuit, so they all read the same. Take them off one at a time." % ph)
	_add("up", _seen.has("loose:button:%d" % pj), ["meter", "view:button:%d" % pj], "Meter the wire you took off.", "If the voltage comes back, this was the one. If it stays down, hook it up again and try the next.")
	_read("so", "view:button:%d" % pj, "It's back up to about %d volts." % s.rest_volts(), "With this button off the circuit, nothing holds it down anymore.", "With this button's wire off, the voltage comes back.")
	_fetch("push_button", false)
	_add("fix", false, ["hold", "view:button:%d" % pj], "Change the button that's stuck.")


func _pole(s: SignalSite, _c: Cabinet) -> void:
	var pi: int = s.fallen.keys()[0] if not s.fallen.is_empty() else int(_job.info.get("pole", 0))
	var down: bool = s.fallen.has(pi) and s.fallen[pi].stage == 1
	var at := _view().poles[pi].global_position
	_read("see", "view:pole:%d" % pi, "Stay clear of the pole.", "Its wires are torn and may still be live. Look, but don't touch. The first job is in the cabinet, not here.")
	if down:
		_open()
	_add("dead", not s.pole_live(pi) or not down, ["use", "cab:breaker:signal"], "Open the SIGNAL breaker.", "Now the wires on the ground are dead. The intersection is dark, which is better than a live wire on the ground.", "The field wires are dead.")
	_add("cut", not down, ["hold", "view:fallen:%d" % pi], "Cut the wires and clear away the pole.")
	_reach(at, "foundation", "" if game.bikes.by_bike() else " Or point at the foundation and hold {work}, and the truck is brought there.")
	_add("fix", false, ["hold", "view:stump:%d" % pi], "Set the new pole on the old foundation.", "The bolts are still good. The poles are made to break away and leave them behind.")


# ---------------------------------------------------------------- timing and detection

func _clock(_s: SignalSite, _c: Cabinet) -> void:
	_read("see", "view:near", "Watch the signal.", "It runs, and it changes. It's just out of step with its neighbors. Signals on a street stay together by the clock: each knows the time and starts its green at its own moment.")
	_open()
	_page("time", "clock", "Open the controller's clock page.", "Compare it with the time at the top left of the screen.")
	_read("wrong", "cab:ctl", "The controller's clock is hours off.", "So it's running the plan for a different time of day.", "The controller's clock is hours wrong.")
	_enter("fix", "clock", "SYNC NOW", "", false, "Set the clock from the network.", "")


func _yellow(s: SignalSite, _c: Cabinet) -> void:
	_timing_check(s, "The yellow has to give drivers time to stop or get through. It's based on the speed: 1 second to react, then the time to brake.")


func _ped(s: SignalSite, _c: Cabinet) -> void:
	_timing_check(s, "The hand has to flash long enough for someone to finish crossing at 3.5 feet a second.")


func _walk_short(s: SignalSite, _c: Cabinet) -> void:
	_timing_check(s, "The walk sign has to be on for at least 7 seconds, so that people can see it and step off the curb. The flashing hand after it is for finishing the crossing.")


func _free_run(_s: SignalSite, _c: Cabinet) -> void:
	_read("see", "view:near", "Watch the signal.", "It runs, and it changes. It's just out of step with its neighbors. Signals on a street stay together by the clock and by a shared plan.")
	_open()
	_page("time", "clock", "Open the controller's clock page.", "A clock that's wrong would do this. Compare it with the time at the top left of the screen.", "The clock is right, so it isn't that.")
	_page("mode", "coord", "Open the coordination options.", "MODE says where the controller gets its plan from. TOD is the time of day.", "MODE isn't on TOD, so it ignores the day plan.")
	_enter("fix", "coord", "MODE", "", false, "Put MODE back on TOD.", "On FREE it runs by itself, for whoever comes. That's handy for a test, and wrong for a street with a green wave. ENTER goes from one choice to the next.")


func _ped_recall(s: SignalSite, _c: Cabinet) -> void:
	var ph := int(_job.info.phase)
	_open()
	_page("status", "status", "Open the controller's status page.", "Something is calling for the walk. See which.")
	_read("p", "cab:ctl", "The walk of phase %d comes every cycle." % ph, "It comes with nobody at the curb. A button that's stuck in would do that. So would the program.", "Phase %d gets a walk every cycle." % ph)
	_add("out", _seen.has("v:walk:%d" % ph), ["meter", "cab:walks/%d" % ph], "Meter the button terminal for phase %d." % ph, "At rest it has about %d volts, and a press pulls it down to almost nothing." % s.rest_volts(), "The button wires have their full voltage, so no button is held in.")
	_page("look", "peds", "Open the pedestrian timing.", "If no button asks for the walk, the controller does it by itself. Look at the RECALL row.", "RECALL is on for phase %d." % ph)
	_enter("fix", "peds", "RECALL %d" % ph, "", false, "Take phase %d off RECALL." % ph, "That gives a walk every cycle whether anybody is there or not. It's right downtown, where people cross all day, and this crossing has a button.")


func _max_recall(_s: SignalSite, _c: Cabinet) -> void:
	var ph := int(_job.info.phase)
	_read("see", "view:near", "Watch the side street.", "It gets a long green with nobody on it.")
	_open()
	_page("status", "status", "Open the controller's status page.", "Look at the VEH CALL row. A D is a car on a detector.")
	_read("m", "cab:ctl", "Phase %d has an M." % ph, "Not a D, so no detector is calling. M is MAX RECALL: the program asks for the longest green, every cycle.", "The call on phase %d is MAX RECALL, not a car." % ph)
	_enter("fix", "options", "MAX RECALL %d" % ph, "", false, "Take phase %d off MAX RECALL." % ph, "People set it to test a signal or to keep it going while the detection is out. Its detectors work now.")


func _omit(_s: SignalSite, _c: Cabinet) -> void:
	var ph := int(_job.info.phase)
	_read("see", "view:near", "Watch the left turn on %s." % _street_of_left(ph), "Everybody else gets a turn, and that arrow is skipped. It could be the lamp, the detector or the controller.")
	_open()
	_look_mmu("Read the monitor.", "A dead lamp circuit would trip it.")
	_page("status", "status", "Open the controller's status page.", "See whether anybody's call for phase %d gets through, and whether it is ever NEXT." % ph, "Phase %d can have a call, and never comes up as NEXT." % ph)
	_enter("fix", "options", "OMIT %d" % ph, "", false, "Take phase %d off OMIT." % ph, "OMIT means it is never served, no matter who waits. It's meant for a closed lane, and the lane is open again.")


func _street_of_left(ph: int) -> String:
	for a: Dictionary in _job.site.approaches:
		if int(a.leftPhase) == ph:
			return "%s %s" % [a.street, a.bound]
	return "phase %d" % ph


func _passage(s: SignalSite, _c: Cabinet) -> void:
	var ph := int(_job.info.phase)
	var want := float(_job.info.get("was", 2.5))
	_read("see", "view:near", "Watch the side street.", "Its green ends with cars still coming. Each car that passes the detector should add a little time, enough for the next one to get there.")
	_open()
	_page("status", "status", "Open the controller's status page.", "ENDED BY says why the last green stopped. MAX is the time limit, GAP is no more cars.", "The side street's green ends on GAP, not on MAX.")
	_add("sheet", _seen.has("paper"), ["use", "cab:papers"], "Read the timing sheet in the door pouch.", "The approved values. Look at Passage for phase %d." % ph, "The timing sheet gives %.1f seconds of passage." % want)
	_page("times", "timing", "Open the controller's phase times.", "Compare the passage time with the sheet.", "The controller has 0.5 seconds.")
	_enter("fix", "timing", "%s %d" % ["GAP,EXT" if _cab().panel is RackPanel else "PASSAGE", ph], str(roundi(want * 10.0)), false, "Set the passage time of phase %d to %.1f." % [ph, want], "Half a second isn't enough for the next car, even when it's close behind. In tenths: for %.1f, type %d." % [want, roundi(want * 10.0)])


func _bike_min(s: SignalSite, _c: Cabinet) -> void:
	_timing_check(s, "A car is moving two seconds after the green. A rider starts slowly from a stop and crosses at about ten miles an hour. The minimum green has to be long enough for that, or the other street gets its green with somebody still in the middle.")


func _timing_check(s: SignalSite, why: String) -> void:
	_open()
	_page("check", "check", "Open the controller's DATABASE CHECK.", why)
	_read("bad", "cab:ctl", "It lists the values that are too short.", "Each line is a phase, what it has and what it needs. The timing sheet in the door says the same. A wrong number here hurts people, but nothing trips, so nobody finds it until someone complains.", "The timing in the controller is shorter than the street needs.")
	_longer(s)


## Sets the first value that is too short to what the street needs.
func _longer(s: SignalSite) -> void:
	var bad := s.ctl.audit()
	if bad.is_empty():
		return
	var e: Array = bad[0]
	var field: String = {"yellow": "YELLOW", "red": "RED CLR", "ped_clear": "PED CLR", "walk": "WALK", "bike_min": "BIKE MN", "track_grn": "TRACK GRN"}[e[1]]
	if e[1] == "track_grn":
		_enter("fix", "preempt", field, str(roundi(e[3])), false, "Set TRACK GRN to %d." % roundi(e[3]), "It has to be long enough to empty the track before a train.")
		return
	var tenths: bool = e[1] in ["yellow", "red"]
	_enter("fix", "timing" if tenths or e[1] == "bike_min" else "peds", "%s %d" % [field, e[0]], str(roundi(e[3] * 10.0)) if tenths else str(ceili(e[3])), false, "Set %s of phase %d to %s." % [field, e[0], ("%.1f" % e[3]) if tenths else str(ceili(e[3]))], "%d value%s to go.%s" % [bad.size(), "" if bad.size() == 1 else "s", " In tenths: for 4.1, type 41." if tenths else ""])


func _split(s: SignalSite, _c: Cabinet) -> void:
	if _sheet.is_empty():
		_sheet = SignalSite.new(s.d, game.signals.clock).ctl.prog
	var p := s.ctl.prog
	_read("see", "view:near", "Watch the left turn.", "Its arrow ends with cars still coming. An arrow may end because the cars stopped coming (GAP) or because it hit its time limit (MAX).")
	_open()
	_add("sheet", _seen.has("paper"), ["use", "cab:papers"], "Read the timing sheet in the door pouch.", "The approved values. Look at Max 1 for phases 1 and 5.", "The timing sheet has the approved maximum.")
	_page("times", "timing", "Open the controller's phase times.", "Compare MAX 1 with the sheet.", "MAX 1 for the left turns is far below the sheet.")
	for q: int in [1, 5]:
		if p.in_use[q] and (p.max1[q] < 12.0 or p.max1[q] > 40.0):
			var v := int(clampf(_sheet.max1[q], 12.0, 40.0))
			_enter("fix", "timing", "MAX 1 %d" % q, str(v), false, "Set MAX 1 of phase %d to %d." % [q, v], "Somebody typed it wrong, or was trying something and forgot to change it back.")


func _evp_dead(_s: SignalSite, _c: Cabinet) -> void:
	_read("see", "view:near", "Look at the mast arms.", "The small dark tube on top of each arm is a detector. It watches for the flashing emitter on a fire engine up to a quarter mile away, and asks for a green through a card in the cabinet. The signal itself is running fine.")
	_open()
	_look_mmu("Read the monitor.", "Always first. It has nothing to report here: a signal that ignores a fire engine doesn't count as a fault.")
	_read("card", "cab:evp", "Look at the preemption card, the blue one at the end of the detector rack.", "Its power light is off, but the cards beside it are lit. Press TEST and nothing happens.", "The preemption card is dead.")
	_change("evp", "evp_card", "Without it, fire engines have to creep through every red.")


func _evp_stuck(_s: SignalSite, _c: Cabinet) -> void:
	var q: int = _job.info.phase
	_read("see", "view:near", "Watch the signal for a cycle.", "One street gets its green and keeps it, with nobody there and people waiting on the other. Then it lets go for half a minute, and does it again.")
	_open()
	_page("status", "preempt", "Open the controller's PREEMPT page.", "Something is telling it to hold that street.")
	_read("pre", "cab:ctl", "It shows a preempt for phase %d." % q, "The controller thinks a fire engine is coming. After two minutes it gives up on the call. That's the pause you saw.", "The controller is getting a fire engine's call on phase %d." % q)
	_read("card", "cab:evp", "Look at the preemption card.", "The light for phase %d is on. The others are out. The card works, so the detector for that street is calling on its own. There's probably water in it." % q, "The detector for %s calls with no engine there." % _street(q))
	_fetch("evp_detector", false)
	var hi := _view().evp_head(q)
	_reach(_view().head_at[hi], "arm")
	_up(hi)
	_add("fix", false, ["hold", "view:evp:%d" % q], "Change the detector on top of the arm.", "Aim the new one straight up the street.")


func _rail_stuck(_s: SignalSite, _c: Cabinet) -> void:
	_read("see", "view:near", "Watch the signal, then the crossing.", "The main road keeps going, and the street that crosses the track never gets a turn. The gates are up and there's no train.")
	_open()
	_look_mmu("Read the monitor.", "MONITOR OK. Nothing unsafe is showing. The signal is doing what it's been told to do.")
	_page("status", "preempt", "Open the controller's PREEMPT page.", "This signal is wired to the crossing. When a train comes it clears the track, then holds the street that crosses it.")
	_read("pre", "cab:ctl", "INPUT says TRAIN.", "There isn't one. The circuit from the railroad is closed while the line is clear and opens for a train. So a broken wire or a dead relay looks just like a train. That way it fails safe.", "The controller is being told there's a train.")
	_add("volts", _seen.has("v:rail"), ["meter", "cab:rail"], "Meter the railroad's circuit on its terminals.", "24 volts here means the railroad says: no train.", "The railroad's circuit has 24 volts on it. The railroad says there's no train.")
	_add("out", _seen.has("v:link"), ["meter", "cab:link"], "Meter the interconnect relay beside it.", "It should pass that along to the controller.", "Nothing comes out of the relay.")
	_change("link", "rail_relay", "The railroad's side of the terminals belongs to the railroad. This relay is ours.")


func _rail_short(s: SignalSite, _c: Cabinet) -> void:
	_read("see", "view:near", "Look at how far the stop line is from the track.", "Room for three or four cars. When a train is coming the signal has to give that street a green, long enough for the last car to start and get clear. Only then can it hold that street.")
	_open()
	_page("status", "preempt", "Open the controller's PREEMPT page.", "It has the green that clears the queue off the track.")
	var need: int = roundi(s.ctl.prog.rail_need)
	_read("short", "cab:ctl", "TRACK GRN is far too short.", "It takes two seconds for the first car to move, and more for each one behind it. The timing sheet in the door says %d seconds." % need, "The track green is too short to clear a queue.")
	_enter("fix", "preempt", "TRACK GRN", str(need), false, "Set TRACK GRN to %d." % need, "Nothing trips for this. It just waits for a train and a full queue on the same day.")


func _det_card(_s: SignalSite, _c: Cabinet) -> void:
	var n: int = _job.info.card
	_read("see", "view:near", "Watch the side street or the left turn.", "Cars wait and wait. The controller only gives a green to a movement that asks for one. Here a %s does the asking, through a card in the cabinet." % Sensors.seen_by(_job.site))
	_open()
	_read("card", "cab:det%d" % n, "Watch the lights on detector card %d." % n, "A light should come on each time a car stops at the line. The other cards blink as cars pass. This one stays dark with cars waiting.", "Detector card %d sees nothing." % n)
	_change("det%d" % n, _job.site.card_part(), "The card failed quietly. Nothing trips for this, so people sit at a red until somebody calls it in.")


## Plugs into the card a device feeds, and looks at what it shows.
func _see_card(i: int, know: String) -> void:
	var n: int = _job.site.sensors[i].card
	_open()
	_add("card", _seen.has("look:card%d" % n), ["use", "cab:det%d" % n], "Plug into card %d and see what it sees." % n, "Each card shows its own street. Look at the picture first, then at the boxes on it.", know)


## Up to a device in the bucket.
func _to_sensor(i: int) -> void:
	var at: Vector3 = _job.site.sensors[i].at
	_reach(at, "device")
	var up: bool = not game.player.perch.is_empty() and game.player.perch.at.distance_to(at) < 3.0
	_add("up", up, ["use", "view:sensor:%d" % i], "Go up to it in the bucket.", "Point at it from the ground and press {use}.")


func _nobody() -> void:
	_read("see", "view:near", "Watch the side street.", "It gets a long green every time, with nobody there. The controller is being told somebody's waiting.")


func _waits() -> void:
	_read("see", "view:near", "Watch the side street.", "Cars wait and the light never turns for them. The controller only gives a green when it's asked, and nothing is asking for them.")


func _cam_dead(_s: SignalSite, _c: Cabinet) -> void:
	_new_device("NO VIDEO: the camera for this street is dead.")


func _radar_dead(_s: SignalSite, _c: Cabinet) -> void:
	_new_device("NO DATA: the radar for this street is dead.")


func _fish_dead(_s: SignalSite, _c: Cabinet) -> void:
	_new_device("NO VIDEO: the one camera over the intersection is dead.")


func _puck_hub(_s: SignalSite, _c: Cabinet) -> void:
	_new_device("Every sensor in the road went quiet at once: the hub is dead.")


func _new_device(know: String) -> void:
	var i: int = _job.info.sensor
	var q: Dictionary = _job.site.sensors[i]
	_nobody()
	_see_card(i, know)
	_read("safe", "cab:det%d" % q.card, "Nothing comes in from it, and the card holds a call.", "It's designed to fail that way. A street that gets a green it doesn't need is a nuisance. On a street that never gets one, people run the red.")
	_fetch(Sensors.TYPES[q.type][1], false)
	_to_sensor(i)
	_add("fix", false, ["hold", "view:sensor:%d" % i], "Take the old one down and fit the new one.")


func _cam_dirty(_s: SignalSite, _c: Cabinet) -> void:
	_nobody()
	_see_card(_job.info.sensor, "The picture is gray and smeared: the glass is dirty.")
	_to_sensor(_job.info.sensor)
	_add("fix", false, ["hold", "view:sensor:%d" % _job.info.sensor], "Clean the glass and set the aim.", "It's salt and road film. It should be cleaned about once a year, but nobody ever does.")


func _cam_aim(_s: SignalSite, _c: Cabinet) -> void:
	_waits()
	_see_card(_job.info.sensor, "The picture is sharp and shows the wrong place: the camera has turned.")
	_to_sensor(_job.info.sensor)
	_add("fix", false, ["hold", "view:sensor:%d" % _job.info.sensor], "Aim it down the lanes and tighten it.")


func _radar_aim(_s: SignalSite, _c: Cabinet) -> void:
	_waits()
	_see_card(_job.info.sensor, "The radar's cars run beside the lanes: it's been turned.")
	_to_sensor(_job.info.sensor)
	_add("fix", false, ["hold", "view:sensor:%d" % _job.info.sensor], "Set the aim and tighten it.")


func _zones(s: SignalSite, _c: Cabinet) -> void:
	var i: int = _job.info.sensor
	_waits()
	_see_card(i, "The picture is good. The zones aren't where the cars stop.")
	_add("fix", false, ["zones", "cab:det%d" % s.sensors[i].card], "Move the zones over the lanes, up to the stop line, and save them.", "Plug back in and use the buttons under the picture. A box should turn red when a car stops in it.")


func _puck_flat(s: SignalSite, _c: Cabinet) -> void:
	var i: int = _job.info.det
	_waits()
	_see_card(0, "Sensor %d has a dead battery and has gone silent." % (i + 1))
	_fetch("det_puck", false, "The battery is sealed inside, so you replace the whole sensor.")
	var ph := int(s.ctl.detectors[i].phase)
	if not s.ctl.detectors[i].get("flat", false):
		return
	_enter("rec", "options", "MIN RECALL %d" % ph, "", s.ctl.prog.recall[ph] or s.ctl.prog.soft_recall[ph], "Put phase %d on MIN RECALL while you work." % ph, "Nobody in that lane gets a green while its sensor is dead, so a car would stand right where you have to kneel. Recall sends them on every cycle.")
	var at: Vector3 = _view().puck_at.get(i, s.at)
	var tr := game.truck
	_add("reach", tr.can_reach(at), ["drive", "truck:bins"], "Park the truck by the lane, before the stop line.", "It shields you from the traffic. Never kneel in a lane without it.")
	_add("cones", tr.cones, ["cones", "truck:cones"], "Set out the cones.", "They are at the back of the truck.")
	_add("fix", false, ["hold", "view:puck:%d" % i], "Core out sensor %d and set the new one." % (i + 1), "Drill a four-inch hole, a little over two inches deep. Then epoxy over the top.")


func _loop(s: SignalSite, _c: Cabinet) -> void:
	var i: int = _job.info.det
	var d: Dictionary = s.ctl.detectors[i]
	var ph := int(d.phase)
	_read("see", "view:near", "Watch the side street.", "It gets a green with nobody there, every time. The controller thinks a car is waiting.")
	_open()
	_read("card", "cab:det%d" % s.card_of(i), "Light %d on this card never goes out." % (i + 1 if s.by_phase.is_empty() else (s.light_of(i) - 1) % 2 + 1), "The lane is empty and it still says car. A broken loop does that: the card fails toward a call so nobody gets forgotten. The other light on the same card comes and goes, so the card is good.", "Detector %d calls all the time, and its card works: the loop is broken." % (i + 1))
	_enter("off", "detectors", "DET %d OFF" % (i + 1), "", d.failed, "Mark detector %d as FAILED in the controller." % (i + 1), "A new loop means cutting the road, and that's a job for another day. Until then the controller shouldn't listen to this one.", "The broken loop is ignored.")
	_enter("rec", "options", "MIN RECALL %d" % ph, "", s.ctl.prog.recall[ph] or s.ctl.prog.soft_recall[ph], "Put phase %d on MIN RECALL." % ph, "With no detector it can't ask for a green. Recall gives it a short one every cycle.")


## Only where the backup has a cabinet of its own: see SignalGear.
func _bbs(_s: SignalSite, c: Cabinet) -> void:
	_read("see", "view:near", "Look at the signal.", "It runs like any other, and it will until the power goes out. The alarm is about what happens then: with dead batteries this corner goes dark in the same second as the street lights.")
	_add("open_b", c.bbs_open, ["use", "cab:bbs_door"], "Open the battery cabinet on the side of the big one.")
	_read("says", "cab:bbs_unit", "The screen says BATTERY FAULT.", "The inverter tests its batteries by itself every week. It lets them carry the load for a moment and watches the voltage. This set fell flat.", "The backup says BATTERY FAULT.")
	_add("string", _seen.has("v:string") or not c.bbs.in, ["meter", "cab:bbs"], "Meter the battery string.", "Never change four batteries on a screen's word. Four 12 volt batteries in a row, on charge, should read about 54 volts.", "31 volts on the string: at least one battery is dead.")
	var good: bool = c.bbs.in and c.bbs.bad.is_empty()
	_fetch("bbs", good, "All four go together. One old battery ruins three new ones.")
	_add("bypass", c.bypass or good, ["use", "cab:bypass"], "Turn the switch to BYPASS.", "The signal now runs straight from the street, and the batteries are cut off from the inverter. Nothing on the street changes.")
	_add("pull", not c.bbs.in or good, ["hold", "cab:bbs"], "Take the old batteries out.", "They weigh about sixty pounds each. Lift with your legs.")
	_add("fit", good, ["hold", "cab:bbs"], "Put the new set in and connect it.", "Red to plus, black to minus, and the short jumpers between them.")


# ---------------------------------------------------------------- the end of every call

## What was changed in the controller on the way and would do harm if it stayed.
func _left_wrong(s: SignalSite, cab: Cabinet3D) -> void:
	var wrong := Jobs.left_wrong(s)
	if wrong.is_empty():
		return
	_add("open", cab.open, ["use", "cab:door"], "Go back to the cabinet and open it.")
	for p in range(1, 9):
		if s.ctl.prog.omit[p]:
			_enter("omit", "options", "OMIT %d" % p, "", false, "Take phase %d off OMIT." % p, "On OMIT it never gets a green, no matter who waits.")
	for q in Jobs.unheard(s):
		for i in s.ctl.detectors.size():
			var d: Dictionary = s.ctl.detectors[i]
			if int(d.phase) != q or not d.get("failed", false):
				continue
			if d.get("open_loop", false):
				_enter("rec", "options", "MIN RECALL %d" % q, "", false, "Put phase %d on MIN RECALL." % q, "Its detector is marked FAILED, so it can't ask for a green. Recall gives it a short one every cycle.")
			else:
				_enter("heard", "detectors", "DET %d OFF" % (i + 1), "", false, "Take the FAILED mark off detector %d." % (i + 1), "This one works. While it's marked, nobody who stops over it gets a green.")
	if s.ctl.prog.mode != "TOD":
		_enter("mode", "coord", "MODE", "", false, "Put the controller's MODE back on TOD.", "On anything else it no longer follows the plan for the time of day.")
	if not s.ctl.audit().is_empty():
		_longer(s)


## The test of the railroad's wire. Whatever keeps one from running or from counting is said, and not only asked for again.
func _rail_test(s: SignalSite, c: Cabinet) -> void:
	var ctl := s.ctl
	if c.mode != Cabinet.NORMAL or ctl.state != Controller.RUN or ctl.stop_time:
		_add("start", false, ["wait"], "Wait for the signal to run again.", "It's still in flash or starting up. A test only shows something once the signal is running.")
	elif not s.rail.is_empty() and s.rail.call and not _job.info.has("calm"):
		_add("train", false, ["wait"], "There's a train now. Wait for it to pass.", "The signal has to be back to normal first. Then you can see a new call begin.")
	elif ctl.rail_test > 0.0 and not _job.info.has("calm"):
		_enter("end", "preempt", "RAIL TEST", "", false, "End this RAIL TEST. Then start a new one.", "It began before you changed the relay, so it doesn't show that the repair works.")
	elif not _job.info.has("calm"):
		_add("calm", false, ["wait"], "Wait a moment for the controller to let the last call go.", "A test shows something only if it begins after that.")
	elif ctl.rail_test > 0.0:
		_add("test", false, ["wait"], "Watch the test: first the green toward the main road, to clear the track. Then the main road alone.", "Never leave a railroad preempt without seeing it run.")
	else:
		_enter("test", "preempt", "RAIL TEST", "", false, "Start a RAIL TEST from the PREEMPT page.", "Never leave a railroad preempt without seeing it run.")


func _finish(s: SignalSite, c: Cabinet) -> void:
	var cab := _cab()
	var j := game.jobs
	known = []
	if not game.player.perch.is_empty():
		_add("down", false, ["lower"], "Come down.")
	var inside: bool = not c.lifted.is_empty() or not (c.breaker.main and c.breaker.signal and c.breaker.aux) or not c.sw.controller or c.sw.stop_time != "AUTO" or c.sw.flash or (c.m_state == Cabinet.M_FAULT and c.fault in Cabinet.LATCHED)
	if inside:
		_add("open", cab.open, ["use", "cab:door"], "Go back to the cabinet and open it.")
	for ch: int in c.lifted:
		_add("land", false, ["hold", "cab:terms/%d" % ch], "Reconnect the field wires of channel %d." % ch, "Leave wires lifted and they become somebody's next fault call.")
	for k: String in ["main", "signal", "aux"]:
		_add("brk", c.breaker[k], ["use", "cab:breaker:" + k], "Turn the %s breaker on." % k.to_upper())
	_add("sw", c.sw.controller, ["use", "cab:sw:CONTROLLER"], "Turn the CONTROLLER switch on.")
	if _job.kind == "puck_flat":
		_recall_off(s, [int(s.ctl.detectors[_job.info.det].phase)], "The new sensor calls for its green when somebody is there. On recall it would get one with nobody waiting.")
	elif _job.info.has("lamps"):
		var of: Array = _job.info.lamps.map(func(i: int) -> int: return _phase_of(s, i))
		_recall_off(s, of + of.filter(func(ph: int) -> bool: return ph > 0).map(func(ph: int) -> int: return _across(s, ph)), "You've seen its lights. From here on it should only get a green when somebody is there.")
	_add("sw", c.sw.stop_time == "AUTO", ["use", "cab:sw:STOP TIME"], "Switch STOP TIME to AUTO.")
	if _job.kind not in Jobs.IN_FLASH or _job.info.has("flashed"):
		_add("sw", not c.sw.flash, ["use", "cab:sw:SIGNALS"], "Put SIGNALS on AUTO.")
	var pol: Array = [["SIGNALS", c.sw.police_signals], ["FLASH", not c.sw.police_flash], ["CONTROL", not c.sw.police_manual]].filter(func(q: Array) -> bool: return not q[1])
	for q: Array in pol:
		_add("pol", cab.police_open, ["use", "cab:police"], "Open the police door.")
		_add("sw", false, ["use", "cab:police:" + q[0]], "Put the police %s switch back to normal." % q[0])
	if c.m_state == Cabinet.M_FAULT and c.fault in Cabinet.LATCHED:
		_look_mmu("Read the monitor before you clear it.", "It tripped as well. What it stored is part of the story, and RESET wipes it out.")
	_add("reset", not (c.m_state == Cabinet.M_FAULT and c.fault in Cabinet.LATCHED), ["use", "cab:mmu/reset"], "Press RESET on the monitor.", "You found the cause and fixed it, so now you can clear it. If the fault is still there it comes right back, and that tells you something too.")
	if _job.kind.begins_with("evp") and not _job.info.has("tested"):
		_add("open", cab.open, ["use", "cab:door"], "Go back to the cabinet and open it.")
		_add("test", false, ["use", "cab:evp"] if s.ctl.pre == 0 else ["wait", "cab:evp"], "Press TEST on the preemption card, and watch the street.", "It makes the same call a fire engine would. The other street gets its yellow, then the called one goes green.")
	if _job.kind.begins_with("rail") and not _job.info.has("tested"):
		_add("open", cab.open, ["use", "cab:door"], "Go back to the cabinet and open it.")
		_rail_test(s, c)
	if _job.kind in Jobs.IN_FLASH and not _job.info.has("flashed"):
		_add("open", cab.open, ["use", "cab:door"], "Go back to the cabinet and open it.")
		_add("test", false, ["use", "cab:sw:SIGNALS"] if not c.sw.flash else ["wait"], "Put SIGNALS on FLASH again and watch every light.", "Both lamps on the flasher should blink in turn, and every street should have a flashing light.")
	_left_wrong(s, cab)
	if _job.info.has("clock") and absf(s.ctl.clock_error) >= 90.0:
		_add("open", cab.open, ["use", "cab:door"], "Go back to the cabinet and open it.")
		_enter("sync", "clock", "SYNC NOW", "", false, "It runs again, but look at its clock. Set it from the network.", "It was off for so long that it lost the time. Leave it like this and the next call is about the wrong timing plan.")
	if Hybrid.is_one(s.d):
		HybridJobs.try_it(self)
	var left := ceili(45.0 - j._ok_t)
	_add("watch", left <= 0, ["wait"], "Watch it run.%s" % ("  %d seconds to go." % left if left < 45 else ""), "Never drive away from a signal you just reset. It flashes for a few seconds as it starts, then runs through its movements." if c.healthy() else "It's starting up: a few seconds of flash, then all red, then the first green.")
	if game.truck.cones:
		_add("cones_in", false, ["cones", "truck:cones"], "Pick up the cones.")
	_add("shut", not cab.open and cab.locked, ["use", "cab:door"], "Close and lock the cabinet.")
	_add("shut_b", not c.bbs_open, ["use", "cab:bbs_door"], "Close the battery cabinet.")
	_add("shut_p", not cab.police_open, ["use", "cab:police"], "Close the police door.")
	var tell := SignalGear.tell(_job.kind, s)
	_add("report", false, ["report"], "File the report on the tablet.", "What gave it away: " + tell if tell != "" else "Say what you found, or that nothing was wrong.")
