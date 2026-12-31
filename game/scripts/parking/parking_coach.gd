class_name ParkingCoach
extends CrewCoach
## The walk-through for parking enforcement: which car is next, what to look at on it, and what that means.

const LESSONS := {
	"pk_hydrant": ["Your first ticket", "Plate, picture, ticket, tow truck.", "hydrant"],
	"pk_meters": ["Walking the meters", "Who has paid, and who paid with a phone.", "meters"],
	"pk_limit": ["The mark on the tire", "How to prove that a car hasn't moved.", "limit"],
	"pk_clean": ["Ahead of the sweeper", "Cleaning days, and what rain does to them.", "clean"],
	"pk_access": ["Accessible spaces", "Look for the placard before you write anything.", "access"],
}
const GUIDE := [
	["Stuck?", """Press {coach} on any job and you'll be walked through it: what to do next, why, and a ring around the spot. Press {coach} again to go it alone."""],
	["A ticket that stands", """Four things, and leaving one out gets a ticket thrown out:
- The plate. Point at the car and press {use}.
- A picture of the car. Hold {work}. Stand so that the sign is in it too.
- The sign for that spot. Read it, or have it in the picture.
- What proves it: the payment for a meter, the mark for a time limit, a look inside for a placard.

Then open the reader ({tablet}, then "Reader"), say what's wrong, and put the ticket under the wiper."""],
	["Being fair", """A car that's right by a minute is right. Look at the payment on the reader, not only at the meter, because many people pay by phone.
A meter that's out of order doesn't count either: the reader says so when you look up the plate. Report it from the Jobs page.
If somebody is with the car, ask them to move first. A plate that comes back stolen is for the police, not for a ticket.
A sign that nobody can read doesn't count. If there's a bag over it, report it and leave those cars alone.
Changed your mind? Point at the windshield and take the ticket back before you file."""],
	["Time limits", """Mark the front tire of every car in the zone. When the time is up, go around again. A mark that's where you left it means the car never moved. If it has turned, the car was driven and came back, and its time starts over."""],
	["What the curb says", """- Hydrant: 10 feet clear on both sides, sign or no sign.
- Crosswalk: never on it. Yellow curb by a corner: keep off.
- Bus stop: for buses, from sign to sign.
- Loading zone: only while something is being loaded.
- Accessible space: only with a valid placard.
- Double parked: standing in the lane beside parked cars.
- Everybody parks facing the way traffic goes on that side."""],
	["Street cleaning", """The sign gives a day and hours for one side of the street. The sweeper can't sweep under a car, so stay ahead of it.
In heavy rain or snow the city calls sweeping off. Then nobody is in the way, and nobody gets a ticket for the cleaning sign. The top of the Jobs page says whether it's on. All the other rules still hold."""],
	["Tow trucks", """A car at a hydrant, in a bus stop, on a crosswalk, across a driveway or in the traffic lane is in somebody's way. Ticket it first, then send for a tow truck from the reader. If the ticket turns out to be wrong, the city pays for the tow, and that goes in your report."""],
]


var _with := ""                      # the car that the step in hand is about


func _init() -> void:
	lessons = LESSONS


func pt() -> ParkingTrade:
	return crew as ParkingTrade


func how() -> String:
	if not step.is_empty():
		match step.act[0]:
			"picture": return "Point at the car, hold {work}"
			"reader": return "{tablet}, then \"Reader\""
			"jobs": return "{tablet}, Jobs"
	return super()


func _place(c: Dictionary, part := "") -> Vector3:
	var at := pt().stands(c)
	var long: float = Vehicles.LENGTH[c.kind]
	# On the side of the sidewalk, or of the street for one in the second row.
	var s := float(c.face) * (-1.0 if c.get("out", false) else 1.0)
	match part:
		"tire": return at * Vector3(s * 0.98, 0.35, -long * 0.31)
		"glass": return at * Vector3(s * 0.55, 1.25, -long * (0.34 if c.kind == "van" else 0.17))
	return at * Vector3(s * 0.80, 0.85, long * 0.46)


## The post whose sign speaks for a car.
func _post(n: int) -> Vector3:
	var p: Array = pt().rules.posts[n].p
	return Vector3(p[0], float(p[1]) + 2.4, p[2])


