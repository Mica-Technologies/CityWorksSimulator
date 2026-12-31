class_name Jobs
extends Node
## Calls for service. Each kind of call breaks something real at a signal; the call is done when the
## signal is truly right again and the cabinet is shut, and it is marked on how the work was done.

signal changed
signal finished(result: Dictionary)

const FILE := "user://career.json"
## Causes offered in the report, by key.
const CAUSES := {
	"ls_open": "A load switch output had failed open", "ls_short": "A load switch output was stuck on", "controller_dead": "The controller had failed",
	"controller_off": "The controller's switch had been left off", "supply": "The 24 volt supply had failed", "contactor": "The signal contactor wouldn't close",
	"monitor": "The monitor itself had failed", "card": "The monitor's program card was not seated", "splice": "A bad splice in a handhole joined two wires",
	"ground": "A field wire was shorted to ground", "stop_time": "STOP TIME had been left on", "police_flash": "The police panel had been left on FLASH",
	"police_off": "The police panel had the signals switched off", "clock": "The controller's clock was wrong", "led": "A bulb or an LED module had failed", "led_part": "Part of an LED module had gone dark", "walk_led": "A walk signal's module had failed", "walk_half": "Half of a walk signal's module had failed", "count_dark": "The countdown in a walk signal had gone dark", "count_wrong": "The countdown in a walk signal counted wrong", "turned": "A signal head had been knocked out of line", "head": "A signal head was damaged", "walk_head": "A walk signal's head was damaged",
	"button_dead": "A push button was dead", "button_stuck": "A push button was stuck in", "button_wire": "The wire to a push button had broken", "det_card": "A detector card had failed", "loop": "A loop in the road was broken",
	"pole": "A vehicle had knocked a pole down", "yellow": "The yellow or red clearance was too short", "ped": "The flashing hand was too short", "split": "The maximum green was set too low", "flasher": "One circuit of the flasher was dead", "relay_flash": "A flash transfer relay made no contact in flash", "relay_open": "A flash transfer relay had burned contacts",
	"supply_weak": "The 24 volt supply sagged as it warmed up", "surge": "Lightning had burned out the surge protector",
	"evp_dead": "The preemption card had failed", "evp_stuck": "A preemption detector was calling with no engine there",
	"cam_dead": "A detection camera had failed", "cam_dirty": "A detection camera's glass was dirty", "cam_aim": "A detection camera had been knocked out of aim", "zones": "The camera's zones were not on the lanes",
	"fish_dead": "The overhead camera had failed", "radar_aim": "A radar had been knocked out of aim", "radar_dead": "A radar had failed", "puck_flat": "A wireless road sensor had a dead battery", "puck_hub": "The radio hub had failed",
	"rail_stuck": "The railroad interconnect relay had failed open", "rail_short": "The track clearance green was too short",
	"bike_min": "The minimum green was too short for bicycles",
	"relamp": "The bulbs in one signal head were changed for LEDs", "relamp_all": "All the bulbs of a signal were changed for LEDs",
	"housings": "Worn-out signal heads were changed for a new set",
	"card_dirty": "The contacts of the monitor's program card were dirty", "card_wrong": "The monitor had another signal's program card in it", "door_flash": "The SIGNALS switch inside the cabinet had been left on FLASH",
	"police_manual": "The police panel had been left on MANUAL", "breaker": "The SIGNAL breaker had tripped, with no short behind it", "transfer": "The transfer switch had been left on GEN",
	"power_dip": "The power had dipped, and the signal had started again by itself", "walk_short": "The walk sign was too short", "ped_recall": "The walk had been left on RECALL",
	"free_run": "The controller had been left on FREE", "max_recall": "The side street had been left on MAX RECALL", "omit": "The left turn had been left on OMIT", "passage": "The passage time was too short",
	"borders": "The backplates of a signal got a reflective border",
	"masts": "Old mast arms were replaced",
}
## id: [title, what the caller says, minutes allowed, invoice, level]
const KINDS := {
	"stop_time": ["Signal stuck", ["It has been green for the main road for ten minutes. Nobody else gets a turn.", "The light never changes."], 30, 240, 0],
	"police_flash": ["Left in flash after a crash", ["We cleared a crash there this morning. It has been flashing ever since.", "It's flashing red and yellow, but I can't see anything wrong."], 25, 220, 0],
	"controller_off": ["All flash", ["Flashing red, all four ways.", "The lights are flashing. It started after somebody was working at the box."], 30, 260, 0],
	"card": ["Flash after maintenance", ["It's been flashing ever since the contractor packed up."], 30, 260, 0],
	"card_dirty": ["Flash after maintenance", ["It's been flashing since yesterday. A truck was at the box in the morning.", "Flashing red, all four ways. It rained in on them while they had that box open."], 30, 260, 0],
	"card_wrong": ["Flash after maintenance", ["They put something new in the box, and it has been flashing ever since.", "It turns green for a blink, and then it's back to flashing red. Every time."], 40, 340, 1],
	"door_flash": ["Left in flash", ["It's just flashing. I can't see anything wrong with it.", "It's been flashing since this morning. There was a city truck by the box, and now there isn't."], 25, 220, 0],
	"police_manual": ["Signal stuck", ["The officer who was waving us through left an hour ago. The light hasn't changed since.", "It's red for us, and it stays red. Nobody can get out of this street."], 30, 240, 0],
	"breaker": ["Signals dark", ["The light is out. It went off with a bang of thunder last night, and nobody has come.", "The traffic light is dead, but the coffee shop on the corner is open and lit up."], 30, 280, 0],
	"power_dip": ["Was flashing, now runs", ["It was flashing red when I drove by an hour ago. It looks fine now, but somebody should check.", "Our lights flickered, and the traffic light went to flashing. Then it came back. Is it safe?"], 25, 180, 0],
	"walk_short": ["Walk sign too short", ["The walk sign is on for about two steps. Then it's the hand.", "By the time I've looked both ways, the walk sign is gone."], 45, 300, 0],
	"ped_recall": ["Walk comes on every time", ["The walk sign comes up every cycle, and there's nobody there.", "Somebody is always getting a walk sign here. I've yet to see who."], 40, 260, 0],
	"transfer": ["Signals dark", ["You had a generator on this one during the outage. The generator is gone, and so are the lights.", "Everybody else got their power back on Sunday. The traffic light didn't."], 30, 280, 1],
	"free_run": ["Wrong pattern", ["I used to get every green on this street. Now I stop at this one every time.", "This light does what it wants. The ones before and after it still work together."], 40, 260, 1],
	"max_recall": ["Green for nobody", ["The side street gets a long green every single time. There's never a car on it.", "They counted cars here last week. Ever since, we all wait for an empty street."], 40, 280, 1],
	"omit": ["No left arrow", ["The left arrow never comes on anymore. We used to get one.", "I waited through four lights to turn left. The arrow just doesn't come."], 40, 300, 1],
	"passage": ["Green ends too soon", ["Two cars get through and it's yellow again, with six of us still in line.", "The light on our street gives up on us. One slow truck, and that was our green."], 45, 320, 1],
	"ls_open": ["All flash", ["It's flashing red all ways. People are being polite, for now.", "The light is flashing. It was fine at breakfast."], 45, 420, 0],
	"led": ["Light out", ["One of the lights is out. The others on that side still work.", "There's a dark signal over my lane."], 50, 380, 0],
	"led_part": ["Light half dark", ["One of the lights has a big black patch in it. It still comes on, but from down the street you can hardly tell what it is.", "Part of a light is missing. It looks like somebody took a bite out of it."], 50, 380, 0],
	"button_dead": ["Walk button does nothing", ["I pushed it. I pushed it again. It never gives me the walk sign."], 40, 260, 0],
	"police_off": ["Signals dark", ["The whole intersection is dark. The street lights and shops are fine."], 25, 240, 1],
	"ls_short": ["All flash", ["It was green both ways for a second, then it all went to flashing red."], 50, 450, 1],
	"controller_dead": ["All flash", ["Flashing red in every direction since the thunderstorm."], 60, 3400, 1],
	"supply": ["All flash", ["Flashing red. It looks the same from every side."], 50, 880, 1],
	"button_stuck": ["Walk comes on every time", ["The walk sign comes up every cycle with nobody there. We all sit and wait for a ghost."], 40, 260, 1],
	"button_wire": ["Walk button does nothing", ["The button at our corner stopped working after all that rain. I press it and nothing happens.", "No walk sign when I push it. The button across the street still works."], 45, 240, 1],
	"clock": ["Wrong pattern", ["The green wave is gone. I hit every red now.", "The rush-hour timing is running at the wrong time of day."], 40, 240, 1],
	"yellow": ["Yellow too short", ["That yellow is over before you can hit the brake. I got a ticket.", "Two rear-end crashes this month, and everyone says the yellow is quick."], 45, 320, 1],
	"ped": ["Not enough time to cross", ["My mother can't get across before the hand stops flashing."], 45, 320, 1],
	"turned": ["Signal facing the wrong way", ["A truck clipped it. Now it faces the side street."], 50, 480, 1],
	"head": ["Broken signal head", ["One of the signals here is broken. Not the light, the whole thing it sits in.", "Something hit one of the signals. It doesn't look safe."], 85, 940, 1],
	"walk_head": ["Broken walk signal", ["The walk signal at the corner is broken. The whole box, not just the light.", "Something hit the walk signal. It doesn't look safe."], 65, 680, 0],
	"det_card": ["Never get a green", ["I sat there for five minutes at eleven at night. It never saw me."], 45, 460, 2],
	"loop": ["Green for nobody", ["The side street gets a long green every time with no cars on it."], 40, 300, 2],
	"cam_dirty": ["Green for nobody", ["That side street gets a long green every single time, cars or no cars.", "It's been wasting time on an empty street ever since the snow and salt."], 45, 340, 1],
	"cam_dead": ["Green for nobody", ["The main road stops every cycle for a street with nobody on it."], 50, 1320, 1],
	"cam_aim": ["Never get a green", ["It doesn't see my car anymore. I had to turn right and come back.", "Ever since the wind on Sunday, the side street never gets a turn."], 50, 460, 1],
	"zones": ["Never get a green", ["They moved the lane lines last week. Now it never sees us.", "We wait and wait. If I creep a car length forward it changes."], 40, 320, 2],
	"fish_dead": ["Every street gets a full green", ["Every side gets the longest green there is, and nobody's there. At midnight!"], 60, 4300, 2],
	"radar_aim": ["Never get a green", ["A tall truck clipped something on the arm. Our street hasn't had a green since."], 50, 480, 1],
	"radar_dead": ["Green for nobody", ["It sits on green for an empty street, every single time."], 55, 3600, 2],
	"puck_flat": ["One lane never gets a green", ["If you're first in line in that lane, you sit there forever. The lane beside it works."], 60, 780, 2],
	"puck_hub": ["Every street gets a full green", ["Everybody gets a long green, whether they need it or not. It started all at once."], 60, 2200, 2],
	"split": ["Left arrow too short", ["Three cars get through on the arrow, then it's red. The queue is out into the road."], 45, 320, 2],
	"surge": ["Signals dark", ["Lightning hit close by. The street has power again, but the signal doesn't.", "The lights came back on after the storm. The traffic signal didn't."], 45, 520, 1],
	"evp_dead": ["{engine} got no green", ["Fire department: we came through there last night with everything on and sat at a red. It used to change for us.", "Our driver says that signal doesn't see us anymore."], 40, 780, 1],
	"evp_stuck": ["One street gets all the green", ["It goes green for one street and stays there for two minutes, over and over, with nobody on it."], 50, 620, 2],
	"rail_stuck": ["Side street never gets a green", ["No green on the street that crosses the track. Not once. And there's no train.", "We're stuck behind the crossing. The main road just goes and goes."], 45, 420, 2],
	"rail_short": ["Cars left on the track", ["The gates came down behind a car and in front of another. It was sitting on the rails with nowhere to go.", "The railroad reports a near miss: a car stopped on the crossing at a red light with a train due."], 40, 520, 2],
	"bike_min": ["Bicycles caught in the middle", ["I ride to work. I push off on the green and it's red before I'm halfway across. The cars are already coming.", "It was fine for years. Since they changed the timing, nobody on a bicycle gets across at that light when the street is quiet."], 45, 320, 1],
	"monitor": ["All flash", ["Flashing red. Your other tech reset it yesterday and it came right back."], 60, 1600, 2],
	"contactor": ["All flash", ["It goes red, then dark for a blink, then flashes. Over and over."], 60, 560, 2],
	"splice": ["Flash in wet weather", ["It flashes when it rains. It's raining now."], 70, 620, 2],
	"ground": ["Signals dark", ["Dark. No flash, nothing. The shop on the corner has power."], 70, 660, 2],
	"pole": ["Pole down", ["Police dispatch: a car has taken down a signal pole. The road is open but there are wires on the ground."], 120, 9200, 3],
	"flasher": ["One street dark in flash", ["When it went to flash last night, one street had nothing at all. People drove straight through.", "Our officer put it in flash for a crash. Some of the lights flashed and the rest were dark. It looks fine now."], 45, 340, 1],
	"walk_led": ["Walk signal dark", ["One of the walk signals is dark. You wait for the walk and can't tell when to go.", "The hand never lights up across from the bus stop. Half the people guess."], 40, 300, 0],
	"walk_half": ["Walk signal half dark", ["At one end of the crossing you only ever see half of the walk signal. The rest of the time it's blank.", "The walk signal on the far side goes blank for part of the time, every time around."], 40, 300, 0],
	"count_dark": ["Countdown dark", ["The hand flashes, but the numbers next to it are gone. I walk slowly and I need to know if I have time.", "The countdown at the crosswalk doesn't come on anymore. The one on the other side does."], 40, 300, 0],
	"count_wrong": ["Countdown runs out too soon", ["The countdown gets to zero, and the hand keeps flashing for a while. Which one is right?", "The numbers at this end of the crosswalk don't match the ones at the other end."], 45, 320, 1],
	"relay_flash": ["One street dark in flash", ["It was in flash this morning, and one street had no lights at all. The other one was flashing.", "We put it in flash to work a crash. Two of the signals never lit up. It's running fine again now."], 45, 320, 2],
	"relay_open": ["All flash", ["It went dark for our street for a second, and now it's flashing all around.", "Flashing red. It tries to start, and it's right back in flash."], 50, 340, 2],
	"supply_weak": ["In and out of flash", ["It runs, then it flashes, then it runs again. All day long, all by itself.", "Your other tech came by and it was working. He left, and ten minutes later it was flashing."], 60, 880, 2],
}
## Planned work: nothing has failed, nobody calls, and the board gives it out as an order. The shop gives the parts, so the pay is for the work.
const ORDERS := {
	"relamp": ["Change bulbs to LEDs", ["Work order: one of the heads here still has light bulbs. Change them for LED modules. They're on the truck."], 60, 240, 0],
	"relamp_all": ["Change a whole signal to LEDs", ["Work order: this signal still has light bulbs. Change every one of them for an LED module. They're on the truck."], 60, 380, 1],
	"borders": ["Reflective borders", ["Work order: the backplates here are plain black. Put a yellow reflective border on every one of them, so drivers can find the signal at night, even with the power out. The strips are on the truck."], 60, 260, 0],
	"housings": ["New signal heads", ["Work order: the paint is coming off these signals in flakes, and the whole set gets replaced. Go and write down what hangs over each approach, and order the new heads.",
		"Work order: the next part of the new set is ready. Change the heads of one approach, and its walk signals. The old ones stay in service until the new ones show the same."], 60, 320, 1],
	"masts": ["New mast arms", ["Work order: the inspector found rust at the welds of these mast arms, and all of them get replaced. Survey the corners, mark the new foundations and order the arms.",
		"Work order: the utilities have marked their lines, and the drill rig has been there since early morning. Check every hole before the concrete goes in.",
		"Work order: the concrete is hard. Meet the crane and its crew, and change the mast arm of one corner."], 100, 420, 2],
}
## So many modules make a whole signal: fewer are one head's work, and more an evening of it. Those get done head by head.
const ALL := [8, 30]
## Faults that show only in flash: it has to be seen flashing again before the call is done.
const IN_FLASH := ["flasher", "relay_flash"]
## Causes that look alike from the street. The report offers these beside the true one.
const ALIKE := [
	["police_flash", "door_flash", "power_dip", "controller_off", "card", "card_dirty", "ls_open", "ls_short", "controller_dead", "supply", "supply_weak", "relay_open", "monitor", "contactor", "splice"],
	["police_off", "ground", "surge", "contactor", "breaker", "transfer"], ["card_wrong", "ls_short", "splice", "card", "card_dirty"], ["power_dip", "supply_weak", "monitor", "surge"],
	["stop_time", "police_manual", "omit", "controller_off"], ["ped_recall", "button_stuck", "max_recall"], ["omit", "det_card", "split", "turned"], ["max_recall", "loop", "cam_dirty", "cam_dead", "radar_dead", "evp_stuck", "button_stuck"],
	["button_stuck", "loop", "cam_dirty", "cam_dead", "radar_dead", "fish_dead", "puck_hub", "evp_stuck"],
	["det_card", "cam_aim", "zones", "radar_aim", "puck_flat", "button_dead", "button_wire", "split", "rail_stuck", "stop_time"],
	["clock", "yellow", "ped", "split", "bike_min", "rail_short"], ["clock", "free_run", "split", "passage"], ["passage", "split", "max_recall", "det_card", "yellow"], ["ped", "walk_short", "bike_min", "count_wrong"],
	["led", "led_part", "walk_led", "walk_half", "turned", "head", "walk_head", "flasher", "relay_flash"],
	["walk_half", "count_dark", "count_wrong", "ped"],
	["evp_dead", "evp_stuck"], ["rail_stuck", "rail_short"],
]
## Where one is the cause, the other would be true as well, so the report never offers both.
const SAME := ["led", "led_part"]
## What an inspection may turn up.
const FOUND := {
	"none": "Nothing was wrong", "weak": "A load switch output was low: it is failing", "dim": "An LED module had gone dim", "few": "Some of the LEDs in a module had gone out",
	"drift": "The controller's clock had drifted", "det": "A detector card had stopped working",
}
## Calls that come less often than the others: 1 is as any. A program card works loose now and then, and no more than that.
const COMMON := {"card": 0.3, "card_dirty": 0.3, "card_wrong": 0.3, "stop_time": 0.6, "police_manual": 0.6, "police_flash": 0.6, "door_flash": 0.6, "police_off": 0.7, "controller_off": 0.7, "breaker": 0.7,
	"transfer": 0.5, "power_dip": 0.7}

