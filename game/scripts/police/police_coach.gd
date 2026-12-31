class_name PoliceCoach
extends CrewCoach
## The walk-through for the traffic detail: what the lines and the cars in the middle look like, and the one next word to
## give or thing to do.

const LESSONS := {
	"po_dark": ["Running a dark signal", "Stop, go, and the time in between, all by hand.", "dark"],
	"po_school": ["Hand signals and people on foot", "Stop a street and see the kids across.", "school"],
	"po_crash": ["A crash scene", "Keep it safe, find out what happened, open the road.", "crash"],
	"po_flag": ["One lane for two directions", "A paddle, and a flagger at the other end.", "flagger"],
	"po_gates": ["A crossing with no gates", "Stop both ways in time for every train.", "gates"],
	"po_crowd": ["When everybody leaves at once", "One long line, three short ones.", "letout"],
}

var _next := -1                      # the pair of approaches to go next
var _last := -1

const NEAR_CRASH := 90.0          # m from the middle of the junction


func _init() -> void:
	lessons = LESSONS
	tells = {"crash": "Skids that start before the line mean somebody saw it coming. Two cars in one line is a rear end. Whether the lights were on decides the rest."}


func police() -> PoliceTrade:
	return crew as PoliceTrade


func how() -> String:
	if not step.is_empty():
		match step.act[0]:
			"stop": return "Look down that street, {police_stop}"
			"go": return "Look down that street, {police_go}"
			"walk": return "Look at that side, {police_walk}"
			"put": return "Look at the ring, {use}"
			"photo": return "Point at the car, {work}"
			"lights": return "Point at the car door, {work}"
			"clock": return "Crosshair on a car, {work}"
			"wear": return "Point at the vest, {use}"
	return super()


func _tray(k: String) -> Vector3:
	return police().car._tray.to_global(PoliceCar.GEAR[k][0])


func _gate() -> Vector3:
	return police().car.to_global(Vector3(0, 1.25, police().car._half + 0.02))


## Opens the rear door when something on the tray is wanted.
func _open() -> bool:
	if police().car.open_:
		return true
	_add("gate", false, ["use"], "Open the rear door of the car.", "Everything you need slides out on the tray.", "", _gate())
	return false


func _hold(k: String, why := "") -> bool:
	var h := police().hands
	if h.held == k:
		return true
	if h.held != "":
		_back()
		return false
	if _open():
		_add("get_" + k, false, ["use"], "Take %s." % _the(k), why, "", _tray(k))
	return false


static func _the(k: String) -> String:
	return {"cone": "a cone", "flare": "an LED flare", "stop": "a stop sign", "wheel": "the measuring wheel", "paddle": "the paddle"}.get(k, k)


func _back() -> void:
	var k := police().hands.held
	if _open():
		_add("put_" + k, false, ["use"], "Put %s back on the tray." % _the(k), "", "", _tray(k))


func _make() -> void:
	var c := police()
	var car := c.car
	# At a crash the car may stand well back from a wide junction, and whoever gets out of it there has arrived. One whose
	# car is still somewhere else has not, however near the crash is on foot.
	var left_it: bool = c.active.kind in ["crash", "disabled"] and c._staged and car.driver == null and not c.active.info.protected and not c.active.info.hauled and not c.covers()
	if (away(NEAR_CRASH if c.active.kind == "crash" else 60.0) if car.driver == null else away(40.0, "wheel")) or left_it or not c._staged and c.active.kind in ["crash", "flagger", "disabled"]:
		_add("drive", false, ["drive"], "Drive to %s." % crew.spot(_job).name, "{map} shows the way. \"Skip the drive\" on the Jobs page takes you there and parks you well.", "", crew.spot(_job).at)
		return
	if car.driver:
		_add("out", false, ["press", "{use}  get out"], "Park and get out." if c.active.kind != "crash" else "Leave the car between the crash and the traffic, and get out.")
		return
	if c.active.info.log:
		_report()
		return
	if c.active.kind != "radar":
		_add("lights", car.lights == "scene" or c.active.info.over or c.active.info.hauled, ["lights"], "Turn the light bar on.", "They see the lights long before they see you.", "", car.to_global(Vector3(-0.97, 1.0, -0.15)))
		if not c.vest and not c.active.info.over:
			if _open():
				_add("vest", false, ["wear"], "Put the vest on.", "Without it drivers see you less than half as far away.", "", _tray("vest"))
			return
	if GameState.night > 0.35 and not game.player._torch.visible:
		_add("torch", false, ["press", "{torch}"], "Turn your light on.", "In the dark your light is what they go by.")
	if not c.active.info.over:
		match c.active.kind:
			"dark", "letout": _junction()
			"school": _kids()
			"flagger": _paddle()
			"gates": _gates()
			"radar":
				_add("gun", c.gun_out() or c.active.info.speeds.size() >= PoliceTrade.SPEEDS, ["press", "{meter}"], "Stand off the road and take the radar out.", "It shows the speed of whatever you point it at.")
				_add("clock", c.active.info.speeds.size() >= PoliceTrade.SPEEDS, ["clock"], "Clock a car. %d to go." % (PoliceTrade.SPEEDS - c.active.info.speeds.size()), "The numbers are for the traffic engineer. Nobody is stopped.")
			"crash", "disabled": _scene()
	_pack()
	_add("write", false, ["press", "{tablet}  Report"], "Write the report on the tablet." if c.active.kind != "crash" else "Say what happened on the Report page of the tablet, and write it up.", "Skids, lights and what people saw should fit together." if c.active.kind == "crash" else "")


