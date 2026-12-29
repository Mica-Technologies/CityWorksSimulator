class_name FlasherJobs
extends RefCounted
## Trouble with a flasher over STOP signs (Beacon), for the signal technician. Jobs has the calls and the marks, as it has for
## signals, and asks here whenever the place of a call is a Beacon. Whatever is wrong with one, the STOP signs under it still count,
## and traffic goes by those.

## As Jobs.KINDS: [title, what the caller says, minutes allowed, invoice, level]
const KINDS := {
	"fl_solid": ["Flashing light stays on", ["The light over the stop signs used to blink. Now it just stays on, and people sit there waiting for it to change.", "That flashing light isn't flashing anymore. It's on all the time."], 35, 260, 0],
	"fl_dead": ["Flashing light is out", ["The flashing light over the stop signs is dark. I only saw the sign at the last second.", "The overhead flasher went out last night. The houses around it have power."], 35, 260, 0],
	"fl_lens": ["One flashing light is dark", ["From our street you don't see the light over the stop sign flash. The other ones do.", "One of the flashing lights at the stop signs has burned out. The rest are blinking."], 45, 360, 0],
	"fl_turned": ["Flashing light faces the wrong way", ["A tall truck clipped the flashing light. Now it points at the corner and not at the road.", "After that wind, the flashing light is twisted around. You can't see it when you drive up."], 45, 420, 1],
}
const CAUSES := {
	"fl_solid": "The flasher was stuck on", "fl_dead": "The flasher had stopped switching the lights on", "fl_turned": "The lights had been knocked out of line",
	"fl_lens": "A light had burned out",
}
const TELLS := {
	"fl_solid": "The wire to the lights had steady power on it. The flasher is the part that should switch it on and off about once a second, so its contact was stuck.",
	"fl_dead": "There was power at the breaker and none on the wire to the lights. The flasher is the only thing between the two.",
	"fl_lens": "The other lights on the same wire were blinking. So the power and the flasher were good, and only the light itself could be bad.",
	"fl_turned": "The lights were blinking as they should, but drivers couldn't see them. Something had turned them on their hanger.",
}
const WATCH := 20.0                 # seconds it is to be seen flashing before the call is done


static func suits(kind: String, b: Beacon) -> bool:
	return KINDS.has(kind) and not b.lamps.is_empty()


static func inject(j: Dictionary, rng: RandomNumberGenerator) -> void:
	var b: Beacon = j.site
	var have := b.circuits()
	var c: int = have[rng.randi() % have.size()]
	match j.kind:
		"fl_solid": _all().change(b, "flasher", {"in": true, "bad": {"stuck%d" % (c + 1): true}})
		"fl_dead":
			# One side of it, or all of it.
			var bad := {str(c + 1): true}
			if rng.randf() < 0.5:
				for k: int in have:
					bad[str(k + 1)] = true
			_all().change(b, "flasher", {"in": true, "bad": bad})
		"fl_lens":
			var i := rng.randi() % b.lamps.size()
			# LEDs that show can also go in part.
			_all().change(b, "lamps", {i: "part" if LampKind.dotted(b.kind(i)) and rng.randf() < 0.5 else "dead"})
			if b.lamp(i) == "part":
				j.text = "Half of one of the flashing lights is dark. You can hardly see it in the sun."
		"fl_turned": _all().change(b, "turned", {rng.randi() % b.d.hangers.size(): 0.75 * (1.0 if rng.randf() < 0.5 else -1.0)})


static func _all() -> Beacons:
	return Party.game.main.beacons


# ---------------------------------------------------------------- what Roadside asks

const PLACE := "fl"
const COLOR := Color(0.93, 0.62, 0.05)


static func places() -> Node:
	return _all()


static func owns(place: Variant) -> bool:
	return place is Beacon


static func group(place: Beacon) -> Array:
	return [place]


static func ready(place: Beacon) -> bool:
	return place.powered and place.fine()


static func truth(j: Dictionary) -> String:
	return j.kind


static func choices(_j: Dictionary, _rng: RandomNumberGenerator) -> Array:
	return CAUSES.keys()