const LEVELS := ["Trainee", "Technician I", "Technician II", "Senior technician", "Signal engineer"]
const STEPS := [0, 4, 10, 18, 30]

static var _all := {}                # KINDS and ORDERS
static var _more := {}               # and those of this map
var signals: Signals
var open: Array[Dictionary] = []
var active := {}
var as_taken := {}                  # the call in hand as it was on the list, for when it has to start over
var money := 2500.0
var done_count := 0
var stars_sum := 0
var minutes := 0.0
var practice := false
var weigh := Callable()             # how worn a signal is, for where the next call comes from
var shop := Callable()              # what the career keeps, to save with the rest
var keeper: Keeper
var _rng := RandomNumberGenerator.new()
var mix := JobMix.new("signal")     # which kinds have come lately
var kept := {}                      # the career as it was saved
var _ok_t := 0.0
var _news := {}                     # see _new_one
var _look_t := 0.0
var _left := {}                     # signals that are not as they were built: see left
var _t := 0.0


func setup(s: Signals) -> void:
	signals = s
	Dice.shake(_rng, "jobs")
	GameState.deed.connect(_deed)


func level() -> int:
	var n := 0
	for i in STEPS.size():
		if done_count >= STEPS[i]:
			n = i
	return n


func save() -> void:
	if not Saves.on() or practice or keeper == null:
		return
	Saves.save(FILE, {"money": money, "done": done_count, "stars": stars_sum, "shop": shop.call() if shop.is_valid() else {}}.merged(keeper.common(self)))


func restore() -> bool:
	var d := Keeper.open(FILE)
	if d.is_empty():
		return false
	money = float(d.get("money", money))
	done_count = int(d.get("done", 0))
	stars_sum = int(d.get("stars", 0))
	open.clear()
	keeper.bring_back(self, d)
	kept = d.get("shop", {})
	return true


# ---------------------------------------------------------------- finding work

## Keeps a few calls on the board, near ones first.
func fill(near: Vector3, count := 4) -> void:
	if Party.helps() and not practice:
		return
	# A signal that is half done comes first.
	for s in signals.sites:
		if not s.renew.is_empty() and Renewal.suits(s) and not _busy(s):
			open.append(make("housings", s))
		if not s.masts.is_empty() and MastWork.suits(s) and not _busy(s):
			open.append(make("masts", s))
	var all := all_kinds()
	var none := {}                  # kinds with no place for them near here
	while open.size() < count:
		var ids := all.keys().filter(func(k: String) -> bool: return all[k][4] <= level() and not none.has(k) and k != active.get("kind", mix.latest()) and not open.any(func(j: Dictionary) -> bool: return j.kind == k))
		if ids.is_empty():
			break
		var kind := mix.pick(ids, _rng, common)
		var s: Variant = _where_to(kind, near)
		if s == null:
			none[kind] = true
			continue
		open.append(make(kind, s))
		mix.note(kind)
	changed.emit()


## How common a kind of call is beside the others.
static func common(kind: String) -> float:
	return COMMON.get(kind, 1.0)


