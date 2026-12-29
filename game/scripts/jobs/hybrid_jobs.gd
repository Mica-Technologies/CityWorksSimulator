class_name HybridJobs
extends RefCounted
## Trouble at a pedestrian hybrid beacon (Hybrid), for the signal technician. It has the cabinet and the parts of any signal, so its
## faults are those of Jobs. What is different is here: which of them it can have, what people say about them, and how one
## tells that they are there. A beacon that nobody asks is dark, and so is one that has no power: that one stays broken until
## somebody presses its button.

## kind of Jobs.KINDS: [title, what the caller says]
const KINDS := {
	"police_off": ["Crosswalk beacon stays dark", ["I pressed the button at the crosswalk and nothing lit up. Not even the hand. The cars kept coming. How long has it been like this?", "The lights over the crosswalk don't come on at all. My neighbor says it's been days. Drivers wouldn't know, it's always dark when nobody walks."]],
	"ls_open": ["Crosswalk beacon stuck flashing yellow", ["The red lights over the crosswalk came on, but only one of them. Then it all went to flashing yellow, and it hasn't stopped.", "The crosswalk light flashes yellow all day long. Cars don't stop for it anymore, and we can't get across."]],
	"police_flash": ["Crosswalk beacon stuck flashing yellow", ["Police had it flashing for a crash this morning. They left, and it's still flashing yellow. The walk sign is dark.", "It just flashes yellow, hour after hour. Pressing the button does nothing."]],
	"controller_dead": ["Crosswalk beacon stuck flashing yellow", ["The light at the crosswalk has been flashing yellow since the thunderstorm. It never turns red anymore."]],
	"button_dead": ["Crosswalk button does nothing", ["I pushed the button at the crosswalk and waited. The light over the road never came on. On the other side of the road it works.", "The crosswalk button on our side is dead. We have to run for it."]],
	"button_wire": ["Crosswalk button does nothing", ["Ever since the rain, the button on our side of the crosswalk doesn't bring the red light. The one across the road still does."]],
	"button_stuck": ["Crosswalk beacon stops cars for nobody", ["That crosswalk light goes red over and over with nobody there. Pretty soon people will stop paying attention to it.", "We stop, nobody crosses, we go. A minute later it's red again."]],
	"led": ["Crosswalk beacon: a light is out", ["One of the lights over the crosswalk doesn't come on. The one next to it does.", "When the beacon goes, there's a dark hole in it where a light should be."]],
	"led_part": ["Crosswalk beacon: a light is half dark", ["One of the lights over the crosswalk has a big black patch in it when it comes on."]],
	"turned": ["Crosswalk beacon faces the wrong way", ["A truck clipped the lights over the crosswalk. One of them points at the houses now. Drivers from that side can't see it.", "I had the walk sign and a car came right through. The light on his side is twisted around."]],
	"ped": ["Not enough time at the crosswalk", ["I was only halfway over when the beacon went dark and the cars started up. I use a cane. Please give us more time.", "The light lets the cars go while the kids are still in the road."]],
	"walk_led": ["Crosswalk: walk signal dark", ["The red lights stop the cars, but on our side there's no hand and no walking person. You have to guess when to go."]],
	"walk_half": ["Crosswalk: walk signal half dark", ["At our end of the crosswalk you only ever see half of the walk signal. The rest of the time it's blank."]],
	"count_dark": ["Crosswalk: countdown dark", ["The hand flashes at the crosswalk, but the numbers next to it are gone. I'm slow, and I need to know if I'll make it."]],
	"count_wrong": ["Crosswalk: countdown runs out too soon", ["The countdown at the crosswalk gets to zero and the hand keeps flashing for a while. Which one is right?"]],
}
const FLASHING := ["Look at the beacon.", "Yellow flashes for both directions, and it doesn't stop. For a hybrid beacon that means trouble: it should be dark until somebody presses the button, and turn red a few seconds after. Drivers slow down for it now, but nothing makes them stop."]
## What the walk-through says instead, where a beacon is not like a signal: by kind and step, [do, why, know]. An empty one stays
## as it is. {ch}: the channel that has trouble.
const SAYS := {
	"ls_open/see": FLASHING, "police_flash/see": FLASHING, "controller_dead/see": FLASHING,
	"ls_open/means": ["", "While people have their walk, both reds have to be lit. Channel {ch} had none. The monitor won't send anybody out in front of drivers who may not see a red, so it went to flash.", "RED FAIL on channel {ch}: one of the two reds had no voltage."],
	"police_off/see": ["Look at the walk signals, then at the lights over the road.", "A beacon with nobody at the button is dark, so drivers never noticed anything. The hand is what gives it away. It should always be lit, and it isn't."],
	"turned/see": ["Find the light that points the wrong way.", "The lights and the timing are right. This one got knocked around, so its drivers see the side of the housing. They think the beacon is dark, and dark means go.", "One head is pointing the wrong way."],
	"led/see": ["Find the light that never comes on.", "Press the button and watch a whole round: yellow, both reds, then the reds in turn. One lens stays dark. The same light on the other heads works, so the load switch and the wires are good, and it's the module."],
	"led_part/see": ["Find the light with dark patches in it.", "Press the button and watch a whole round. The LEDs in a module hang on strings, and when a string dies, its LEDs go dark. The voltage is still right, so the monitor is happy. The whole module gets changed."],
	"ped/check": ["", "The hand has to flash long enough for someone to finish crossing at 3.5 feet a second. After that the beacon goes dark, and dark means the cars go."],
	"*/watch": ["", "It should be dark for the drivers and show a steady hand to the people on foot. That's a hybrid beacon at rest."],
}
const TELLS := {
	"turned": "The timing and the lights were right. One head pointed off to the side, so its drivers never saw the red.",
	"ls_open": "RED FAIL named one channel, and the walk was on at that moment. The controller had asked for both reds and only one came. The load switch is the part between the two.",
	"police_off": "The hand was dark. The monitor and the controller were both running, so only the lamps had no power, and the police SIGNALS switch is the one that cuts just the lamps.",
	"led": "The same light on the other heads came on, so the circuit was good and one module was dead.",
	"button_stuck": "The beacon began again after every round, with nobody at the button. The voltage only came back with that button's wire off.",
}
const OFTEN := 0.12                 # one call in so many is at a beacon, where it could be: there are few of them