func _make() -> void:
	var t := pt()
	var i: Dictionary = t.active.info
	if not i.has("cars"):
		return
	if t.edge().is_empty() or away(float(t.edge().len) / 2.0 + 40.0):
		_add("drive", false, ["drive"], "Drive to %s." % crew.spot(_job).name, "{map} shows the way. \"%s\" on the job page takes you straight there." % game.bikes.skip(), "", crew.spot(_job).at)
		return
	if t.active.kind in CurbDeal.CALLS:
		var c := t.car(i.of)
		if not i.get("moved", false):
			_one(c, "This is the one they called about.")
		if not c.get("sits", false) and i.tickets.has(c.id) and i.tickets[c.id].kind in CurbRules.TOWED:
			_add("tow", i.towed.has(c.id), ["reader"], "Send for a tow truck.", "A ticket doesn't move a car, and it's still in the way.")
			_add("gone", i.towed.get(c.id, "") == "gone", ["read_"], "Wait for the tow truck.", "It backs up to the car and takes it away.", "", _place(c))
		_report()
		return
	if t.active.kind == "clean" and i.off != "":
		_add("off", false, ["report"], "Sweeping is off today. File the report.", "Nobody is in the sweeper's way when there's no sweeper.")
		return
	if t.active.kind == "clean" and t.time() < t.opens():
		_add("hour", false, ["jobs"], "Wait until %s, when cleaning starts." % ParkingTrade.clock(t.opens()), "Until then they may park here.")
		return
	for n: int in i.bags:
		_add("bag%d" % n, n in i.reported, ["use"], "Report the sign with a bag over it.", "Nobody can be held to a sign that can't be read.", "One sign is covered: no tickets for what it says", _post(n))
	if t.active.kind == "marks" and i.round == 1:
		for c: Dictionary in _along(t._limited()):
			_add("mark" + c.id, i.marks.has(c.id), ["use"], "Mark this car's front tire.", "When you come back, the mark shows whether the car has moved.", "", _place(c, "tire"))
		_add("wait", false, ["jobs"], "Come back when the time is up.", "The sign allows them that long, to the minute.")
		return
	# The car in hand is finished first, and then the one that the last step was about, also when the way to its sign leads past
	# another one.
	var l := _along(t.present())
	for id: String in [_with, t.chosen]:
		var on := l.find_custom(func(c: Dictionary) -> bool: return c.id == id)
		if on > 0:
			l.push_front(l.pop_at(on))
	_with = ""
	for c: Dictionary in l:
		var n := _plan.size()
		_one(c, "")
		if _with == "" and _plan.slice(n).any(func(q: Dictionary) -> bool: return not q.done):
			_with = c.id
	_report()


## The nearest first, so that nobody runs up and down the block.
func _along(l: Array) -> Array:
	var a := game.player.global_position
	var out := l.duplicate()
	out.sort_custom(func(p: Dictionary, q: Dictionary) -> bool: return _place(p).distance_squared_to(a) < _place(q).distance_squared_to(a))
	return out


## Everything about one car, from its plate to its ticket.
func _one(c: Dictionary, first: String) -> void:
	var t := pt()
	var i: Dictionary = t.active.info
	if i.tickets.has(c.id):
		if not i.tickets[c.id].right:
			_add("back" + c.id, false, ["use"], "Take that ticket back.", "It's on a car that's in the right: %s." % i.tickets[c.id].why, "", _place(c, "glass"))
		return
	_add("read" + c.id, i.read.has(c.id), ["use"], "Read this car's plate.", first if first != "" else "The reader looks up what's been paid and when it was marked.", "", _place(c))
	if i.marks.has(c.id) and t.rules.limit_at(c, t.time()) > 0.0 and i.read.has(c.id):
		_add("tire" + c.id, i.marks[c.id].size() > 2 or t.time() - float(i.marks[c.id][0]) < t.rules.limit_at(c, t.time()), ["use"], "Look at the mark on its front tire.", "Marked %s ago. If the mark hasn't turned, the car has been here all along." % ParkingTrade.span(t.time() - float(i.marks[c.id][0])), "", _place(c, "tire"))
	if c.get("stolen", false):
		_add("police" + c.id, i.get("police", false), ["jobs"], "Tell the police where it is.", "The plate comes back stolen. No ticket and no tow truck: they'll want to look at it first.")
		return
	if c.get("sits", false):
		_add("inside" + c.id, i.looked.has(c.id), ["use"], "Look inside.", "The engine is running, so somebody must be with it." if not c.get("busy", false) else "The doors are open, so the driver can't be far.", "", _place(c, "glass"))
		_add("ask" + c.id, i.get("asked", false), ["use"], "Ask the driver to move.", "Most people do when you ask, and then it doesn't take a ticket.", "", _place(c, "glass"))
	if c.has("dead"):
		_add("meter" + c.id, c.id in i.get("meters", []), ["jobs"], "Report the broken meter.", "Nobody can pay at a dead meter, so there's no ticket for it either.")
	var w := t.wrongs(c).filter(func(q: String) -> bool: return q != "limit" or t._overstayed(c))
	if t.rules.zones(Vector2i(int(c.e), int(c.dir)), c.s).any(func(z: Dictionary) -> bool: return z.regs.any(func(n: float) -> bool: return t.rules.regs[int(n)].kind == "access")):
		_add("inside" + c.id, i.looked.has(c.id), ["use"], "Look inside for a placard.", "This space is for people with a placard. It hangs from the mirror.", "", _place(c, "glass"))
	if w.is_empty():
		if first != "":
			_add("fine" + c.id, i.clear, ["jobs"], "Tell dispatch it's parked legally.", "It's close, but it's clear of the hydrant or the driveway, so there's nothing to write.")
		return
	var post := t._post_of(c)
	if w[0] in CurbRules.SIGNED and post >= 0:
		_add("sign%d" % post, post in i.signs or i.pics.has(c.id) and post in i.pics[c.id].signs, ["use"], "Read the sign for this spot.", "The ticket is only as good as the sign.", "", _post(post))
	_add("pic" + c.id, i.pics.has(c.id), ["picture"], "Take a picture of the car.", "It's %s. If they contest it, the picture answers." % CurbRules.WRONGS[w[0]][1], "", _place(c))
	_add("print" + c.id, i.print.get("id", "") == c.id and i.print.get("kind", "") in w, ["reader"], "Print a ticket: %s." % CurbRules.WRONGS[w[0]][0].to_lower(), "Choose what's wrong on the reader. This one is %s." % CurbRules.WRONGS[w[0]][1])
	_add("put" + c.id, false, ["use"], "Put the ticket under the wiper.", "", "", _place(c, "glass"))