## A place near here for a call of this kind, where nobody has been lately if there is one. Null when there is none.
func _where_to(kind: String, near: Vector3) -> Variant:
	var number := func(q: Variant) -> int: return q.id
	if Roadside.of_kind(kind):
		var some := Roadside.fit_for(kind, func(b: Variant) -> bool: return b.at.distance_squared_to(near) < 2600.0 * 2600.0 and not _busy(b))
		some = mix.elsewhere(some, number)
		return null if some.is_empty() else some[_rng.randi() % some.size()]
	var list := signals.sites.filter(func(s: SignalSite) -> bool: return s.at.distance_squared_to(near) < 2600.0 * 2600.0 and suits(kind, s) and not _busy(s))
	if list.is_empty():
		return null
	list = mix.elsewhere(list, number)
	var few := list.filter(func(s: SignalSite) -> bool: return Hybrid.is_one(s.d)) if _rng.randf() < HybridJobs.OFTEN else []
	if not few.is_empty():
		list = few
	# The worst kept of three.
	var s: SignalSite = list[_rng.randi() % list.size()]
	for i in 2 if weigh.is_valid() else 0:
		var q: SignalSite = list[_rng.randi() % list.size()]
		# What breaks a head is mostly its age, however well the rest is looked after.
		if (Housings.years(q.id, q.d) > Housings.years(s.id, s.d) if kind in HeadSwap.KINDS else weigh.call(q) > weigh.call(s)):
			s = q
	return s


func _busy(s: Variant) -> bool:
	if not s is SignalSite:
		return Roadside.busy(s, open + [active])
	return s.cab.m_state == Cabinet.M_FAULT or not s.cab.utility or open.any(func(j: Dictionary) -> bool: return j.site == s) or active.get("site") == s


## The kinds of call there can be on this map: some hardware has faults of its own.
static func kinds() -> Dictionary:
	if _all.is_empty():
		_all = KINDS.merged(ORDERS)
	if not SignalGear.west():
		return _all
	if _more.is_empty():
		_more = _all.merged(SignalGear.KINDS)
		# There every backplate came with its border.
		_more.erase("borders")
		# And its poles carry more than the arm.
		_more.erase("masts")
	return _more


## Those, and the ones of all that isn't a signal.
static func all_kinds() -> Dictionary:
	return kinds().merged(Roadside.all("KINDS"))


static func causes() -> Dictionary:
	return CAUSES.merged(SignalGear.CAUSES) if SignalGear.west() else CAUSES


static func suits(kind: String, s: SignalSite) -> bool:
	if Roadside.of_kind(kind) or Hybrid.is_one(s.d) and not HybridJobs.suits(kind):
		return false
	match kind:
		"bbs": return s.d.cabinet.get("bbs", false)
		"button_dead", "button_stuck", "button_wire": return s.d.peds.any(func(q: Dictionary) -> bool: return q.get("button", false)) and s.d.district != "downtown"
		"ped": return s.d.crosswalks.any(func(c: Dictionary) -> bool: return c.len > 14.0)
		"walk_led", "walk_half", "count_dark", "count_wrong": return s.lamps.any(func(q: Dictionary) -> bool: return q.head < 0)
		"led_part": return LampKind.can_fade(s)
		"relamp": return LampKind.next_head(s) >= 0
		"relamp_all":
			var n := count(modules(s, LampKind.bulbs(s))) if LampKind.next_head(s) >= 0 else 0
			return n >= ALL[0] and n <= ALL[1]
		"relay_open": return not s.cab.red_pairs().is_empty()
		"turned": return s.d.heads.any(func(q: Dictionary) -> bool: return q.mount == "arm")
		"head", "walk_head": return not HeadSwap.all(kind, s).is_empty()
		"borders": return Strips.suits(s)
		"housings": return Renewal.suits(s)
		"masts": return MastWork.suits(s)
		"splice", "ground": return s.d.poles.any(func(q: Dictionary) -> bool: return q.kind == "mast")
		"pole": return s.d.poles.any(func(q: Dictionary) -> bool: return q.kind in ["mast", "post", "pedestal"])
		"clock", "free_run": return s.d.coordinated
		"card_wrong": return not s.cab.pair_of_greens().is_empty()
		"transfer": return s.cab.battery.is_empty()
		"walk_short": return Controller.PEDS.any(func(q: int) -> bool: return s.ctl.prog.ped_use[q])
		"ped_recall": return _with_button(s) > 0
		"max_recall", "passage": return _side(s) > 0
		"omit": return s.ctl.prog.in_use[1] or s.ctl.prog.in_use[5]
		"bike_min": return s.ctl.prog.bike_need.max() > 0.0
		"evp_dead", "evp_stuck": return not s.evp.is_empty()
		"rail_stuck", "rail_short": return s.d.has("rail")
		"surge", "contactor": return s.d.cabinet.kind != "rack_332"     # the rack cabinet has no contactor on its panel
		"split": return s.ctl.prog.in_use[5] or s.ctl.prog.in_use[1]
		"loop": return s.sees == "loop" and _loop_of(s) >= 0
		"cam_dead", "cam_dirty", "cam_aim": return s.sees in ["bullet", "thermal", "hybrid"]
		"zones": return s.sees in Sensors.PICTURE
		"fish_dead": return s.sees == "fisheye"
		"radar_aim", "radar_dead": return s.sees == "radar"
		"puck_flat", "puck_hub": return s.sees == "puck"
		"det_card": return not s.ctl.detectors.is_empty() and s.ctl.detectors.any(func(q: Dictionary) -> bool: return q.phase in [4, 8, 3, 7])
	return true


## A walk that comes only for its button, on the side street where there is one. 0 where every walk comes by itself.
static func _with_button(s: SignalSite) -> int:
	for q: int in [4, 8, 2, 6]:
		if s.ctl.prog.ped_use[q] and not s.ctl.prog.ped_recall[q] and s.d.peds.any(func(w: Dictionary) -> bool: return int(w.phase) == q and w.get("button", false)):
			return q
	return 0


## The side street that gets a green only when somebody is there. 0 where there is none.
static func _side(s: SignalSite) -> int:
	var p := s.ctl.prog
	for q: int in [4, 8]:
		if p.in_use[q] and not (p.recall[q] or p.max_recall[q]) and p.passage[q] >= 2.0:
			return q
	return 0


## The loop that breaks next. One that is broken already stays so until the road is cut, and the controller passes it over.
static func _loop_of(s: SignalSite) -> int:
	for i in s.carded():
		var d: Dictionary = s.ctl.detectors[i]
		if d.phase in [3, 4, 7, 8] and not d.get("open_loop", false) and not d.get("failed", false):
			return i
	return -1


## `s`: a SignalSite, or for one of the kinds of Roadside a place of that sort.
func make(kind: String, s: Variant) -> Dictionary:
	var k: Array = all_kinds()[kind]
	var j := {"kind": kind, "site": s, "title": k[0].format({"engine": Maps.yours("Engine")}), "text": k[1][_rng.randi() % k[1].size()] + ("" if s is SignalSite else Roadside.of(s).note(s)), "limit": int(k[2] * 0.6), "pay": k[3], "deeds": [], "started": false, "info": {}}.merged(_order(kind, s, int(k[2] * 0.6), k[3]), true)
	if kind == "housings":
		var v := Renewal.visit(s)
		j.title += ", visit %d of %d" % v
		j.text = k[1][mini(v[0] - 1, 1)]
	if kind == "masts":
		var v := MastWork.visit(s)
		j.title += ", visit %d of %d" % v
		j.text = k[1][mini(v[0] - 1, 2)]
	if s is SignalSite and Hybrid.is_one(s.d):
		HybridJobs.word(j, _rng)
	if s is SignalSite and s.d.style == "span":
		j.text = j.text.replace("something on the arm", "something on the wire")
	if kind in HeadSwap.KINDS:
		j.info.hurt = HeadSwap.trouble(kind, s, _rng)
		j.text = j.info.hurt.said
		j.info.hurt.erase("said")
	return j


## What planned work is worth, and how long it may take: that goes by how many heads there are to go up to.
static func _order(kind: String, s: Variant, minutes_: int, pay: float) -> Dictionary:
	if kind not in ORDERS:
		return {}
	if kind == "housings":
		var g := Renewal.next(s)
		var n: int = 0 if s.renew.is_empty() or g.is_empty() else g[1].size()
		return {"limit": 40 + 14 * n, "pay": pay + 130.0 * n}
	if kind == "masts":
		var n := MastWork.masts(s).size()
		if s.masts.is_empty():
			return {"limit": 25 + 5 * n, "pay": pay}
		return {"limit": 30 + 8 * n, "pay": pay + 90.0 * n} if s.masts.stage == MastWork.ORDERED else {"limit": minutes_ + 40, "pay": pay * 3.0}
	var heads := {}
	for i in to_change(kind, s) if kind != "borders" else []:
		heads[s.lamps[i].head] = true
	for h: int in Strips.bare(s) if kind == "borders" else []:
		heads[h] = true
	var out := {"limit": minutes_ + 3 * (heads.size() - 1), "pay": pay + 45.0 * (heads.size() - 1)}
	if kind == "relamp":
		out.head = LampKind.next_head(s)
	return out


## The bulbs that an order is about: those of one head, or all.
static func to_change(kind: String, s: SignalSite, head := -1) -> Array[int]:
	return LampKind.bulbs(s, head if head >= 0 else LampKind.next_head(s)) if kind == "relamp" else LampKind.bulbs(s)


## The modules that go into these lamps: part -> how many. The hand and the walking person are one.
static func modules(s: SignalSite, list: Array) -> Dictionary:
	var out := {}
	for i: int in list:
		if s.lamps[i].head >= 0 or s.lamps[i].section == 0:
			out[s.part_of(i)] = int(out.get(s.part_of(i), 0)) + 1
	return out


static func count(parts: Dictionary) -> int:
	return parts.values().reduce(func(a: int, b: int) -> int: return a + b, 0)


## Something has really happened at a signal, and there is a call about it. The damage is already done.
func happened(kind: String, s: SignalSite, info: Dictionary, text: String) -> void:
	var j := make(kind, s)
	j.info = info
	j.text = text
	j.live = true
	open.push_front(j)
	changed.emit()


# ---------------------------------------------------------------- the trouble itself

func take(j: Dictionary) -> void:
	if not active.is_empty():
		return
	open.erase(j)
	as_taken = Keeper.pack_job(j, true)
	active = j
	mix.done(j.kind)
	mix.went(j.site.id)
	j.started = true
	minutes = 0.0
	_ok_t = 0.0
	Kit.begin_job()
	if keeper:
		keeper.soon()
	inject(j)
	_touch(j.site)
	changed.emit()


## A call from a save: what is wrong at the signal comes with it.
func take_up(j: Dictionary) -> void:
	open.erase(j)
	active = j
	j.started = true
	Kit.begin_job()
	_touch(j.site)


