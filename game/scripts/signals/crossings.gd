class_name Crossings
extends Node3D
## Where people cross a street in the middle of a block, as world.json has them under `midblock` (tools/world/midblock.mjs): at some
## there are only the crosswalk and its signs, at others two bars of amber lights flash when somebody has pressed the
## button (rapid flashing beacons: MUTCD, 11th Edition, Chapter 4L). A map without any has nothing here.
##
## Nothing here counts a flash: that is done where the lamps are drawn (rapid.gdshader). Five times a second it looks who
## waits and who is in the road, at the crossings near a player only. Drivers ask `Walk.wants`, people press with `press`.

const DRAW := Signals.DRAW
const REACH := 170.0                  # m: so far from a player somebody may be at a crossing
const PAUSE := 4.0                     # s: after somebody has crossed, nobody new sets out for it
const REST := 9.0                     # s: before somebody presses anew, the cars that waited get to go
const STAYS := 14.0                   # s: so long a driver waits for somebody who does not set out
## Out of a hundred drivers those who stop for somebody at the curb: for the signs alone, and while the lamps flash. The longer somebody
## has stood there the more of them do.
const SHARE := {"signs": 62, "dark": 30, "flash": 90}

## One crossing.
class Walk:
	var d: Dictionary
	var id := 0
	var at := Vector3.ZERO
	var right := Vector3.RIGHT       # across the street, to the right of its own meters
	var beacon := false
	var site: SignalSite             # the hybrid beacon there, which tells drivers and walkers what to do
	var left := 0.0                  # s for which it still flashes
	var fresh := 0                   # goes up whenever somebody new comes: every driver decides again
	var waits := 0                   # who stands at the curb and means to cross
	var over: Array[Vector2] = []    # who is in the road: how far to the right of the middle, and which way: 1, -1, or 0 for who knows
	var half := 1.8                  # half the width of the crosswalk
	var posts: Array[SolarPost] = [] # as long as it is drawn
	var ends: Array[CrossingEnds.End] = []       # the same posts for the signal technician, whether they are drawn or not
	var presses := 0                 # how often the lamps were set off
	var pressed := 0.0               # s since the last press
	var since := 0.0                 # s for which somebody has been waiting
	var quiet := 60.0                # s since somebody last waited or was in the road


	func _init(q: Dictionary) -> void:
		d = q
		id = int(q.id)
		at = Vector3(q.p[0], q.p[1], q.p[2])
		right = Vector3(-q.d[1], 0, q.d[0])
		beacon = q.has("lasts")
		half = float(q.w) / 2.0


	func flashing() -> bool:
		return left > 0.0


	## Whether any of its posts flashes for the drivers. One without power, or with another channel, does not.
	func shows() -> bool:
		return left > 0.0 if ends.is_empty() else ends.any(func(e: CrossingEnds.End) -> bool: return e.shows())


	## Whether the driver with this number, whose lane is `o` to the right of the middle, has to let somebody go: 0 no, 1 who
	## waits at the curb, stands on the island or comes from the other half of the street, 2 who is in the road before them.
	func wants(uid: int, o: float) -> int:
		var soon := false
		for q in over:
			var how := _in_way(q, o)
			if how == 2:
				return 2
			soon = soon or how == 1
		if site != null and site.cab.mode == Cabinet.NORMAL:
			# All else is up to its lights: see HybridDrivers. But nobody sets off before who is about to come from the island.
			return int(over.any(func(q: Vector2) -> bool: return _in_way(q, o) == 1 and absf(q.x) <= float(d.isle[1]) + 0.1))
		if soon:
			return 1
		if waits > 0 and hash(uid * 7919 + id * 131 + fresh) % 100 < int(SHARE["signs" if not beacon else ("flash" if shows() else "dark")] + maxf(0.0, since - 12.0) * 2.0):
			return 1
		return 0


	## In how many seconds the first of those in the road is before this lane: whoever is through by then need not brake.
	func soonest(o: float) -> float:
		var out := 99.0
		for q in over:
			if _in_way(q, o) > 0:
				out = minf(out, 0.0 if q.y == 0.0 else maxf(0.0, (o - q.x) * q.y - 1.9) / 1.6)
		return out


	## Whether somebody in the road is before this lane or on the way there: 2, or 1 while they are still on an island or beyond it, 0 for not.
	func _in_way(q: Vector2, o: float) -> int:
		if q.y == 0.0:
			return 2 if absf(q.x - o) < 4.5 else 0
		if (o - q.x) * q.y < -2.0:
			return 0                     # past it
		return 2 if not d.has("isle") or q.x * o > 0.0 and absf(q.x) > float(d.isle[1]) + 0.1 else 1