## Those that this one can have, before Jobs looks at what hangs there.
static func suits(kind: String) -> bool:
	return KINDS.has(kind)


## Instead of the words about a signal.
static func word(j: Dictionary, rng: RandomNumberGenerator) -> void:
	if KINDS.has(j.kind):
		j.title = KINDS[j.kind][0]
		j.text = KINDS[j.kind][1][rng.randi() % KINDS[j.kind][1].size()]


## One of its reds gets no voltage. That shows as soon as somebody has their walk, and it was somebody like that who called.
static func one_red(j: Dictionary, rng: RandomNumberGenerator) -> void:
	var s: SignalSite = j.site
	j.info.phase = [Hybrid.LEFT, Hybrid.RIGHT][rng.randi() % 2]
	s.cab.ls[j.info.phase].bad = {"R": "open"}
	run(s, func() -> bool: return s.cab.m_state == Cabinet.M_FAULT)


## A round, wherever its neighbors are in their cycle, until `done`. Its clock ends up where it was.
static func run(s: SignalSite, done: Callable) -> void:
	var clock := s.ctl.clock
	var mate := s.ctl.mate
	s.ctl.mate = null
	for i in 1200:
		if done.call():
			break
		s.ctl.ped_call[Hybrid.PEOPLE] = 1
		s.tick()
	s.ctl.mate = mate
	s.ctl.clock = clock


## A beacon that is dark shows nobody that it works. After the repair it is to be seen through a round.
static func watch(j: Dictionary) -> void:
	var s: SignalSite = j.site
	if not s.awake or not s.cab.healthy():
		j.info.erase("walked")
	elif s.ctl.hy == Hybrid.WALK:
		j.info.walked = true
	elif s.ctl.hy == Hybrid.DARK and j.info.has("walked"):
		j.info.proved = true