## A signal is told to the others whole. Any other place is in a table of its own sort.
static func _touch(s: Variant) -> void:
	if s is SignalSite:
		Party.touch(s)


## The call in hand as it stands: all there is to know about the signal, and what has been done.
func pack_job() -> Dictionary:
	if not active.site is SignalSite:
		var states := {}
		for b: Variant in Roadside.of(active.site).group(active.site):
			states[b.id] = b.state.duplicate(true)
		return {"job": Unfinished.slim(active), "states": states, "ok": _ok_t}
	var s: SignalSite = active.site
	var n := _new_one(s)
	var d := {"site": Share.apart(s, n, Share.SITE_SKIP), "cab": Share.apart(s.cab, n.cab, Share.CAB_SKIP), "ctl": Share.apart(s.ctl, n.ctl, Share.CTL_SKIP)}
	return {"job": Unfinished.slim(active), "site": d, "ok": _ok_t, "lefts": s.lefts(), "arms": s.d.has("was")}


## The same signal as it was on the day it was built. Only what differs from that is worth writing down.
func _new_one(s: SignalSite) -> SignalSite:
	if not _news.has(s.id):
		_news[s.id] = SignalSite.new(s.d, 0.0)
	return _news[s.id]


## One at a time of those near the player, so that a save has none left to make.
func _get_ready() -> void:
	if practice or keeper == null:
		return
	for s: SignalSite in signals.awake:
		if not _news.has(s.id):
			_new_one(s)
			return
	for id: int in _news.keys() if _news.size() > signals.awake.size() else []:
		if not signals.site(id).awake and (active.is_empty() or active.site.id != id):
			_news.erase(id)


# What somebody can have left changed at a signal without a job there: parts, switches, wires and the program.
const LEFT := {
	"site": ["fallen", "turned", "stuck_button", "unhooked", "aps", "bad_splice", "evp_bad", "leds", "broken", "fresh", "sensors", "filed", "lamps"],
	"cab": ["generator", "inlet", "breaker", "sw", "bbs", "bypass", "ls", "ftr", "flasher", "supply", "unit", "contactor", "surge", "evp", "link", "cards", "mmu", "card_bad", "permit", "open_wire", "lifted", "shorts", "grounded"],
	"ctl": ["prog", "clock_error"],
}
const DETECTOR := ["phase", "delay", "extend", "mode", "flat", "open_loop", "failed"]


static func _parts(s: SignalSite) -> Dictionary:
	return {"site": s, "cab": s.cab, "ctl": s.ctl}


## Every signal that is not as it was built, by its number. Only those near the player can have changed since the last
## time. One with a call open has its trouble from the call.
func left() -> Dictionary:
	var busy := {}
	for j: Dictionary in open + ([active] if not active.is_empty() else []):
		busy[j.site.id] = true
	for s: SignalSite in signals.awake:
		_left.erase(s.id)
		if busy.has(s.id) or not s.visited:
			continue
		var n := _parts(_new_one(s))
		var d := {}
		for k: String in LEFT:
			var o: Object = _parts(s)[k]
			for q: String in LEFT[k]:
				var v: Variant = o.get(q)
				if v != n[k].get(q) and Share.plain(v):
					d.get_or_add(k, {})[q] = v.duplicate(true) if v is Dictionary or v is Array else v
		var loops := s.ctl.detectors.map(func(q: Dictionary) -> Array: return DETECTOR.map(func(k: String) -> Variant: return q.get(k)))
		if loops != n.ctl.detectors.map(func(q: Dictionary) -> Array: return DETECTOR.map(func(k: String) -> Variant: return q.get(k))):
			d.loops = loops
		if not d.is_empty():
			d.lefts = s.lefts()
			d.arms = s.d.has("was")
			_left[s.id] = d
	for b: Variant in Roadside.places():
		_left.erase(b.id)
		if not b.state.is_empty() and not Roadside.of(b).group(b).any(func(q: Variant) -> bool: return busy.has(q.id)):
			_left[b.id] = {"state": b.state.duplicate(true)}
	return _left


func put_left(all: Dictionary) -> void:
	_left = {}
	for b: Variant in Roadside.places():
		var was: Variant = all[b.id].get("state") if all.get(b.id) is Dictionary else {}
		Roadside.put(b, was if b.fits(was) else {})
	for id: int in all:
		var s: SignalSite = signals.site(id)
		if s == null:
			continue
		var d: Dictionary = all[id]
		if s.d.has("was") and not d.get("arms", false):
			s.rearm(d)
			d.arms = true
		if d.get("lefts", "") != s.lefts():
			s.refit(d)
			d.lefts = s.lefts()
		_left[id] = d
		var to := _parts(s)
		for k: String in to:
			Share.pour(to[k], d.get(k, {}).duplicate(true))
		Sensors.tidy(s)
		var l: Array = d.get("loops", [])
		for i in mini(l.size(), s.ctl.detectors.size()):
			# An older save has fewer of them.
			for k in mini(l[i].size(), DETECTOR.size()):
				if l[i][k] != null:
					s.ctl.detectors[i][DETECTOR[k]] = l[i][k]
		if s.visited:
			GameState.remake.emit(s)


## The cabinet comes back shut and locked, as everything does that has a door.
func unpack_job(d: Dictionary) -> bool:
	if not active.site is SignalSite:
		var all: Array = Roadside.of(active.site).group(active.site)
		var states: Variant = d.get("states")
		if not states is Dictionary or not all.all(func(q: Variant) -> bool: return q.fits(states.get(q.id))):
			return false
		Unfinished.lay_over(active, d.job)
		for q: Variant in all:
			var state: Dictionary = states[q.id].duplicate(true)
			state.erase("door")
			Roadside.put(q, state)
		_ok_t = float(d.ok)
		if _did("door_open") > 0 and _did("door_closed") == 0:
			active.deeds.append(["door_closed", null])
		return true
	var s: SignalSite = active.site
	Unfinished.lay_over(active, d.job)
	s.visited = true
	if s.d.has("was") and not d.get("arms", false):
		s.rearm(d.site)
		if active.info.has("pole"):
			active.info.pole = s.arm_now(int(active.info.pole))
	if d.get("lefts", "") != s.lefts():
		if s.resensed() and (not suits(active.kind, s) or ((["sensor", "card", "det"] + (["pole", "hurt"] if s.made_over() else [])) as Array).any(func(k: String) -> bool: return active.info.has(k))):
			return false             # what was to be done there is on hardware that is gone
		if s.made_over() and ["lamps", "fallen", "turned", "broken", "fresh", "strips", "beside"].any(func(k: String) -> bool: return d.site.get("site", {}).has(k)):
			return false             # and so was what is wrong: the call starts over, on what hangs there now
		s.refit(d.site)
		if s.one_wire() and active.info.has("pole"):
			active.info.pole = maxi(s.pole_now(int(active.info.pole)), 0)
	var n := _new_one(s)
	var full := {"site": Share.fields(n, Share.SITE_SKIP), "cab": Share.fields(n.cab, Share.CAB_SKIP), "ctl": Share.fields(n.ctl, Share.CTL_SKIP)}.duplicate(true)
	for k: String in full:
		full[k].merge(d.site[k], true)
	Share.into_site(s, full)
	Sensors.tidy(s)
	s.crane = []                     # it comes back with the cones
	for pi: int in corners("marked"):
		MastWork.marked[[s.id, pi]] = true
	_ok_t = float(d.ok)
	if _did("door_open") > 0 and _did("door_closed") == 0:
		active.deeds.append(["door_closed", null])
	GameState.remake.emit(s)
	return true


func built() -> bool:
	return true