## For how long it has been flashing as it should.
static func watch(j: Dictionary, ok: float, delta: float) -> float:
	return ok + delta if j.site.powered and j.site.fine() and _all().views.has(j.site.id) else 0.0


static func point(j: Dictionary, name_: String) -> Variant:
	var v: BeaconView = _all().views.get(j.site.id)
	return v.point(name_) if v else null


static func box(place: Beacon) -> Vector3:
	return Beacons.box_of(place)


## What the work order adds to what the caller says.
static func note(_place: Beacon) -> String:
	return ""


static func about(_place: Beacon) -> String:
	return "Flashing light over the stop signs"


## Everything as it should be. New LEDs stay where they were put.
static func heal(b: Beacon) -> void:
	_all().put(b, {"leds": b.state.leds} if b.state.has("leds") else {})


## As Jobs.checks. `ok`: for how long it has been flashing as it should.
static func checks(j: Dictionary, ok: float) -> Array:
	var b: Beacon = j.site
	return [
		["Fault fixed", b.fine()],
		["Seen flashing for %d seconds" % int(WATCH), ok >= WATCH],
		["Flasher box locked", not b.state.get("door", false)],
	]


# ---------------------------------------------------------------- the walk-through

static func steps(c: Coach) -> void:
	var b: Beacon = c._job.site
	var pl := c.game.player
	var far := Vector2(b.at.x - pl.global_position.x, b.at.z - pl.global_position.z).length()
	c._here = far <= 90.0 * (CrewCoach.SLACK if c._here else 1.0)
	var v: BeaconView = _all().at_hand(b) if c._here else null
	if v == null:
		c._add("go", false, ["go"], "Go to %s." % b.d.name, "The box at the top left shows how far and which way. You can skip the drive from the tablet ({tablet}).")
		return
	if not b.powered:
		c._add("no_power", false, ["wait", "fl:near"], "Wait for the power to come back.", "The whole block is dark, and this light with it. There is nothing to fix up there until the power company is done. The STOP signs still tell drivers what to do.")
		return
	if b.fine():
		_finish(c, b)
		return
	if b.turned_any() >= 0:
		_turned(c, b, v)
	if b.state.has("flasher"):
		_flasher(c, b)
	if b.state.has("lamps") and b.turned_any() < 0:
		_lens(c, b, v)


static func _flasher(c: Coach, b: Beacon) -> void:
	var item := b.flasher()
	var stuck: bool = c._job.kind == "fl_solid"
	var side := 0
	for k: int in b.circuits():
		if item.bad.has("stuck%d" % (k + 1)) or item.bad.has(str(k + 1)):
			side = k
			break
	if c._job.kind == "fl_solid":
		c._read("see", "fl:near", "Look up at the flashing light.", "It should blink about once a second. This one stays on. Drivers can mistake that for a traffic signal and wait for a green that never comes. The STOP signs still count, so everybody still has to stop where they always did.", "The light stays on when it should blink.")
	elif c._job.kind == "fl_dead":
		c._read("see", "fl:near", "Look up at the flashing light.", "It should blink about once a second. Here some of it, or all of it, stays dark. The STOP signs still count, but the light is there so drivers see them sooner.", "Lights that should blink are dark.")
	c._add("open", b.state.get("door", false), ["use", "fl:door"], "Open the flasher box on the pole.", "It takes the %s. If you're holding a different key, press {next_key} to switch." % Kit.KEYS[BeaconView.KEY].to_lower())
	if item.in and not item.bad.is_empty():
		c._add("line", c._seen.has("v:fl:line"), ["meter", "fl:line"], "Meter the breaker.", "Always start where the power comes in. You want to see about 120 volts.", "The box has power.")
		c._add("out", c._seen.has("v:fl:out%d" % (side + 1)), ["meter", "fl:out%d" % (side + 1)], "Meter the wire to the lights.", "The flasher switches this wire. With a good one the meter jumps between 120 volts and nothing, about once a second.")
		if stuck:
			c._read("so", "fl:flasher", "The 120 volts never goes away.", "So the lights are only doing what they're told. The flasher has a contact that's stuck closed.", "The power to the lights is steady, so the flasher is stuck.")
		else:
			c._read("so", "fl:flasher", "Nothing gets to the lights.", "Power goes into the flasher and doesn't come out. If the lights had burned out, you would still find 120 volts here, on and off.", "Power goes into the flasher and doesn't come out.")
	var good: bool = item.in and item.bad.is_empty()
	c._fetch("flasher", good, "It's the plug-in unit in the middle of the box.")
	c._add("pull", not item.in or good, ["hold", "fl:flasher"], "Pull the old flasher out.", "The lights go dark while it's out. The STOP signs do the job until you're done.")
	c._add("fit", good, ["hold", "fl:flasher"], "Put the new one in the empty socket.")