var list: Array[Walk] = []
var signals: Signals
var peds: Pedestrians
var feet: Array[Vector3] = []            # players who are on foot
var tell := Callable()                   # told (id, seconds) when one begins to flash here, or a player here has pressed where somebody else runs the streets: for the others
var led := false                         # somebody else's computer runs them
var bank: PhraseBank                     # who says what the posts say
var ends := CrossingEnds.new()
var _net: Dictionary
var _near: Array[Walk] = []
var _look := 0.0
var _beat := 0.0
var _voices := {}                        # id -> the player of what it says


func setup(net: Dictionary, s: Signals) -> void:
	signals = s
	_net = net
	for q: Dictionary in net.get("midblock", []):
		list.append(Walk.new(q))
		if q.has("signal"):
			list[-1].site = s.site(int(q.signal))
	add_child(ends)
	ends.setup(self)
	set_process(not list.is_empty())


## For the traffic, before it lays out its lanes: {edge * 2 + which way: [[where they stop, where the crosswalk begins, where it ends, Walk], …]}, in the street's own meters.
func lines() -> Dictionary:
	var out := {}
	for w in list:
		for dir in 2:
			var g := 1.0 if dir == 0 else -1.0
			var s: float = w.d.s
			var stop := s - g * (w.half + 1.3)
			for l: Dictionary in w.d.lines:
				if int(l.dir) == dir:
					stop = float(l.s) - g * 0.3
			var k := int(w.d.e) * 2 + dir
			if not out.has(k):
				out[k] = []
			out[k].append([stop, s - g * w.half, s + g * w.half, w])
	return out


func _process(delta: float) -> void:
	_look -= delta
	if _look <= 0.0:
		_look = 0.5
		refresh()
	for w in _near:
		w.quiet += delta
		w.since = w.since + delta if w.waits > 0 else 0.0
		if w.left > 0.0:
			w.pressed += delta
			w.left = maxf(0.0, w.left - delta)
			if w.left == 0.0:
				show_walk(w)
		for e in w.ends:
			if e.solo > 0.0:
				e.solo = maxf(0.0, e.solo - delta)
				if e.solo == 0.0:
					show_walk(w)
	_beat -= delta
	if _beat <= 0.0:
		_beat = 0.2
		watch()


## Which crossings anybody is near, and what is drawn of them.
func refresh() -> void:
	_near.clear()
	var pl := GameState.player
	for w in list:
		if signals.foci.gap(w.at, signals.focus) < REACH * 2.0:
			_near.append(w)
		elif w.left > 0.0:
			w.left = 0.0
			show_walk(w)
		if not w.beacon:
			continue
		var far := Vector2(w.at.x - signals.focus.x, w.at.z - signals.focus.z).length()
		if far > DRAW + 120.0 and not w.posts.is_empty():
			for e in w.ends:
				ends.away(e)
			for p in w.posts:
				p.queue_free()
			w.posts.clear()
		elif far <= DRAW:
			draw(w)
		if pl and not w.posts.is_empty():
			for e in w.ends:
				ends.near(e, pl.global_position.distance_squared_to(e.at) < CrossingEnds.NEAR * CrossingEnds.NEAR)