func inject(j: Dictionary) -> void:
	if j.get("live", false):
		return
	if not j.site is SignalSite:
		Roadside.of(j.site).inject(j, _rng)
		return
	var s: SignalSite = j.site
	var c := s.cab
	var p := s.ctl.prog
	var thru: Array = [2, 6, 4, 8].filter(func(q: int) -> bool: return p.in_use[q])
	var ph: int = thru[_rng.randi() % thru.size()]
	j.info.phase = ph
	match j.kind:
		"inspect":
			s.dusty = true
			match j.info.flaw:
				"weak": c.ls[ph].bad = {"R": "weak", "Y": "weak", "G": "weak"}
				"dim":
					var n := s.lamps.filter(func(l: Dictionary) -> bool: return l.head >= 0)
					n[_rng.randi() % n.size()].bad = "dim"
				"few":
					var i := LampKind.first_to_go(s)
					if i < 0:
						j.info.flaw = ""
					else:
						s.lamps[i].bad = "few"
				"drift": s.ctl.clock_error = [-430.0, -260.0, 260.0, 430.0][_rng.randi() % 4]
				"det":
					for i in s.carded():
						if s.ctl.detectors[i].phase in [3, 4, 7, 8]:
							c.cards[s.card_of(i)].bad = {"dead": true}
							j.info.card = s.card_of(i)
							break
			GameState.remake.emit(s)
			return
		"stop_time": c.sw.stop_time = "STOP"
		"police_flash": c.sw.police_flash = true
		"police_off": c.sw.police_signals = false
		"controller_off":
			c.sw.controller = false
			# Off for long enough, it has lost the time as well: that shows only once it runs again.
			if s.d.coordinated and _rng.randf() < 0.35:
				j.info.clock = true
				s.ctl.clock_error = [-25200.0, 18000.0, 25200.0, -18000.0][_rng.randi() % 4]
		"card": c.mmu.card = false
		"card_dirty": c.card_bad = "dirty"
		"card_wrong": j.info.pair = c.wrong_card()
		"door_flash": c.sw.flash = true
		"police_manual": c.sw.police_manual = true
		"breaker": c.breaker.signal = false
		"transfer": c.inlet = "GEN"
		"power_dip":
			s.ctl.log.append([fposmod(s.ctl.clock - 2400.0, 86400.0), "POWER UP"])
			c.m_log.append([fposmod(s.ctl.clock - 2412.0, 86400.0), "LOW LINE", []])
		"free_run": p.mode = "FREE"
		"walk_short":
			for q: int in Controller.PEDS:
				if p.ped_use[q]:
					p.walk[q] = 4.0
		"ped_recall":
			j.info.phase = _with_button(s)
			p.ped_recall[j.info.phase] = true
		"max_recall":
			j.info.phase = _side(s)
			p.max_recall[j.info.phase] = true
		"passage":
			j.info.phase = _side(s)
			j.info.was = p.passage[j.info.phase]
			p.passage[j.info.phase] = 0.5
		"omit":
			j.info.phase = 1 if p.in_use[1] else 5
			p.omit[j.info.phase] = true
		"ls_open" when Hybrid.is_one(s.d): HybridJobs.one_red(j, _rng)
		"ls_open": c.ls[ph].bad = {["R", "G"][_rng.randi() % 2]: "open"}
		"ls_short":
			# Green stuck on while the other street has its turn.
			c.ls[ph].bad = {"G": "short"}
		"controller_dead": c.unit.bad = {"dead": true}
		"flasher":
			var sides := range(1, 17).filter(func(ch: int) -> bool: return c.used[ch] and c.flash_prog[ch] > 0).map(c.flash_side)
			c.flasher.bad = {sides[_rng.randi() % sides.size()]: true}
		"relay_flash":
			j.info.relay = Cabinet.relay_of(ph)
			c.ftr[j.info.relay].bad = {"flash": true}
		"relay_open":
			var pairs := c.red_pairs()
			j.info.relay = pairs[_rng.randi() % pairs.size()]
			j.info.phase = c.on_relay(j.info.relay)[1]
			# Also at a signal that is asleep, as most are when the call comes in: it trips now, and stays tripped.
			_to_red(s, c.on_relay(j.info.relay))
			c.ftr[j.info.relay].bad = {"normal": true}
			for i in 20:
				s.tick()
		"supply_weak":
			c.supply.bad = {"tired": true}
			c.warm = 0.5
			# It has been at this all day.
			for ago: float in [2900.0, 1700.0, 640.0]:
				c.m_log.append([fposmod(s.ctl.clock - ago, 86400.0), "24V-1", []])
		# Dead, or not quite: too little is as bad as nothing.
		"supply": c.supply.bad = {"dead": true} if _rng.randf() < 0.6 else {"low": [13.8, 15.2, 16.6][_rng.randi() % 3]}
		"contactor": c.contactor.bad = {"open": true}
		"monitor": c.mmu.bad = {"dead": true}
		"bbs": c.bbs.bad = {"dead": true}
		"evp_dead": c.evp.bad = {"dead": true}
		"evp_stuck":
			var q: Array = s.evp.keys()
			ph = q[_rng.randi() % q.size()]
			j.info.phase = ph
			s.evp_bad[ph] = "stuck"
		"rail_stuck": c.link.bad = {"open": true}
		"rail_short": p.rail_green = 3.0
		"surge":
			c.surge.bad = {"short": true}
			c.breaker.main = false
		"led":
			var rides := s.d.has("bike") and _rng.randf() < 0.5
			var n := s.lamps.filter(func(l: Dictionary) -> bool: return l.head >= 0 and SignalSite.is_bike(s.d.heads[l.head]) == rides)
			n[_rng.randi() % n.size()].bad = "dead"
			if rides:
				j.text = "One of the lights on the bicycle signal by the path is out. The riders are guessing."
		"led_part": s.lamps[LampKind.first_to_go(s)].bad = "part"
		"walk_led":
			# The hand and the walking person are one module, and go together.
			for i: int in s.ped_lamps[_rng.randi() % s.ped_lamps.size()]:
				s.lamps[i].bad = "dead"
		"walk_half": s.lamps[s.ped_lamps[_rng.randi() % s.ped_lamps.size()][_rng.randi() % 2]].bad = "dead"
		"count_dark", "count_wrong":
			# The numbers have their place in the module with the hand.
			s.lamps[s.ped_lamps[_rng.randi() % s.ped_lamps.size()][0]].bad = "nocount" if j.kind == "count_dark" else "count"
		"relamp", "relamp_all":
			j.info.lamps = Array(to_change(j.kind, s, int(j.get("head", -1))))
			j.info.seen = {}
			# The shop has put what it takes on the truck, beside what is there anyway.
			j.info.brought = modules(s, j.info.lamps)
			for type: String in j.info.brought:
				Kit.stock[type] = int(Kit.stock.get(type, 0)) + int(j.info.brought[type])
		"housings":
			j.info.first = s.renew.is_empty()
			j.info.heads = [] if j.info.first else Array(Renewal.next(s)[1]).duplicate()
			if not j.info.first:
				j.info.show = j.info.heads[0]
				j.info.lamps = []
				j.info.seen = {}
				j.info.brought = {}
				for h: int in j.info.heads:
					if Renewal.todo(s, h):
						s.beside[h] = Renewal.blank()
						var type: String = HeadSwap.PARTS[HeadSwap.right(s, h).type]
						j.info.brought[type] = int(j.info.brought.get(type, 0)) + 1
					j.info.lamps.append_array(HeadSwap.lamps(s, h))
				j.info.crate = true
				if practice or not weigh.is_valid():
					load_crate()
		"masts":
			j.info.survey = s.masts.is_empty()
			if j.info.survey:
				MastWork.marked.clear()
			elif s.masts.stage == MastWork.ORDERED:
				for pi: int in MastWork.masts(s):
					s.raising[pi] = MastWork.HOLE
			else:
				var pi := MastWork.next(s)
				s.raising[pi] = MastWork.OLD
				j.info.corner = pi
				j.info.show = MastWork.heads(s, pi)[0]
				# With the last corner the whole signal starts up again, so every new light has to be seen.
				j.info.lamps = []
				for q: int in MastWork.masts(s) if MastWork.up(s).size() + 1 >= MastWork.masts(s).size() else [pi]:
					j.info.lamps.append_array(MastWork.lamps(s, q))
				j.info.seen = {}
		"borders":
			j.info.plates = Strips.bare(s)
			j.info.show = j.info.plates[0]
			for h: int in j.info.plates:
				s.strips[h] = Strips.TODO
			j.info.brought = {Strips.PART: j.info.plates.size()}
			Kit.stock[Strips.PART] = int(Kit.stock.get(Strips.PART, 0)) + j.info.plates.size()
		"head", "walk_head":
			j.info.hurt = HeadSwap.sane(j.kind, s, j.info.get("hurt"), _rng)
			var h: int = j.info.hurt.head
			j.info.lamps = Array(HeadSwap.lamps(s, h)).duplicate()
			j.info.seen = {}
			HeadSwap.damage(s, h, j.info.hurt.what, j.info.hurt.part)
		"turned":
			var arms := range(s.d.heads.size()).filter(func(i: int) -> bool: return s.d.heads[i].mount == "arm")
			s.turned[arms[_rng.randi() % arms.size()]] = 0.75 * (1.0 if _rng.randf() < 0.5 else -1.0)
		"button_dead", "button_stuck", "button_wire":
			var b := range(s.d.peds.size()).filter(func(i: int) -> bool: return s.d.peds[i].get("button", false))
			s.stuck_button[b[_rng.randi() % b.size()]] = j.kind.trim_prefix("button_")
		"clock": s.ctl.clock_error = [-25200.0, 18000.0, 25200.0, -18000.0][_rng.randi() % 4]
		"yellow":
			# Both of them, or only one: the other is right then, and has to stay as it is.
			var which := _rng.randi() % 3
			for q: int in ([2, 6] if ph in [2, 6] else [4, 8]):
				if p.in_use[q]:
					if which != 1:
						p.yellow[q] = 3.0
					if which != 2:
						p.red[q] = minf(1.0, p.red[q])
			if s.ctl.audit().is_empty():
				for q: int in ([2, 6] if ph in [2, 6] else [4, 8]):
					if p.in_use[q]:
						p.yellow[q] = 3.0
						p.red[q] = 1.0
		"bike_min":
			for q in range(1, 9):
				if p.bike_need[q] > 0.0:
					p.min_green[q] = 5.0
					p.bike_min[q] = 0.0
		"ped":
			for q: int in Controller.PEDS:
				if p.ped_use[q]:
					p.ped_clear[q] = floorf(Controller_need(p, q) * 0.62)
		"split":
			for q: int in [1, 5]:
				if p.in_use[q]:
					p.max1[q] = 6.0
					p.min_green[q] = 4.0
		"det_card":
			for i in s.ctl.detectors.size():
				if s.ctl.detectors[i].phase in [3, 4, 7, 8] and i < s.carded():
					c.cards[s.card_of(i)].bad = {"dead": true}
					j.info.card = s.card_of(i)
					break
		"cam_dead", "cam_dirty", "cam_aim", "zones", "fish_dead", "radar_aim", "radar_dead", "puck_hub":
			# On the side street, where it is noticed.
			var side := range(s.sensors.size()).filter(func(i: int) -> bool: return s.sensors[i].phase in [4, 8])
			var i: int = side[_rng.randi() % side.size()] if not side.is_empty() else 0
			j.info.sensor = i
			s.sensors[i].bad = {"cam_dirty": "dirty", "cam_aim": "aim", "radar_aim": "aim", "zones": "zones"}.get(j.kind, "dead")
			if j.kind == "zones":
				s.sensors[i].shift = Vector2([4.0, 5.0, 6.0][_rng.randi() % 3], [-2.5, 2.5, 3.0][_rng.randi() % 3])
		"puck_flat":
			for i in s.ctl.detectors.size():
				if s.ctl.detectors[i].phase in [3, 4, 7, 8]:
					s.ctl.detectors[i].flat = true
					j.info.det = i
					break
		"loop":
			j.info.det = _loop_of(s)
			if j.info.det >= 0:
				s.ctl.detectors[j.info.det].open_loop = true
		"splice", "ground":
			var m := range(s.d.poles.size()).filter(func(i: int) -> bool: return s.d.poles[i].kind == "mast")
			# The wires are joined at the foot of a pole that carries heads of that phase.
			var carry := []
			for i in s.lamps.size():
				var on := s.pole_of(i)
				if on in m and s.lamps[i].head >= 0 and s.lamps[i].circuit / 3 in thru and s.lamps[i].circuit % 3 == 0:
					carry.append([on, int(s.lamps[i].circuit / 3)])
			if carry.is_empty():
				s.bad_splice = m[_rng.randi() % m.size()]
			else:
				var one: Array = carry[_rng.randi() % carry.size()]
				s.bad_splice = one[0]
				ph = one[1]
				j.info.phase = ph
			if j.kind == "splice":
				c.shorts.append([ph * 3, ph * 3 + 2])
			else:
				# The green: flash never feeds it, so the breaker holds until that street has its turn.
				c.grounded[ph * 3 + 2] = true
		"pole":
			var m := range(s.d.poles.size()).filter(func(i: int) -> bool: return s.d.poles[i].kind in ["mast", "post", "pedestal"])
			var pi: int = m[_rng.randi() % m.size()]
			s.knock_down(pi, _rng.randf() * TAU)
			j.info.pole = pi
	if LOG_BOOK.has(j.kind):
		var line: String = SignalGear.say(LOG_BOOK[j.kind][_rng.randi() % LOG_BOOK[j.kind].size()])
		if s.notes.is_empty() or not str(s.notes[-1]).ends_with(line):
			s.notes.append("Yesterday. " + line)
	# What it has been doing since: run on until it shows.
	if s.awake:
		# That time is behind it: its clock ends up where it was.
		s.ctl.clock = fposmod(s.ctl.clock - 150.0, 86400.0)
		for i in 1500:
			s.tick()
		s.cab.events.clear()
	GameState.remake.emit(s)