func _pack() -> void:
	var c := police()
	if c.active.kind == "radar" or c.packed():
		return
	if c.active.kind in ["crash", "disabled"] and not c.active.info.hauled:
		return
	if c.hands.held != "":
		_back()
		return
	var best := nearest("placed", c.placed)
	if best:
		_add("up", false, ["use"], "Pick up the %s." % {"flare": "flares", "cone": "cones", "stop": "stop sign"}[best.get_meta("what")], "Nothing stays on the road.", "", best.global_position + Vector3(0, 0.12, 0))


# ---------------------------------------------------------------- directing

func _stand_there(do: String, why: String) -> bool:
	var c := police()
	if c.directing and (c.post is Officer or _seen.has("stood") or game.player.global_position.distance_to(c.stand()) < 2.5):
		_seen.stood = true
		return true
	_add("stand", false, ["press", "Walk there"], do, why, "", c.stand() + Vector3(0, 1.0, 0))
	return false


func _tell(i: int, word: String, why := "") -> void:
	var c := police()
	var at: Vector3
	if c.post is Officer:
		var a: Dictionary = c.active.site.approaches[i]
		at = Vector3(a.stop[0], a.stop[1] + 1.2, a.stop[2])
	else:
		at = c.post.line(i) + Vector3(0, 1.2, 0)
	_add("%s_%d" % [word, i], false, [word], "%s %s." % [{"stop": "Stop", "go": "Let go:", "walk": "Wave people across in front of"}[word], c.post.name_of(i)], why, "", at)


func _wait(id: String, do: String, why := "") -> void:
	_add(id, false, ["wait", "Wait"], do, why)


func _box_busy() -> bool:
	return police().box_busy()


func _junction() -> void:
	if not _stand_there("Walk out to the middle when there is a gap.", "Everybody has to see you. Your car's lights slow them down."):
		return
	var o: Officer = police().post
	for i in o.says.size():
		if o.says[i] == "":
			_tell(i, "stop", "Everybody first. Then nobody can surprise you.")
			return
	var gs := o.groups()
	var going := -1
	for k in gs.size():
		if gs[k].any(func(i: int) -> bool: return o.moving(i)):
			going = k
	if going < 0:
		# Between turns: the middle has to be empty first.
		if _box_busy():
			_wait("clear", "Wait until the middle is empty.", "The ones already in it go first.")
			return
		if _next < 0 or _next == _last or _next >= gs.size():
			var most := -1
			for k in gs.size():
				var n: int = gs[k].map(func(i: int) -> int: return o.queue[i]).max()
				if k != _last and n > most or gs.size() == 1:
					most = n
					_next = k
		_tell(gs[_next][0], "go", "The longest line first.")
		return
	_last = going
	_next = -1
	var here: Array = gs[going]
	var since: float = here.map(func(i: int) -> float: return o.since[i] if o.moving(i) else 999.0).min()
	var others := 0
	for i in o.says.size():
		if i not in here:
			others = maxi(others, o.queue[i])
	var line: int = here.map(func(i: int) -> int: return o.queue[i]).max()
	var turn := since > 9.0 and others > 0 and (line == 0 or since > 26.0)
	for i: int in here:
		if turn and o.moving(i):
			_tell(i, "stop", "Its line is gone, and others are waiting." if line == 0 else "They have had a good turn, and others are waiting.")
			return
		if not turn and not o.moving(i) and since < 6.0:
			_tell(i, "go", "Both directions of a street can go together.")
			return
	if turn or here.any(func(i: int) -> bool: return not o.moving(i)):
		# One half is stopped already: so is the other.
		for i: int in here:
			if o.moving(i):
				_tell(i, "stop", "The other direction too.")
				return
	for i in o.says.size():
		if i not in here and since < 4.0 and o.waves.is_empty() and o._legs.has(i):
			_tell(i, "walk", "Their street is stopped, so people can cross it.")
			return
	_wait("flow", "Let them run.", "A long line needs a long turn. %d waiting on the other street." % others)