static func says(kind: String, id: String, ch: int) -> Array:
	var l: Array = SAYS.get(kind + "/" + id, SAYS.get("*/" + id, []))
	return l.map(func(t: String) -> String: return t.format({"ch": ch}))


# ---------------------------------------------------------------- the walk-through

## The button that is used to try it: one that works.
static func _button(s: SignalSite) -> String:
	for i in s.d.peds.size():
		if s.d.peds[i].get("button", false) and not s.stuck_button.has(i) and not s.unhooked.has(i):
			return "view:button:%d" % i
	return "view:near"


## The lesson: one round, read light by light as it goes by.
static func read_round(c: Coach) -> void:
	var s: SignalSite = c._job.site
	var at := _button(s)
	c._read("rest", "view:near", "Look at the beacon.", "Two reds side by side and one yellow under them. All three are dark, and that's how it rests. A dark traffic signal is broken, and drivers stop for it. A dark hybrid beacon means nobody is crossing, so drivers go.")
	var seen := func(from: int) -> bool: return c._seen.keys().any(func(k: String) -> bool: return k.begins_with("hy") and int(k.trim_prefix("hy")) >= from)
	c._add("ask", seen.call(Hybrid.FLASH_YELLOW), ["use", at], "Press the button.", "It may not start right away. It keeps dark for a while between two rounds, and it waits for a gap behind the cars from the next signal. That way they stop once and not twice.")
	c._add("hy_flash", seen.call(Hybrid.YELLOW), ["wait", "view:near"], "Yellow is flashing.", "For drivers: slow down, somebody wants to cross. For people on foot: wait. The hand is steady.")
	c._add("hy_yellow", seen.call(Hybrid.RED), ["wait", "view:near"], "Now the yellow is steady.", "It means what it means at any signal: red is next, so stop if you can.")
	c._add("hy_red", seen.call(Hybrid.CLEAR), ["wait", "view:near"], "Both reds are on.", "Everybody stops and stays stopped. A moment later the walking person comes on. From here on the monitor watches that both reds really are lit.")
	c._add("hy_turn", seen.call(Hybrid.BUFFER) or c._seen.has("hy_over"), ["wait", "view:near"], "The two reds blink in turn, and the hand flashes.", "This is the part people get wrong. It works like a STOP sign: drivers stop, and go on once their half of the crosswalk is free. People who are already crossing finish. Nobody new starts.")
	c._add("hy_dark", c._seen.has("hy_over"), ["wait", "view:near"], "The hand stops flashing. In a moment it goes dark.", "The time while the hand flashes is what the caller asked about. When it goes dark, the cars go, whether somebody is still in the road or not.", "The round is right: flashing yellow, yellow, both reds, reds in turn, dark. Only the last part felt short.")


static func see(c: Coach, s: SignalSite) -> void:
	if s.ctl.hy != Hybrid.DARK:
		c._seen["hy%d" % s.ctl.hy] = true
	elif c._seen.has("hy%d" % Hybrid.CLEAR):
		c._seen.hy_over = true


## Before the call is done.
static func try_it(c: Coach) -> void:
	var s: SignalSite = c._job.site
	# While it starts up it hears no button.
	if c._job.info.has("proved") or not s.cab.healthy() or s.cab.mode != Cabinet.NORMAL or s.ctl.state != Controller.RUN:
		return
	var on: bool = s.ctl.hy != Hybrid.DARK or s.ctl.ped_call[Hybrid.PEOPLE] != 0
	c._add("round", false, ["wait", "view:near"] if on else ["use", _button(s)], "Watch a whole round." if on else "Press the button and try it.", "Flashing yellow, steady yellow, both reds with the walk, the reds in turn, dark." if s.ctl.hy != Hybrid.DARK else "A hybrid beacon at rest is dark, so you can't tell by looking that it works. It may take a moment to start.")
