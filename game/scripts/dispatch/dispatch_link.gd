class_name DispatchLink
extends Node
## The dispatch floor and the other players. It runs in everybody's game, whatever their trade: a dispatcher's
## copy keeps the board and hands jobs to the others, and a technician's copy puts those jobs on their list,
## says how they are getting on, and can ask dispatch for another trade.
##
## Everything goes through Party as "desk" messages: [verb, ...]. The first dispatcher keeps the board. A second
## one sees the same board, and what they do is sent to the first and done there.

const DOOR := 60.0                  # metres from the job at which somebody is there
const HELP := 25.0                  # and from another crew they were sent to help
const STAY := 20.0                  # seconds beside them until that counts as done

var t: DispatchTrade
var given := {}                     # number of a call -> what dispatch has given me: {uid, job, at, title, place, state, active, near}
var shown := {}                     # the board as it was last sent: {calls: [[n, title, place, state, units]]}
var _sent := 0
var _poll := 0.0
var _say := 0.0


func _init(trade: DispatchTrade) -> void:
	t = trade


func _ready() -> void:
	name = "Link"
	t.board.sent.connect(_give)
	t.board.released.connect(func(c: Dictionary, u: DispatchBoard.Unit) -> void:
		if u.player:
			Party._tell(u.player, "desk", ["off", c.n]))
	t.board.closed.connect(func(c: Dictionary, _why: String) -> void:
		if c.asker and not c.sent:
			Party._tell(c.asker, "desk", ["word", "Dispatch doesn't have anybody to send right now."]))
	for w: Node in [t.game.jobs] + t.game.crews.values():
		if w != t:
			w.connect("finished", _finished)


# ---------------------------------------------------------------- who is who

## The player who keeps the board, or 0 when nobody dispatches.
static func desk() -> int:
	return Party.first("dispatch") if Party.ready_() else 0


## Another dispatcher keeps the board that is on my screen.
func follows() -> bool:
	return t.mine() and desk() not in [0, Party.me()]


## Hands an action to the one who keeps the board. False when that is me.
func passed(verb: String, n: int, args := []) -> bool:
	if not follows():
		return false
	Party._tell(desk(), "desk", ["do", verb, n, args])
	return true


# ---------------------------------------------------------------- what comes in

func heard(from: int, d: Array) -> void:
	if not Party.who.has(from) or d.is_empty():
		return
	var by_desk: bool = Party.who[from].trade == "dispatch"
	match str(d[0]):
		"board":
			if by_desk and from == desk():
				shown = d[1]
				var whole: Variant = Party._unpack(d[2], 1 << 22) if follows() and d.size() > 2 else null
				if Fit.board(whole):
					t.board.unpack(whole, Party._unwrap)
					t.log_ = shown.log
					if t.chosen not in t.board.calls:
						t.chosen = {}
					t.changed.emit()
		"job":
			if by_desk:
				_take_in(d)
		"off":
			if by_desk:
				_drop(int(d[1]))
		"word": GameState.toast.emit(str(d[1]).left(120), "info")
		"do":
			if by_desk and t.manning() and desk() == Party.me():
				_do(str(d[1]), int(d[2]), d[3])
		"at":
			if t.manning():
				_heard_at(from, int(d[1]), str(d[2]))
		"ask":
			var kind := Incidents.unit_of(str(d[1]))
			if t.manning() and kind != "":
				t.asked(Party._name(from), kind, d[3], str(d[2]).left(80), from)


## Another dispatcher has clicked something.
func _do(verb: String, n: int, a: Array) -> void:
	if verb == "recall":
		var u := t.board.unit(str(a[0]))
		if u:
			t.recall(u)
		return
	var c := t.board.find(n)
	if c.is_empty():
		return
	var mine := t.chosen
	match verb:
		"answer": t.answer(c)
		"ask": t.ask(c, str(a[0]))
		"join":
			var to := t.board.find(int(a[0]))
			if not to.is_empty():
				t.join(c, to)
		"hang_up": t.hang_up(c)
		"send": t.send(c, str(a[0]), a[1].map(t.board.unit).filter(func(u: Variant) -> bool: return u != null), int(a[2]))
	# What this dispatcher has open stays open.
	t.chosen = mine if mine in t.board.calls else {}
	t.changed.emit()