func _kids() -> void:
	if not _stand_there("Walk out to the middle when there is a gap.", "Drivers have to see you before the kids step off."):
		return
	var c := police()
	var o: Officer = c.post
	var i := c.heavy()
	var kids := c.on_foot()
	var waiting: bool = kids[0] > 0
	if waiting and o.waves.is_empty():
		if o.says[i] != Officer.STOP:
			_tell(i, "stop", "The kids are at the curb.")
			return
		if o.since[i] < 4.0:
			_wait("still", "Make sure they have all stopped.", "Look every driver in the eye.")
			return
		_tell(i, "walk", "The street is still. Now they can go.")
		return
	if o.waves.is_empty() and o.says[i] == Officer.STOP and kids[1] == 0:
		_tell(i, "go", "Everybody is across. The cars can go by the light again.")
		return
	_wait("kids", "Wait for the next group." if o.waves.is_empty() else "Keep the street stopped until they are across.")


func _paddle() -> void:
	var c := police()
	if not _hold("paddle", "STOP on one side, SLOW on the other."):
		return
	if not _stand_there("Stand at your end of the work.", "They stop where they see the paddle."):
		return
	var o: HandPost = c.post
	if o.says[0] == "":
		_tell(0, "stop", "Start with STOP. The other end goes first if it has a line.")
		return
	if o.says[0] == Officer.GO:
		if o.since[0] > 14.0 or o.since[0] > 6.0 and o.queue[0] == 0:
			_tell(0, "stop", "The other end is waiting for its turn.")
		else:
			_wait("mine", "Let your line through.")
		return
	if c.lane_free() and c.active.info.get("last", "") == "his":
		_tell(0, "go", "The other end is holding and the lane is empty.")
	else:
		_wait("his", "Hold STOP while the other end has the lane.", "Watch for its last car.")


func _gates() -> void:
	if not _stand_there("Stand beside the crossing, off the track.", "Stay where both directions can see you, and never on the rails."):
		return
	var c := police()
	var due := c.train_due()
	var o: HandPost = c.post
	if o.says[0] == "" or o.says[1] == "" or due < 20.0:
		for i in o.says.size():
			if o.says[i] != Officer.STOP and (due < 20.0 or o.says[i] == ""):
				_tell(i, "stop" if due < 20.0 else "go", "The train is %d seconds away." % maxi(0, int(due)) if due < 20.0 else "No train is close, so let them go for now.")
				return
		_wait("train", "Keep both sides stopped until the last car is by.")
		return
	for i in o.says.size():
		if o.says[i] == Officer.STOP:
			_tell(i, "go", "The train is gone.")
			return
	_wait("listen", "Wait for the next train.", "Dispatch tells you, and you will hear the horn.")


# ---------------------------------------------------------------- a scene

func _behind(n: int) -> Vector3:
	# In a slant behind the car, out from the curb.
	var car := police().car
	var at := car.to_global(Vector3(-1.4 + n * 0.8, 0, 7.0 + n * 3.0))
	at.y = game.main.world.ground(at, at.y, at.y + 3.0)
	return at