## What whoever was here last wrote in the log book, where that is how the trouble began. It names the work, and not the mistake.
const LOG_BOOK := {
	"card": ["Yearly monitor test. Monitor back in.", "Monitor cleaned and tested."], "card_dirty": ["Water on the shelf after the storm. Wiped down.", "Yearly monitor test. Monitor back in."],
	"card_wrong": ["Two monitors tested at the shop, this one's and another. Back in.", "Yearly monitor test. Cards out and in."],
	"controller_off": ["Controller's fan cleaned.", "New data cable to the controller."], "door_flash": ["Field terminals tightened, in flash.", "Load switch changed on trial, in flash. Old one back in."],
	"stop_time": ["Channel outputs metered.", "Checked phases one by one."], "transfer": ["Power out on the street. Ran on the generator.", "Generator picked up."],
	"free_run": ["Coordination checked, one signal at a time.", "Detection tested at night."], "max_recall": ["Side street detection out. Kept it going for now.", "Traffic count, side street."],
	"omit": ["Left lane closed for the water crew.", "Lane work, left turn closed."], "passage": ["Side street timing tried out.", "Phase times typed in again after a controller change."],
	"ped_recall": ["Walk buttons out for the sidewalk work.", "New curb ramp. Buttons back on."], "walk_short": ["Phase times typed in again after a controller change."],
}


## Runs a signal on to where another street has just got its green and these channels are all at red. A relay that goes
## then is told by all of them: a moment earlier, one of them can still have green and the monitor misses only the other.
## It must be a green that none of them may share: beside a left arrow, one of them can follow within the second.
static func _to_red(s: SignalSite, chs: Array) -> void:
	var was := true
	var clock := s.ctl.clock
	var rest := range(1, 9).filter(func(ch: int) -> bool: return s.cab.used[ch] and not ch in chs)
	var apart := rest.filter(func(ch: int) -> bool: return chs.all(func(o: int) -> bool: return not s.cab.permit.has(s.cab._key(ch, o))))
	if not apart.is_empty():
		rest = apart
	for i in 3000:
		if i % 7 == 0:
			# Cars that nobody sees, or one street could rest in green for good.
			for d: Dictionary in s.ctl.detectors:
				d.on = i % 70 < 21
		var others := rest.any(func(ch: int) -> bool: return s.ctl.out[ch] & 4 != 0)
		var now: bool = s.cab.mode == Cabinet.NORMAL and others and chs.all(func(ch: int) -> bool: return s.ctl.out[ch] & 1 != 0)
		if now and not was:
			break
		was = now
		s.tick()
	s.ctl.clock = clock


static func Controller_need(p: Dictionary, q: int) -> float:
	return maxf(6.0, ceilf(p.crossing_ft[q] / 3.5))


## Whether the thing that was broken is right again.
func mended(j: Dictionary) -> bool:
	if not j.site is SignalSite:
		return Roadside.of(j.site).group(j.site).all(func(q: Variant) -> bool: return q.fine())
	var s: SignalSite = j.site
	var c := s.cab
	var p := s.ctl.prog
	if not _parts_good(c) or not s.ctl.loaded() or not c.shorts.is_empty() or not c.grounded.is_empty():
		return false
	match j.kind:
		"inspect": return s.dead_lamps().is_empty() and absf(s.ctl.clock_error) < 90.0
		"stop_time": return c.sw.stop_time == "AUTO"
		"police_flash": return not c.sw.police_flash
		"police_off": return c.sw.police_signals
		"controller_off": return c.sw.controller
		"card", "card_dirty", "card_wrong": return c.mmu.card
		"door_flash": return not c.sw.flash
		"police_manual": return not c.sw.police_manual
		"breaker": return c.breaker.signal
		"transfer": return c.inlet == "LINE"
		"power_dip": return j.info.has("monitor") and j.info.has("log")
		"free_run": return p.mode == "TOD"
		"ped_recall": return not p.ped_recall[j.info.phase]
		"max_recall": return not p.max_recall[j.info.phase]
		"passage": return absf(p.passage[j.info.phase] - float(j.info.get("was", 2.5))) < 1.0
		"omit": return not p.omit[1] and not p.omit[5]
		"clock": return absf(s.ctl.clock_error) < 90.0
		"yellow", "ped", "walk_short", "rail_short", "bike_min": return s.ctl.audit().is_empty()
		"evp_stuck": return s.evp_bad.is_empty()
		"split":
			for q: int in [1, 5]:
				if p.in_use[q] and (p.max1[q] < 12.0 or p.max1[q] > 40.0 or p.min_green[q] < 4.0):
					return false
			return true
		"det_card": return c.cards[j.info.card].in and c.cards[j.info.card].bad.is_empty()
		"loop":
			var d: Dictionary = s.ctl.detectors[j.info.det]
			# The road is cut another day. Until then the bad loop is ignored and the phase is recalled.
			return d.failed and (p.recall[d.phase] or p.soft_recall[d.phase])
		"cam_dead", "cam_dirty", "cam_aim", "zones", "fish_dead", "radar_aim", "radar_dead", "puck_flat", "puck_hub": return not s.blind()
		"turned": return s.turned.is_empty()
		"head", "walk_head": return s.broken.is_empty() and s.fresh.keys().all(func(h: int) -> bool: return HeadSwap.wrong(s, h).is_empty())
		"button_dead", "button_stuck", "button_wire": return s.stuck_button.is_empty()
		"splice", "ground": return s.bad_splice < 0
		"pole": return s.fallen.is_empty()
		"relamp", "relamp_all": return changed_over(j) >= j.info.lamps.size()
		"housings": return not s.renew.is_empty() if j.info.first else renewed(j) >= j.info.heads.size()
		"borders": return bordered(j) >= j.info.plates.size()
		"masts": return not s.masts.is_empty() if j.info.survey else MastWork.corner_done(s, j.info.corner) if j.info.has("corner") else poured(s) >= MastWork.masts(s).size()
	return true


static func poured(s: SignalSite) -> int:
	return MastWork.masts(s).filter(func(pi: int) -> bool: return MastWork.at(s, pi) == MastWork.FULL or s.masts.get("stage", 0) == MastWork.POURED).size()


## The poles where something of the survey has been done, by the name of the deed.
func corners(what: String) -> Array:
	var out := []
	for d: Array in active.deeds:
		if d[0] == what and not d[1] in out:
			out.append(d[1])
	return out


## The crane truck comes and goes with the cones. It parks in line with the bucket truck, away from the middle of the
## intersection where it can, and the cones go round both. How much longer that makes the place, below 0 behind the truck.
func crane(truck: Truck, on: bool) -> float:
	var s: Variant = active.get("site")
	if active.get("kind", "") != "masts" or not active.info.has("corner"):
		return 0.0
	var had: bool = not s.crane.is_empty()
	s.crane = []
	var out := crane_room(truck) if on else 0.0
	if out != 0.0:
		var h := _nose(truck)
		var at := truck.global_position + h * signf(out) * (truck.half_long() + 1.0 + CraneTruck.LONG / 2.0)
		at.y = truck.world.ground(at, at.y, at.y + 2.5)
		s.crane = [at.x, at.y, at.z, atan2(-h.x, -h.z)]
	if had or not s.crane.is_empty():
		GameState.remake.emit(s)
	return out


static func _nose(truck: Truck) -> Vector3:
	return ((-truck.global_basis.z) * Vector3(1, 0, 1)).normalized()


## The same from where the truck stands now, with nothing done about it. The crane is not needed once the arm is up.
func crane_room(truck: Truck) -> float:
	if active.get("kind", "") != "masts" or not active.info.has("corner"):
		return 0.0
	var s: SignalSite = active.site
	if MastWork.at(s, active.info.corner) >= MastWork.HUNG or not truck.can_reach(MastWork.place(s.d.poles[active.info.corner])):
		return 0.0
	var h := _nose(truck)
	var way := -1.0 if h.dot(s.at - truck.global_position) > 0.0 else 1.0
	for side: float in [way, -way]:
		var at := truck.global_position + h * side * (truck.half_long() + 1.0 + CraneTruck.LONG / 2.0)
		if BucketSpot._fits(truck, at + h * 1.2, h) and BucketSpot._fits(truck, at - h * 1.2, h):
			return side * (1.0 + CraneTruck.LONG)
	return way * (1.0 + CraneTruck.LONG)


## The heads for this visit go from the yard onto the truck. `sent`: somebody else drives them out, which takes a while.
func load_crate(sent := false) -> void:
	if not active.info.get("crate", false):
		return
	active.info.crate = false
	for type: String in active.info.brought:
		Kit.stock[type] = int(Kit.stock.get(type, 0)) + int(active.info.brought[type])
	if sent:
		minutes += 25.0


## The approaches whose heads have been written down.
func listed() -> Array:
	var out := []
	for d: Array in active.deeds:
		if d[0] == "listed" and not d[1] in out:
			out.append(d[1])
	return out


static func renewed(j: Dictionary) -> int:
	return j.info.heads.filter(func(h: int) -> bool: return not Renewal.todo(j.site, h)).size()


## How many of the plates of an order have their border.
static func bordered(j: Dictionary) -> int:
	return j.info.plates.filter(func(h: int) -> bool: return Strips.done(j.site, h)).size()


## How many of the bulbs of an order are LEDs now.
static func changed_over(j: Dictionary) -> int:
	return j.info.lamps.filter(func(i: int) -> bool: return j.site.leds.has(i) and j.site.lamps[i].bad == "").size()


## Whether the monitor has been read since the last module went in.
func _read_after() -> bool:
	for i in range(active.deeds.size() - 1, -1, -1):
		var d: Array = active.deeds[i]
		if d[0] == "monitor_help" or d[0] == "looked" and d[1] == "monitor":
			return true
		if d[0] == "fitted":
			return false
	return false


## Takes what is left of the modules for an order off the truck again. Those that went in are on the shop's bill, not on the job's.
func _hand_in() -> void:
	var over: Dictionary = active.info.get("brought", {})
	if active.info.get("crate", false):
		return
	for type: String in over:
		var new_: int = active.deeds.filter(func(d: Array) -> bool: return d[0] == "fitted" and d[1][0] == type and d[1][2].new).size()
		Kit.spent = maxf(0.0, Kit.spent - mini(new_, int(over[type])) * float(Kit.PARTS[type][1]))
		# Never more than the bins hold, where the order was begun before the game was closed.
		Kit.stock[type] = mini(maxi(0, int(Kit.stock.get(type, 0)) - maxi(0, int(over[type]) - new_)), Kit.PARTS[type][2])