## Who waits and who is in the road.
func watch() -> void:
	for w in _near:
		for e in w.ends:
			# A button that is down all the time starts them over and over.
			if e.held_down() and e.alive():
				_set_off(w, e, float(w.d.lasts))
			if e.post and (e.post.box or e.post.testing()):
				e.post.show_(signals.clock)
		var had := w.waits + w.over.size()
		w.waits = 0
		w.over.clear()
		if peds:
			for p in peds.list:
				if p.post != w:
					continue
				if p.stage == 1:
					if not w.beacon or p.pressed >= 0.0:
						w.waits += 1
				elif p.stage == 2:
					var x := (p.node.position - w.at).dot(w.right)
					w.over.append(Vector2(x, signf((p.pts[p.cross + 1] - p.pts[p.cross]).dot(w.right))))
		for f in feet:
			var v := f - w.at
			if absf(v.y) > 2.5 or v.length_squared() > 900.0:
				continue
			var x := v.dot(w.right)
			var s := absf(v.dot(w.right.cross(Vector3.UP)))
			if x > -float(w.d.hl) and x < float(w.d.hr) and s < w.half + 0.6:
				w.over.append(Vector2(x, 0.0))
			elif s < w.half + 0.8 and x > -float(w.d.hl) - 1.6 and x < float(w.d.hr) + 1.6 and (not w.beacon or w.left > 0.0):
				# Where there is a button, who only passes by does not stop the traffic.
				w.waits += 1
		if w.waits + w.over.size() > 0:
			w.quiet = 0.0
		if had == 0 and w.waits + w.over.size() > 0:
			w.fresh += 1


## Somebody at `from` presses the button there: every lamp of the crossing starts at once, and starts its time over when it flashes
## already. That is, where the button and the post are good, and for the posts that hear it.
func press(w: Walk, from := Vector3.INF) -> void:
	if not w.beacon:
		return
	var e := CrossingEnds.nearest(w, from if from.is_finite() else w.at)
	if e and from.is_finite():
		if not e.good("button") or not e.alive():
			return
		e.last = signals.clock
	var which := e.k if e and from.is_finite() else -1
	if tell.is_valid():
		tell.call(w.id, float(w.d.lasts), which)
	if not led:                      # else it comes back from who runs the street
		begin(w, float(w.d.lasts), which)


## `which`: the post where it was pressed, or -1.
func begin(w: Walk, time: float, which := -1) -> void:
	w.pressed = 0.0
	w.presses += 1
	_set_off(w, w.ends[which] if which >= 0 and which < w.ends.size() else null, time)
	if signals.focus.distance_squared_to(w.at) < 1600.0:
		_speak(w)


## All that are on the channel of this post, or on the one that they should be on.
func _set_off(w: Walk, e: CrossingEnds.End, time: float) -> void:
	var was := w.shows()
	if e == null or not e.state.has("link"):
		w.left = time
	else:
		for q in w.ends:
			if q.channel() == e.channel() and q.alive():
				q.solo = time
	if not was or not w.ends.is_empty() and w.ends.any(func(q: CrossingEnds.End) -> bool: return q.post and q.shows() != q.post.wanted):
		show_walk(w)


func show_walk(w: Walk) -> void:
	for i in w.posts.size():
		w.posts[i].wanted = w.left > 0.0 if w.ends.is_empty() else w.ends[i].shows()
		w.posts[i].show_(signals.clock)


## It says that the lamps flash, twice, to who can't see them (4L.03).
func _speak(w: Walk) -> void:
	if w.posts.is_empty() or not w.shows() or bank == null or not bank.phrases.has("crossing"):
		return
	var words: String = bank.phrases.crossing.lights
	var voice: String = bank.phrases.crossing.voice
	var a: AudioStreamPlayer3D = _voices.get(w.id)
	if a == null:
		bank.prepare(voice, [words])
		var once := bank.line(voice, [words])
		if once.is_empty():
			return
		var twice := [once[0], once[0]]
		var all := AudioStreamPlaylist.new()
		all.loop = false
		all.shuffle = false
		all.fade_time = 0.0
		all.stream_count = twice.size()
		for i in twice.size():
			all.set_list_stream(i, twice[i])
		a = AudioStreamPlayer3D.new()
		a.stream = all
		a.unit_size = 2.2
		a.max_distance = 14.0
		add_child(a)
		_voices[w.id] = a
	# From the post that is nearest to who listens.
	var best: SolarPost = null
	for p in w.posts:
		if p.flashing and (best == null or p.position.distance_squared_to(signals.focus) < best.position.distance_squared_to(signals.focus)):
			best = p
	if best == null:
		return
	a.position = best.position + Vector3(0, 1.1, 0)
	a.volume_db = lerpf(0.0, -5.0, GameState.night)
	a.play()