static func _lens(c: Coach, b: Beacon, v: BeaconView) -> void:
	var i: int = b.state.lamps.keys()[0]
	var bulb := b.kind(i) == LampKind.BULB
	var type := "led_red_ball" if b.lamps[i].red else "led_yellow_ball"
	var some := b.lamp(i) == "part"
	c._read("see", "fl:head:%d" % i, "Find the light that's partly dark." if some else "Find the light that doesn't blink.", "The others on the same wire blink. So the power is good, and so is the flasher. It's this one light. The STOP sign under it still counts.", "The other lights blink, so only this one is bad.")
	c._reach(v.head_at[i], "light")
	c._fetch(type, false, "It's a round LED module that fits behind the visor." + (" The old one is a bulb with a mirror and a lens. The LED takes the place of all three." if bulb else ""))
	var up: bool = not c.game.player.perch.is_empty() and c.game.player.perch.at.distance_to(v.head_at[i]) < 3.0
	c._add("up", up, ["use", "fl:head:%d" % i], "Go up in the bucket.", "Point at the light from the ground and press {use}.")
	c._add("pull", b.lamp(i) == "out", ["hold", "fl:mod:%d" % i], "Take out the old bulb, mirror and lens." if bulb else "Take the old module out.")
	c._add("fit", false, ["hold", "fl:mod:%d" % i], "Fit the new module.")


static func _turned(c: Coach, b: Beacon, v: BeaconView) -> void:
	# The face of that hanger which is nearest: from there it takes the least driving.
	var hi := b.turned_any()
	var pl := c.game.player
	for i in b.lamps.size():
		if b.lamps[i].hanger == b.lamps[hi].hanger and pl.perch.is_empty() and v.head_at[i].distance_to(pl.global_position) < v.head_at[hi].distance_to(pl.global_position) - 0.3:
			hi = i
	for i in b.lamps.size():
		if not pl.perch.is_empty() and v.head_at[i].distance_to(pl.global_position) < v.head_at[hi].distance_to(pl.global_position):
			hi = i
	c._read("see", "fl:head:%d" % hi, "Look at which way the lights point.", "They blink as they should. But something knocked them around on their hanger, so the drivers they're meant for see the side of the housing. The STOP signs still count, and now they're all a driver has.", "The lights point the wrong way.")
	c._reach(v.head_at[hi], "light")
	var up: bool = not pl.perch.is_empty() and pl.perch.at.distance_to(v.head_at[hi]) < 3.0
	c._add("up", up, ["use", "fl:head:%d" % hi], "Go up in the bucket.", "Point at the light from the ground and press {use}.")
	c._add("fix", false, ["hold", "fl:head:%d" % hi], "Aim it down the road again and tighten the bolts.", "It should face the drivers it's for, and no one else.")


static func _finish(c: Coach, b: Beacon) -> void:
	c.known = []
	if not c.game.player.perch.is_empty():
		c._add("down", false, ["lower"], "Come down.")
	var left := ceili(WATCH - c.game.jobs._ok_t)
	c._add("watch", left <= 0, ["wait", "fl:near"], "Watch it flash.%s" % ("  %d seconds to go." % left if left < WATCH else ""), "About once a second, day and night. If it misses a beat now, it's easier to fix while you're still here.")
	if c.game.truck.cones:
		c._add("cones_in", false, ["cones", "truck:cones"], "Pick up the cones.")
	c._add("shut", not b.state.get("door", false), ["use", "fl:door"], "Close and lock the flasher box.")
	c._add("report", false, ["report"], "File the report on the tablet.", "What gave it away: " + TELLS[c._job.kind] if TELLS.has(c._job.kind) else "Say what you found.")