## What still has to be true before the job can be closed: [text, done].
func checks() -> Array:
	if active.is_empty():
		return []
	if not active.site is SignalSite:
		return Roadside.of(active.site).checks(active, _ok_t)
	var s: SignalSite = active.site
	var c := s.cab
	var cab: Cabinet3D = signals.cabs.get(s.id)
	var list := []
	if active.kind == "inspect":
		var seen: Dictionary = active.info.seen
		var reds := _outputs(s)
		var n := reds.filter(func(ch: int) -> bool: return seen.has(ch)).size()
		list.append(["Monitor read", _did("monitor_help") > 0 or active.deeds.any(func(d: Array) -> bool: return d[0] == "looked" and d[1] == "monitor"), true])
		list.append(["Supply voltage metered at a breaker", seen.has("volts"), true])
		list.append(["Lit output metered on each phase, %d of %d" % [n, reds.size()], n >= reds.size(), true])
		list.append(["Controller clock checked", seen.has("clock"), true])
		list.append(["Air filter changed", not s.dusty, true])
		list.append(["All parts in, switches normal, no wires lifted", c.lifted.is_empty() and _parts_in(c) and c.sw.controller and c.sw.stop_time == "AUTO" and not c.sw.flash and not c.sw.police_flash and c.sw.police_signals and not c.sw.police_manual and c.breaker.main and c.breaker.signal and c.breaker.aux and s.cab.healthy() and not s.lamps.any(func(l: Dictionary) -> bool: return l.bad == "out")])
		list.append(["Cabinet and police door locked", cab == null or (not cab.open and cab.locked and not cab.police_open and not c.bbs_open)])
		return list
	var planned: bool = active.kind in ORDERS
	var said := ""
	if active.kind == "borders":
		said = "Borders on, %d of %d" % [bordered(active), active.info.plates.size()]
	elif active.kind == "housings":
		said = "Set ordered" if active.info.first else "New heads up, %d of %d" % [renewed(active), active.info.heads.size()]
		if active.info.first:
			var all := Renewal.groups(s).size()
			list.append(["Approaches written down, %d of %d" % [listed().size(), all], listed().size() >= all])
	elif active.kind == "masts":
		var all := MastWork.masts(s).size()
		if active.info.survey:
			said = "New arms ordered"
			for q: Array in [["surveyed", "Mast arms checked"], ["marked", "New foundations marked"]]:
				var n := corners(q[0]).size()
				list.append(["%s, %d of %d" % [q[1], n, all], n >= all])
		elif active.info.has("corner"):
			said = "New mast arm up, wired and aimed"
		else:
			said = "Foundations poured, %d of %d" % [poured(s), all]
	if active.kind == "power_dip":
		said = "Monitor and event log read"
	list.append([said if said != "" else "Bulbs changed for LEDs, %d of %d" % [changed_over(active), active.info.lamps.size()] if planned else "Fault fixed", mended(active) and s.dead_lamps().is_empty() and s.fallen.is_empty() and c.lifted.is_empty() and _parts_in(c)])
	list.append(["Switches back to normal", c.sw.controller and c.sw.stop_time == "AUTO" and not c.sw.flash and not c.sw.police_flash and c.sw.police_signals and not c.sw.police_manual and c.breaker.main and c.breaker.signal and c.breaker.aux and not s.ctl.flash_input])
	if active.kind.begins_with("evp") or active.kind.begins_with("rail"):
		list.append(["Preemption tested or seen working", active.info.has("tested")])
	if active.kind in IN_FLASH:
		list.append(["Flash tried again, and all of it flashes", active.info.has("flashed")])
	if active.info.has("clock") and mended(active):
		list.append(["Controller's clock right", absf(s.ctl.clock_error) < 90.0])
	# Only once the fault itself is mended, or the list would name a timing fault before it's found.
	for left: String in left_wrong(s) if mended(active) else []:
		list.append([left, false])
	if Hybrid.is_one(s.d):
		list.append(["Button pressed and a whole round seen", active.info.has("proved")])
	if active.kind in HeadSwap.KINDS:
		# What is still wrong with the new one is there for all to see.
		for left: String in HeadSwap.wrong(s, active.info.hurt.head):
			list.append([left, false])
	if active.info.has("lamps"):
		var lit: int = active.info.seen.size()
		list.append(["New lights seen lit, %d of %d" % [lit, active.info.lamps.size()], lit >= active.info.lamps.size(), true])
		list.append(["Monitor read after the last one went in", _read_after(), true])
	if active.info.has("plates"):
		var seen_: int = active.info.plates.filter(func(h: int) -> bool: return Strips.at(s, h) == Strips.SEEN).size()
		list.append(["Borders seen to shine back, %d of %d" % [seen_, active.info.plates.size()], seen_ >= active.info.plates.size(), true])
	list.append(["Signal runs normally for 45 seconds", _ok_t >= 45.0])
	list.append(["Cabinet and police door locked", cab == null or (not cab.open and cab.locked and not cab.police_open and not c.bbs_open)])
	return list


## What was changed in the controller and would do harm after the truck has gone. Empty on almost every call.
static func left_wrong(s: SignalSite) -> Array[String]:
	var out: Array[String] = []
	var p := s.ctl.prog
	if not s.unhooked.is_empty():
		out.append("Every push button wired up again")
	if not s.ctl.loaded():
		return out
	if not s.ctl.audit().is_empty():
		out.append("Timing passes the database check")
	if p.omit.any(func(v: bool) -> bool: return v):
		out.append("No phase left on OMIT")
	if p.mode != "TOD":
		out.append("Controller back on its day plan")
	for q in unheard(s):
		out.append("Phase %d on recall while its detector is marked FAILED" % q if s.ctl.detectors.any(func(d: Dictionary) -> bool: return d.phase == q and d.get("open_loop", false)) else "No working detector marked FAILED")
	return out


## Phases with a detector the controller has been told not to hear, and no recall to give them a green without it:
## whoever waits over that detector waits for good.
static func unheard(s: SignalSite) -> Array[int]:
	var out: Array[int] = []
	var p := s.ctl.prog
	for d: Dictionary in s.ctl.detectors:
		var q := int(d.phase)
		if d.get("failed", false) and p.in_use[q] and not (p.recall[q] or p.soft_recall[q] or p.max_recall[q]) and not q in out:
			out.append(q)
	return out


## No part in place has anything wrong with it.
static func _parts_good(c: Cabinet) -> bool:
	for list: Array in [c.ls, c.ftr, c.cards, [c.flasher, c.supply, c.unit, c.contactor, c.surge, c.mmu, c.evp, c.link, c.bbs]]:
		for q: Dictionary in list:
			if not q.is_empty() and not q.bad.is_empty():
				return false
	return c.card_bad == ""


static func _parts_in(c: Cabinet) -> bool:
	for ch in range(1, 17):
		if c.used[ch] and not c.ls[ch].in:
			return false
	for r in range(1, 7):
		if not c.ftr[r].in:
			return false
	for i in range(1, 9):
		if not c.cards[i].in:
			return false
	return c.bbs.in and not c.bypass and c.evp.in and c.link.in and c.flasher.in and c.supply.in and c.unit.in and c.contactor.in and c.surge.in and c.mmu.in and c.mmu.card


func ready_to_close() -> bool:
	var l := checks()
	return not l.is_empty() and l.all(func(x: Array) -> bool: return x[1] or x.size() > 2)


## The channels whose outputs are to be metered.
static func _outputs(s: SignalSite) -> Array:
	return range(1, 9).filter(func(ch: int) -> bool: return s.cab.used[ch] == 1)


## What an inspection has looked at: read off the meter and the controller's screen.
func _look() -> void:
	var seen: Dictionary = active.info.seen
	var s: SignalSite = active.site
	var pl := GameState.player
	if pl and pl.reading != "" and pl.target and pl.target.info.has("probe"):
		var b: PackedStringArray = str(pl.target.info.probe.call()).split(":")
		if b[0] in ["main", "filtered", "line"]:
			seen.volts = true
		elif b[0] in ["out", "field"] and s.cab.volts[int(b[1]) * 3 + int(b[2])] > 20.0:
			seen[int(b[1])] = true
	var cab: Cabinet3D = signals.cabs.get(s.id)
	if cab and cab.open and cab.panel.path == cab.panel.places().clock and s.cab.controller_on():
		seen.clock = true


## Whether what happened has been looked up: what the monitor stored, and what the controller wrote down.
func _look_back() -> void:
	if _did("monitor_help") > 0:
		active.info.monitor = true
	var cab: Cabinet3D = signals.cabs.get(active.site.id)
	if cab and cab.open and cab.panel.path == cab.panel.places().log and active.site.cab.controller_on():
		active.info.log = true


func _process(delta: float) -> void:
	_t += delta
	_look_t += delta
	if _look_t > 0.5:
		_look_t = 0.0
		_get_ready()
	if active.is_empty():
		return
	minutes += delta / 60.0
	var survey: int = active.site.id if active.kind == "masts" and active.info.survey else -1
	if survey != MastWork.surveying:
		MastWork.surveying = survey
		# Somebody may be at that signal already: it is drawn again, with its places to measure at.
		if survey >= 0:
			GameState.remake.emit(active.site)
	var list: int = active.site.id if active.kind == "housings" and active.info.first else -1
	if list != Renewal.writing:
		Renewal.writing = list
		# The same for a list of its heads.
		if list >= 0:
			GameState.remake.emit(active.site)
	if not active.site is SignalSite:
		_ok_t = Roadside.of(active.site).watch(active, _ok_t, delta)
		return
	var s: SignalSite = active.site
	if active.kind == "inspect":
		_look()
	elif active.kind == "power_dip" and not mended(active):
		_look_back()
	elif active.kind in ORDERS and not active.info.has("lamps"):
		pass
	elif active.kind in ORDERS or active.kind in HeadSwap.KINDS:
		# Seen on a head with its wires crossed, a light has shown nothing yet.
		for i: int in active.info.lamps:
			if s.leds.has(i) and s.lamps[i].bad == "" and s.awake and s.lit(i) and (active.kind in ORDERS and (active.kind not in ["housings", "masts"] or s.fresh.has(s.lamps[i].head)) or mended(active)):
				active.info.seen[i] = true
	elif mended(active):
		if Hybrid.is_one(s.d):
			HybridJobs.watch(active)
		# Long enough in flash to see both halves of it.
		if active.kind in IN_FLASH and not active.info.has("flashed"):
			if s.cab.mode != Cabinet.FLASH or float(active.info.get("flash_from", 0.0)) > s.cab.t:
				active.info.erase("flash_from")
			elif s.cab.t - float(active.info.get_or_add("flash_from", s.cab.t)) >= 3.0:
				active.info.flashed = true
		# Seen to begin after the repair: a call left over from the fault proves nothing. A railroad signal is asked about trains
		# only. A call for a fire engine, or a test call for one that is still on, says nothing about its relay.
		var trains: bool = active.kind.begins_with("rail")
		if s.ctl.rail_st == Controller.NO_TRAIN and (trains or s.ctl.pre == 0):
			active.info.calm = true
		elif active.info.has("calm") and (trains or s.ctl.rail_st == Controller.NO_TRAIN):
			active.info.tested = true
	_ok_t = _ok_t + delta if s.awake and s.cab.healthy() and s.ctl.state == Controller.RUN and not s.ctl.stop_time else 0.0


