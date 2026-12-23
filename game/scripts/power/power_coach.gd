class_name PowerCoach
extends CrewCoach
## The walk-through of the power company's jobs: the acts of the job in order, with the drive, the cones, the
## parts and the bucket put in where they are needed.


func _init() -> void:
	lessons = PowerKit.LESSONS
	tells = PowerKit.TELLS


func _make() -> void:
	var t: PowerTrade = crew
	var tr := game.truck
	var pl := game.player
	var a := t.next()
	for q: Dictionary in t.acts():
		if t.did_act(q.id) and q.has("know"):
			_add("k_" + q.id, true, ["read"], q.do, "", q.know)
	if a.is_empty():
		if not pl.perch.is_empty():
			_come_down()
		elif tr.cones and not t.did_act("packed"):
			_add("cones_in", false, ["cones", "At the back of the truck, {use}"], "Pick up the cones.", "", "", tr._rear)
		_report()
		return
	var at: Vector3 = crew.spot(_job).at
	if a.tool == "call":
		_add(a.id, false, ["phone", "{tablet}, then \"%s\"" % a.hint], a.do, a.get("why", ""))
		return
	if t.far(_job) > (60.0 if t.things.has(a.on) and t.things[a.on].info.high else 120.0):
		_add("drive_" + a.on, false, ["drive"], "Drive to %s." % (a.get("place", crew.spot(_job).name)), "{map} shows the way. \"Skip the drive\" on the job page takes you straight there.", "", at)
		return
	if a.on == "locker":
		if not pl.perch.is_empty():
			_come_down()
			return
		_add(a.id, false, ["use"], a.do, a.get("why", ""), "", _locker())
		return
	if not t.things.has(a.on):
		_add("look", false, ["wait", "Wait a moment"], "Look around.")
		return
	var u: Usable = t.things[a.on]
	var high: bool = u.info.high and a.tool != "look"
	if a.get("part", "") != "" and not Kit.has(a.part):
		if not pl.perch.is_empty():
			_come_down("The part is in the truck's bins.")
			return
		_fetch(a.part)
		return
	if a.has("bring") and not Kit.has(a.bring) and pl.perch.is_empty() and a.tool != "look":
		_fetch(a.bring)
		return
	if tr.moving():
		_add("up_" + a.on, false, ["wait", "On its way"], "Take the bucket up to it.", "", "", u)
		return
	if high:
		if not tr.can_reach(u.global_position):
			_add("park", false, ["park", "{tablet}, then \"Move the truck there\", or drive it"], "Bring the truck to within 13 meters of it.", "The boom doesn't reach any farther than that.", "", u)
			return
		if not tr.cones:
			if not pl.perch.is_empty():
				_come_down()
				return
			_add("cones", false, ["cones", "At the back of the truck, {use}"], "Set out the cones.", "They are at the back of the truck. Working over traffic without cones is how people get hurt, and it costs you points.", "", tr._rear)
			return
		if not t._close(u, "stick" if a.tool == "stick" else "hands"):
			_add("up_" + a.on, false, ["bucket", "Point at it, {use}"], "Take the bucket up to it.", "Or work the levers yourself: {forward} {left} {back} {right}, and {jump} and {crouch} for up and down.", "", u)
			return
	elif not pl.perch.is_empty() and a.tool != "look":
		_come_down()
		return
	_add(a.id, false, {"look": ["use"], "hands": ["use"], "hold": ["hold"], "stick": ["second"], "meter": ["meter"]}[a.tool], a.do, a.get("why", ""), "", u)


func _come_down(why := "") -> void:
	_add("down", false, ["down", "{down}"], "Come down.", why)


func _locker() -> Vector3:
	var p := game.player.global_position
	var l: Array[Usable] = (crew as PowerTrade).lockers
	return l[0].global_position if l[0].global_position.distance_to(p) < l[1].global_position.distance_to(p) else l[1].global_position