# ---------------------------------------------------------------- the dispatcher's side

func _process(delta: float) -> void:
	_poll -= delta
	if _poll > 0.0:
		return
	var dt := 0.25 - _poll
	_poll = 0.25
	if not given.is_empty():
		_watch(dt)
	if not t.manning() or follows():
		return
	_people()
	if not Party.ready_():
		return
	_say -= dt
	var now := t.board.pack(Party._wrap)
	# The clocks run by themselves on the other side, so they do not count as news.
	var h := hash([now.calls.map(func(c: Dictionary) -> Array: return [c.n, c.state, c.said.size(), c.units, c.more, c.step]), now.units.map(func(u: Array) -> Array: return [u[0], u[5], u[8]]), t.log_.size()])
	if h == _sent and _say > 0.0:
		return
	_sent = h
	_say = 4.0
	shown = summary()
	var whole := Party._pack(now)
	for id: int in Party.who:
		if id != Party.me():
			Party._tell(id, "desk", ["board", shown, whole] if Party.who[id].trade == "dispatch" else ["board", shown])


## The list as everybody may see it.
func summary() -> Dictionary:
	return {"log": t.log_, "calls": t.board.calls.filter(func(c: Dictionary) -> bool: return c.state != "ringing").map(func(c: Dictionary) -> Array:
		return [c.n, Incidents.title(c.type) if c.type not in ["", "assist"] else c.title if c.type != "" else "New call", c.place.trim_suffix("."), Incidents.PRIORITY.get(c.prio, ""), c.units.map(func(u: DispatchBoard.Unit) -> String: return u.name)])}


## The other players are units like any other, under their own names.
func _people() -> void:
	var b := t.board
	var here := {}
	if Party.ready_():
		for id: int in Party.who:
			var kind := Incidents.unit_of(Party.who[id].trade)
			if id != Party.me() and kind != "":
				here[id] = kind
	for u in b.units.duplicate():
		if u.player and here.get(u.player, "") != u.kind:
			b.refuse(u)
			b.units.erase(u)
			t.changed.emit()
	for id: int in here:
		var l := b.units.filter(func(q: DispatchBoard.Unit) -> bool: return q.player == id)
		var u: DispatchBoard.Unit = l[0] if not l.is_empty() else null
		if u == null:
			u = b.add_unit(Party._name(id), here[id], "", Vector3.ZERO)
			u.player = id
			t.changed.emit()
		if Party.mates.has(id) and is_instance_valid(Party.mates[id]):
			u.at = Party.mates[id].place()
		u.busy = Party.doing.get(id, ["", ""])[0] != ""


func _give(c: Dictionary, who: Array) -> void:
	for u: DispatchBoard.Unit in who:
		if u.player:
			var j: Dictionary = c.jobs.get(u.kind, {})
			var what: String = j.get("title", c.title if c.type == "assist" else Incidents.title(c.type))
			Party._tell(u.player, "desk", ["job", c.n, Party._wrap(j), what, c.place.trim_suffix("."), c.at, c.prio])
	if c.asker:
		Party._tell(c.asker, "desk", ["word", "Dispatch: %s on the way to you." % (who[0].name + (" is" if who.size() == 1 else " and others are"))])


func _heard_at(from: int, n: int, state: String) -> void:
	for u in t.board.units:
		if u.player != from or u.call.get("n", 0) != n:
			continue
		match state:
			"going": u.state = "going"
			"there":
				if u.state != "there":
					t.board.arrive(u)
			"done":
				if u.state != "there":
					t.board.arrive(u)
				u.done = true
			"no": t.board.refuse(u)
		t.changed.emit()
		return


# ---------------------------------------------------------------- the technician's side

func _take_in(d: Array) -> void:
	var j: Dictionary = Party._unwrap(d[2])
	var n := int(d[1])
	if not j.is_empty() and not Fit.job(j, t.game.trade, t.game) or given.size() > 40:
		return
	_forget(n)
	var g := {"job": j, "title": str(d[3]), "place": str(d[4]), "at": d[5], "state": "told", "active": false, "near": 0.0}
	given[n] = g
	if j.is_empty():
		# No job of ours in it: somebody wants us there. It goes on the map.
		t.game.asked_at = g.at
	else:
		j.uid = Dice.city.randi()
		j.desk = n
		t.game.work.open.push_front(j)
		t.game.work.changed.emit()
	GameState.toast.emit("Dispatch has a job for you: %s, %s.%s" % [g.title.to_lower(), g.place, " It's an emergency." if int(d[6]) == 1 else ""], "warn" if int(d[6]) == 1 else "info")