## Something was done at a place that is no signal: it counts for the call that is about it.
func at_place(b: Variant, what: String, info: Variant) -> void:
	if not active.is_empty() and not active.site is SignalSite and b in Roadside.of(active.site).group(active.site):
		active.deeds.append([what, info])


func _deed(what: String, site: SignalSite, info: Variant) -> void:
	if active.is_empty() or (site != null and site != active.site):
		return
	active.deeds.append([what, info])


# ---------------------------------------------------------------- the report

## Four causes to choose from, with the true one among them.
func choices() -> Array:
	if active.kind == "inspect":
		return FOUND.keys()
	if active.kind in ORDERS:
		return [active.kind]
	var right: String = active.kind
	if not active.site is SignalSite:
		return Roadside.of(active.site).choices(active, _rng)
	var out := [right]
	# Only what this signal has can have failed. Those that look the same come first, then anything else.
	var rest := causes().keys().filter(func(k: String) -> bool: return k != right and k not in ORDERS and not (k in SAME and right in SAME) and suits(k, active.site))
	var near := rest.filter(func(k: String) -> bool: return ALIKE.any(func(l: Array) -> bool: return right in l and k in l))
	for from: Array in [near, rest]:
		while out.size() < 4 and not from.is_empty():
			var k: String = from.pop_at(_rng.randi() % from.size())
			if k not in out:
				out.append(k)
	out.sort()
	return out


## A sentence as it stands inside another: its first letter small, unless it begins with a name in capitals.
static func within(text: String) -> String:
	return text if text.length() > 1 and text[1] != " " and text[1] == text[1].to_upper() and text[1] != text[1].to_lower() else text.left(1).to_lower() + text.substr(1)


static func cause(k: String) -> String:
	return SignalGear.say(FOUND[k] if FOUND.has(k) else Roadside.all("CAUSES").merged(causes())[k])


## An inspection: what was looked at, and whether the small fault was found and put right.
func _close_inspection(said: String) -> Dictionary:
	var notes := []
	var total := 20
	if _did("live_wire") > 0:
		total -= 12
		notes.append([-12, "Worked on a wire that was live"])
	if _did("no_cones") > 0:
		total -= 8
		notes.append([-8, "Worked over traffic with no cones out"])
	var worth := [10, 10, 15, 10, 10]
	var l := checks()
	for i in 5:
		if l[i][1]:
			total += worth[i]
		else:
			notes.append([-worth[i], "Not done: %s" % Jobs.within(str(l[i][0]))])
	var flaw: String = active.info.flaw if active.info.flaw != "" else "none"
	var fixed := mended(active)
	if said == flaw and fixed:
		total += 25
		notes.append([25, "Found it early: %s" % within(cause(flaw)) if flaw != "none" else "Nothing wrong with the signal, and you said so"])
	elif fixed:
		total += 15
		notes.append([15, "All fixed now, but the report should say: %s" % within(cause(flaw))])
	elif said == flaw:
		total += 8
		notes.append([8, "Found but not fixed: %s" % within(cause(flaw))])
	else:
		notes.append([0, "Missed: %s. Expect a call about it soon" % within(cause(flaw))])
	if not fixed:
		_settle(active.site)
	return {"total": total, "notes": notes, "fixed": fixed}


## Puts a small fault away until it comes back as a big one.
func _settle(s: SignalSite) -> void:
	for ch in range(1, 17):
		s.cab.ls[ch].bad.clear()
	for i in range(1, 9):
		s.cab.cards[i].bad.clear()
	for q in s.lamps:
		if q.bad in ["dim", "few"]:
			q.bad = ""
	s.ctl.clock_error = 0.0


func _did(what: String) -> int:
	return active.deeds.filter(func(d: Array) -> bool: return d[0] == what).size()


## Marks out of a hundred, and why.
func close(cause: String) -> Dictionary:
	var notes := []
	if active.kind == "inspect":
		var q := _close_inspection(cause)
		return _paid(q.total, 5 if q.total >= 95 else (4 if q.total >= 85 else (3 if q.total >= 70 else (2 if q.total >= 55 else 1))), q.notes, cause, q.fixed)
	var safety := 35
	if _did("live_wire") > 0:
		safety -= 18
		notes.append([-18, "Worked on a wire that was live"])
	if _did("no_cones") > 0:
		safety -= 12
		notes.append([-12, "Worked over traffic with no cones out"])
	if _did("track") > 0:
		safety -= 10
		notes.append([-10, "On the track with a train coming"])
	if _did("few_faces") > 0:
		safety -= 12
		notes.append([-12, "Took a signal down before the new one was showing"])
	if _did("bump") > 0:
		safety -= 5
		notes.append([-5, "Hit something with the truck"])
	var right := 20
	var first_reset := -1
	var first_look := -1
	for i in active.deeds.size():
		var d: Array = active.deeds[i]
		if d[0] == "reset" and str(d[1]) != "" and first_reset < 0:
			first_reset = i
		if d[0] in ["looked", "monitor_help"] and first_look < 0 and (d[0] == "monitor_help" or d[1] == "monitor"):
			first_look = i
	if first_reset >= 0 and (first_look < 0 or first_look > first_reset):
		right -= 8
		notes.append([-8, "Reset the monitor before reading what it stored"])
	if _did("reset") > 3:
		right -= 4
		notes.append([-4, "Kept resetting instead of finding the fault"])
	# New parts that replaced good ones.
	var waste := 0
	for d: Array in active.deeds:
		if d[0] == "pulled" and d[1][2].is_empty():
			waste += 1
		elif d[0] == "fitted" and not d[1][2].new and d[1][2].bad.is_empty():
			waste -= 1
	waste = maxi(0, waste)
	if waste > 0:
		right -= mini(12, waste * 3)
		notes.append([-mini(12, waste * 3), "%d good part%s replaced for no reason" % [waste, "" if waste == 1 else "s"]])
	if active.info.has("lamps") or active.info.has("plates"):
		for c: Array in checks():
			if c.size() > 2 and not c[1]:
				right -= 4
				notes.append([-4, "Not done: %s" % within(str(c[0]))])
	if active.site is SignalSite:
		Strips.settle(active.site)
	if active.kind in ORDERS:
		_hand_in()
	if _did("miscount") > 0:
		right -= 4
		notes.append([-4, "Ordered arms of the wrong length at first" if active.kind == "masts" else "Ordered the wrong number of heads at first"])
	if active.kind == "housings":
		active.site.beside.clear()
		# The next part comes tomorrow.
		if weigh.is_valid() and not practice:
			active.site.renew.wait = true
	if active.kind == "masts":
		active.site.crane = []
		if _did("shallow") > 0:
			right -= 8
			notes.append([-8, "Wanted concrete in a hole that wasn't deep enough"])
		# The utilities take two days to mark their lines, concrete three to harden, and the next corner is for tomorrow.
		var days: int = 2 if active.info.survey else 1 if active.info.has("corner") else MastWork.CURE
		MastWork.finish(active.site, active.info.get("corner", -1), days if weigh.is_valid() and not practice else 0)
		GameState.remake.emit(active.site)
	var known := 0
	if active.kind in ORDERS:
		known = 20
		notes.append([20, "Work order done: %s" % within(cause(active.kind))])
	else:
		var real: String = active.kind if active.site is SignalSite else Roadside.of(active.site).truth(active)
		known = 20 if cause == real else 0
		notes.append([known, ("Found the real cause: %s" if known > 0 else "The real cause was: %s") % within(cause(real))])
	var late := maxf(0.0, minutes / active.limit - 1.0)
	var time := maxi(0, 15 - int(late * 20.0))
	if time < 15:
		notes.append([time - 15, "Took %d minutes; the target was %d" % [int(minutes), active.limit]])
	var records := 10 if _did("door_open") == 0 or _did("door_closed") > 0 else 4
	var total := safety + maxi(0, right) + known + time + records
	var stars := 5 if total >= 95 else (4 if total >= 85 else (3 if total >= 70 else (2 if total >= 55 else 1)))
	if safety < 18:
		stars = mini(stars, 2)
	return _paid(total, stars, notes, cause, true)


func _paid(total: int, stars: int, notes: Array, said: String, fixed: bool) -> Dictionary:
	var pay: float = active.pay * [0.5, 0.75, 0.9, 1.0, 1.1][stars - 1]
	var r := {"kind": active.kind, "fixed": fixed, "title": active.title, "site": active.site, "total": total, "stars": stars, "notes": notes, "pay": pay, "parts": Kit.spent, "minutes": minutes, "was": level()}
	if not practice:
		money += pay - Kit.spent
		done_count += 1
		stars_sum += stars
	r.level = level()
	active.site.notes.append("%s. %s. %s" % [_date(), active.title, Jobs.cause(said)])
	active = {}
	save()
	finished.emit(r)
	changed.emit()
	return r


func _date() -> String:
	return "%02d:%02d" % [int(signals.clock / 3600.0), int(signals.clock / 60.0) % 60]


## Puts everything at a signal back as it should be, when a job is given up.
func heal(at: Variant) -> void:
	if not at is SignalSite:
		Roadside.of(at).heal(at)
		return
	var s: SignalSite = at
	Party.touch(s)
	var c := s.cab
	c.sw = {"controller": true, "stop_time": "AUTO", "flash": false, "police_flash": false, "police_signals": true, "police_manual": false}
	for k: String in c.breaker:
		c.breaker[k] = true
	for list: Array in [c.ls, c.ftr, c.cards, [c.flasher, c.supply, c.unit, c.contactor, c.surge, c.mmu, c.evp, c.link, c.bbs]]:
		for q: Dictionary in list:
			q.in = true
			q.bad = {}
	c.mmu.card = true
	c.program_card()
	c.inlet = "LINE" if not c.generator else c.inlet
	c.bypass = false
	c.shorts.clear()
	c.grounded.clear()
	c.lifted.clear()
	c.open_wire.clear()
	for l in s.lamps:
		l.bad = ""
	s.fallen.clear()
	s.turned.clear()
	s.beside.clear()
	s.crane = []
	MastWork.settle(s)
	Strips.settle(s)
	HeadSwap.settle(s)
	s.stuck_button.clear()
	s.unhooked.clear()
	s.pressed.clear()
	s.evp_bad.clear()
	s.evp_seen.clear()
	for q in s.sensors:
		q.bad = ""
		q.shift = Vector2.ZERO
	for q in s.ctl.detectors:
		q.erase("flat")
	s.bad_splice = -1
	for d in s.ctl.detectors:
		d.erase("open_loop")
	s.reload_program()
	s.ctl.power_up()
	if c.m_state == Cabinet.M_FAULT:
		c.reset()
	GameState.remake.emit(s)


func give_up() -> void:
	if active.is_empty():
		return
	if active.kind in ORDERS:
		_hand_in()
	heal(active.site)
	if not practice and active.kind != "inspect":
		money -= 150.0
	active = {}
	if keeper:
		keeper.soon()
	changed.emit()