# ---------------------------------------------------------------- what is drawn

## The paint of the posts: by the part of the city, the same at both ends of a crossing.
static func finish(w: Walk, edge: Dictionary) -> String:
	if edge.get("d", "") in ["downtown", "mill"]:
		return "paint_black"
	return ["galv", "galv", "paint_black", "paint_bronze"][hash("crossing %d %s" % [w.id, w.d.street]) % 4]


## Draws one, if it isn't there yet.
func draw(w: Walk) -> void:
	if w.beacon and w.posts.is_empty():
		_put_up(w)


func _put_up(w: Walk) -> void:
	var paint := finish(w, _net.edges[int(w.d.e)])
	for q: Dictionary in w.d.posts:
		var post := SolarPost.new()
		var f := Vector3(q.faces[0][0], 0, q.faces[0][1])
		post.transform = Transform3D(Basis.looking_at(f, Vector3.UP), Vector3(q.p[0], q.p[1], q.p[2]))
		add_child(post)
		post.setup({"heads": [], "south": post.basis.inverse() * Vector3(0, 0, 1), "bar": float(q.bar), "both": q.faces.size() > 1, "top": float(q.top), "finish": paint, "rapid": SolarKit.rapid(), "auto": "BY THE BUTTON"})
		w.posts.append(post)
		if q.has("button"):
			_button(post, q.button, w, paint)
	for e in w.ends:
		ends.up(e, w.posts[e.k])
	show_walk(w)


func _button(post: SolarPost, b: Dictionary, w: Walk, paint: String) -> void:
	var out := (post.basis.inverse() * Vector3(b.f[0], 0, b.f[1])).normalized()
	var kind := {"kind": "large" if paint == "galv" else "drop", "colour": "yellow" if paint == "galv" else "black", "touchless": false, "up": float(b.up), "sign": "R10-25"}
	var on := Node3D.new()
	on.name = "Button"
	post.add_child(on)
	ButtonArt.hang(on, kind, true, out, SolarKit.POLE, 0.25)
	var u := Usable.make(post, Vector3(0, kind.up, 0) + out * (SolarKit.POLE + 0.03), Vector3(0.16, 0.26, 0.12), func() -> String:
		return ("Push button for the warning lights" if post.item("button").in else "Empty button bracket") + (", flashing" if post.flashing else ""), func() -> void:
		press(w, post.position)
		_click(post.global_position + Vector3(0, kind.up, 0)), func() -> String: return "Press" if post.item("button").in else "")
	u.basis = Basis.looking_at(-out, Vector3.UP)
	u.reach = 1.9
	u.hold = 1.0
	u.part = SolarPost.NAMES.button
	# The technician can change it, as the rest of the post: SolarBox is there while somebody is near.
	u.second_hint = func() -> String: return post.box._part_hint("button") if post.box and post.box.mine() else ""
	u.second = func() -> void:
		if post.box and post.box.mine():
			post.box._swap("button")
	post.set_meta("button", u)


func _click(at: Vector3) -> void:
	var a := AudioStreamPlayer3D.new()
	a.stream = Sounds.small("click")
	a.unit_size = 4.0
	a.finished.connect(a.queue_free)
	add_child(a)
	a.global_position = at
	a.play()


## The crossing nearest to a place, or null.
func nearest(p: Vector3) -> Walk:
	var best: Walk = null
	for w in list:
		if best == null or w.at.distance_squared_to(p) < best.at.distance_squared_to(p):
			best = w
	return best