## Dispatch no longer needs me there, or the call is closed. A job already in hand is finished all the same.
func _drop(n: int) -> void:
	if not given.has(n):
		return
	var g: Dictionary = given[n]
	given.erase(n)
	var j: Dictionary = g.job
	if j.is_empty():
		if t.game.asked_at == g.at:
			t.game.asked_at = Vector3.INF
	elif not g.active:
		t.game.work.open.erase(j)
		t.game.work.changed.emit()
	if g.state != "done":
		GameState.toast.emit("Dispatch called you off: %s." % g.title.to_lower(), "info")


## Another player has taken a call off the list. If it is one of these it is theirs now, and is not put back.
func taken(uid: int) -> void:
	for n: int in given.keys():
		var g: Dictionary = given[n]
		if not g.active and g.state != "done" and g.job.get("uid", 0) == uid:
			given.erase(n)
			_tell(n, "no")


## The same call once more: the job that came with it the last time goes.
func _forget(n: int) -> void:
	if given.has(n) and not given[n].active and not given[n].job.is_empty():
		var j: Dictionary = given[n].job
		for i in range(t.game.work.open.size() - 1, -1, -1):
			if is_same(t.game.work.open[i], j):
				t.game.work.open.remove_at(i)


func _watch(dt: float) -> void:
	var me := t.game.where()
	for n: int in given.keys():
		var g: Dictionary = given[n]
		var j: Dictionary = g.job
		var was: String = g.state
		if g.state == "done":
			continue
		if j.is_empty():
			var near := Vector2(me.x - g.at.x, me.z - g.at.z).length() < HELP
			g.near = g.near + dt if near else 0.0
			g.state = "done" if g.near > STAY else ("there" if near or was == "there" else "going")
		elif is_same(t.game.work.active, j):
			g.active = true
			var at: Vector3 = t.game.spot(j).at
			g.state = "there" if was == "there" or Vector2(me.x - at.x, me.z - at.z).length() < DOOR else "going"
		elif g.active:
			# It was in hand and is not any more, and no report came of it.
			g.state = "no"
		elif not t.game.work.open.any(func(o: Dictionary) -> bool: return is_same(o, j)):
			t.game.work.open.push_front(j)      # the list was cleared, and this one is only mine
		if g.state != was:
			_tell(n, g.state)
			if g.state == "no":
				given.erase(n)


func _finished(_r: Dictionary) -> void:
	for n: int in given:
		var g: Dictionary = given[n]
		if g.active and g.state != "done":
			g.state = "done"
			_tell(n, "done")


func _tell(n: int, state: String) -> void:
	Party._tell(desk(), "desk", ["at", n, state])


## Rows for the phone: every other trade dispatch can be asked for, when another player is at the desk.
func people() -> Array:
	if t.mine() or desk() in [0, Party.me()]:
		return []
	var out := []
	for k: String in Incidents.UNITS:
		var trade := Incidents.trade_of(k)
		if trade != "" and trade != t.game.trade and Maps.offers(trade):
			out.append(["Dispatch: %s" % Incidents.agency_of(k).to_lower(), "Ask for %s where you are" % Incidents.UNITS[k][1], ask_for.bind(trade)])
	return out


func ask_for(trade: String) -> void:
	var g := t.game
	var j: Dictionary = g.work.active
	var at := g.where()
	var place := ""
	if not j.is_empty() and g.spot(j).at.distance_to(at) < 250.0:
		place = g.spot(j).name
	if place == "":
		var s: SignalSite = null
		for q in g.signals.corners:
			if s == null or q.at.distance_squared_to(at) < s.at.distance_squared_to(at):
				s = q
		place = "near " + str(s.d.name) if s else "on the street"
	Party._tell(desk(), "desk", ["ask", trade, place, at])
	GameState.toast.emit("You asked dispatch for %s." % Incidents.UNITS[Incidents.unit_of(trade)][1], "info")