func _scene() -> void:
	var c := police()
	var i: Dictionary = c.active.info
	if not i.protected and not i.hauled:
		_wait("cover", "Move the car to within a few car lengths of the scene, with the light bar on.")
		return
	if not i.hauled and c._most_out() < PoliceTrade.FLARES:
		if _hold("flare", "They warn drivers before they reach your car."):
			_add("set", false, ["put"], "Lay a flare on the road. %d to go." % (PoliceTrade.FLARES - c._most_out()), "In a slant, so it leads them around.", "", _behind(c._most_out()))
		return
	if c.hands.held != "" and not (c.hands.held == "wheel" and c.active.kind == "crash" and i.measured.size() < 2):
		if not i.hauled:
			_back()
			return
	if c.active.kind == "disabled":
		var f := c.form()
		_add("talk_0", not i.talked.is_empty(), ["use"], "Talk to the driver." if f != "empty" else "Look inside the car.", "Make sure they are all right and off the road." if f != "empty" else "Somebody could be lying down in there.", "", c.things.get("talk"))
		if f == "starts":
			_add("talk_1", i.hauled, ["use"], "Have them try the key again.", "An engine that stalled often starts again after a few minutes.", "", c.things.get("talk"))
			return
		if f == "flat":
			_add("fixing", i.hauled, ["wait", "Wait"], "Stay while they change the tire.", "Your car and your lights keep the traffic off them.")
			return
		if f == "unwell":
			_add("ambulance", i.ambulance >= 0.0, ["press", "{tablet}  or your phone"], "Ask for an ambulance.", "Dizzy, with a tight chest: that can be the heart. Don't wait to see if it passes.")
			_add("treated", i.ambulance >= PoliceTrade.AMBULANCE, ["wait", "Wait"], "Wait for the ambulance crew.", "Stay with them until it comes.")
		_add("tow", i.tow >= 0.0, ["press", "{tablet}  or your phone"], "Ask for a tow truck.")
		_add("towing", i.hauled, ["wait", "Wait"], "Wait for the tow truck.")
		return
	if c.event.is_empty() and not i.hauled:
		return
	if i.hauled and i.hurt >= 0 and i.talked.has(i.hurt):
		_add("ambulance", i.ambulance >= 0.0, ["press", "{tablet}  or your phone"], "Ask for an ambulance.", "Neck pain after a crash is for the ambulance crew to judge.")
		_add("treated", i.ambulance >= PoliceTrade.AMBULANCE, ["wait", "Wait"], "Wait for the ambulance crew.")
	if not i.hauled and i.has("why"):
		_wait("towing", "Wait for the tow truck.", "The cars are on their way up.")
		return
	if not i.hauled:
		for k in 2:
			if not c.things.has("who%d" % k) and int(i.talked.get(k, 0)) < 2:
				_wait("who", "Wait for the drivers to get out.")
				return
			_add("hurt_%d" % k, i.talked.has(k), ["use"], "Ask the driver of the %s if they are hurt." % c.label(k), "People first.", "", c.things.get("who%d" % k))
		if i.hurt >= 0:
			_add("ambulance", i.ambulance >= 0.0, ["press", "{tablet}  or your phone"], "Ask for an ambulance.", "Neck pain after a crash is for the ambulance crew to judge.")
		for k in 2:
			_add("say_%d" % k, int(i.talked.get(k, 0)) > 1, ["use"], "Ask the driver of the %s what happened." % c.label(k), "Just listen. Write it down the way they say it.", "", c.things.get("who%d" % k))
		for k in 2:
			_add("photo_%d" % k, i.photos.has(k), ["photo"], "Take a picture of the %s." % c.label(k), "Before anything is moved.", "", c.things.get("car%d" % k))
		for k in 2:
			if i.measured.has(k) or not _plan.all(func(q: Dictionary) -> bool: return q.done):
				continue
			if not _hold("wheel", "How long they skidded tells you how fast they were going."):
				return
			if not c.hands.rolling:
				_add("from_%d" % k, false, ["use"], "Start the wheel where the %s began to skid." % c.label(k), "The chalk ring marks it.", "", c.things.get("start%d" % k))
			else:
				_add("to_%d" % k, false, ["use"], "Walk the wheel to the %s and stop it there." % c.label(k), "", "", c.things.get("car%d" % k))
			return
		if i.hurt >= 0:
			_add("treated", i.ambulance >= PoliceTrade.AMBULANCE, ["wait", "Wait"], "Wait for the ambulance crew.")
		_add("tow", i.tow >= 0.0, ["press", "{tablet}  or your phone"], "Ask for a tow truck.", "Everything is written down, so the cars can go.")
		_add("towing", false, ["wait", "Wait"], "Wait for the tow truck.")
