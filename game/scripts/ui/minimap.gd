class_name Minimap
extends PanelContainer
## Where they are, in words, at all times; and on the way to a job a small map under it: the streets around, the way there as
## a line, and the next turn in words.
## Hud finds room for it. The streets are one mesh that is only made again a few blocks on, and the way is looked for on
## another thread, so that a frame costs no more than turning the picture.

const SMALL := Vector2(200, 160)
const LARGE := Vector2(290, 230)
const SCALE := 0.36                 # pixels to a metre
const AROUND := 850.0               # metres of streets in the mesh
const MOVED := 350.0                # before it is made again
const SHOWN := 600.0                # metres of the way ahead that are drawn
const THERE := 60.0                 # metres from the job at which they have arrived
const AGAIN := 400.0                # and farther than this from it they are on the way once more
const LOST := 40.0                  # metres off the way at which another is looked for, after
const PATIENCE := 1.5               # seconds,
const APART := 3.0                  # and no more often than this
const FAR_JOBS := ["bus", "snow", "sweep", "sanitation"]     # a job that leads away from where it began
const NONE := ["dispatch", "metro"]                       # no vehicle on the streets
const WIDE := {"major": 17.0, "main": 17.0, "minor": 13.0, "collector": 12.0, "core": 12.0}
const STREET := Color(0.50, 0.53, 0.58)
const BIG_STREET := Color(0.66, 0.69, 0.74)
const LINE := Color(0.10, 0.45, 0.95)

var game: Game
var way: Wayfinder.Way               # the one that is shown
var at := 0.0                        # how far along it they are
var goal := {}                       # {name, at, key}
var here: Whereabouts
var place := UI.label("", 18, UI.DARK.TEXT)
var words := UI.label("", 18, UI.DARK.TEXT)
var face := Control.new()
var fits := 2                        # what there is room for: 2 as it is set, 1 the small one, 0 only the words, -1 only where they are, -2 nothing
var wanted := false                 # it would show if there is room
var routed := false                 # with the way to somewhere
var _city := Node2D.new()            # everything that turns, in metres
var _streets := Node2D.new()
var _line := Node2D.new()
var _me := Node2D.new()
var _pin := Node2D.new()
var _spot := Node2D.new()            # where the walk-through's step is, when that isn't the pin's place
var _mesh := []                      # [points, indices, colours] of the streets
var _route := []                     # and of the way
var _middle := Vector2.INF           # where the streets are drawn around
var _net: TransitNet                 # made once, by the first search
var _tasks: Array[int] = []
var _busy := false                   # a way is being looked for
var _drawing := false                # and the streets are being made
var _asked := 0                      # which search counts
var _piece := 0
var _most := 0.0                     # how far along they have been
var _off := 0.0
var _since := 0.0
var _done := {}                      # the place they have arrived at
var _bus_legs := []


func _ready() -> void:
	here = Whereabouts.new(game)
	add_theme_stylebox_override("panel", UI.box(Color(UI.DARK.SURFACE, 0.90), 8, 8, UI.DARK.LINE, 1))
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(v)
	place.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(place)
	face.clip_contents = true
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	face.draw.connect(func() -> void: face.draw_rect(Rect2(Vector2.ZERO, face.size), Color(0.10, 0.12, 0.14)))
	v.add_child(face)
	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(words)
	face.add_child(_city)
	_city.add_child(_streets)
	_city.add_child(_line)
	face.add_child(_spot)
	face.add_child(_pin)
	face.add_child(_me)
	_streets.draw.connect(_paint.bind(_streets, "_mesh"))
	_line.draw.connect(_paint.bind(_line, "_route"))
	_me.draw.connect(_draw_me)
	_pin.draw.connect(_draw_pin)
	_spot.draw.connect(func() -> void:
		_spot.draw_circle(Vector2.ZERO, 8.0, Color(0.04, 0.05, 0.06), true, -1.0, true)
		_spot.draw_circle(Vector2.ZERO, 6.0, UI.DARK.ACCENT, true, -1.0, true))
	visible = false
	set_process(false)


func _exit_tree() -> void:
	for id in _tasks:
		WorkerThreadPool.wait_for_task_completion(id)
	_tasks.clear()


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.is_action("minimap") and game.started and not game.windows.busy() and game.player.close_up == null:
		turn(not GameState.minimap)
		get_viewport().set_input_as_handled()


func turn(on: bool) -> void:
	GameState.minimap = on
	GameState.save_settings()
	game.hud._t = 0.0
	if not on:
		GameState.toast.emit(Keys.fill("The small map is off. {minimap} brings it back."), "info")


# ---------------------------------------------------------------- where to

## Where they are to go, or {}.
func _wanted() -> Dictionary:
	if game.trade in NONE:
		return {}
	if game.roaming:
		return game.roam.goal
	var j: Dictionary = game.work.active
	if j.is_empty():
		return {}
	var s := game.spot(j)
	return s if s.name != "" and s.at != Vector3.ZERO else {}


## A few times a second: whether it shows, how far they have come and what is said.
func tick(seconds: float) -> void:
	_reap()
	var to := _wanted() if GameState.minimap else {}
	var pl := game.player
	var feet := game.where() if pl.bike == null else pl.bike.global_position
	var me := Vector2(feet.x, feet.z)
	var out: bool = game.trade != "dispatch" and not game.main.metro.under
	if out:
		here.tick(feet, seconds)
	else:
		here.text = ""
	if place.text != here.text:
		place.text = here.text
	wanted = GameState.minimap and out and pl.close_up == null and pl.perch.is_empty() and here.text != ""
	if to.is_empty():
		_forget()
		_show(wanted and fits > -2)
		return
	var there := Vector2(to.at.x, to.at.z)
	var straight := me.distance_to(there)
	if goal.is_empty() or (goal.spot as Vector2).distance_to(there) > 5.0:
		_forget()
		goal = {"spot": there, "name": to.name}
	var left := way.to - at if way else INF
	if straight < THERE or left < 25.0 and straight < 150.0 and _off < LOST:
		_done = {"spot": there}
		if game.roaming:
			game.roam.arrived()
	elif not _done.is_empty() and ((_done.spot as Vector2).distance_to(there) > 5.0 or straight > AGAIN and game.trade not in FAR_JOBS):
		_done = {}
	routed = _done.is_empty() and wanted
	_show(wanted and fits > -2)
	set_process(visible and routed)
	if not routed:
		return
	_since += seconds
	if _bus():
		_follow(me, seconds)
	elif way == null:
		if not _busy and _since > APART:
			_seek(me, there)
	else:
		_follow(me, seconds)
		if (_off > PATIENCE or at < _most - 60.0) and _since > APART and not _busy:
			_seek(me, there)
	if _middle.distance_to(me) > MOVED and not _drawing:
		_drawing = true
		_tasks.append(WorkerThreadPool.add_task(_make_streets.bind(game.main.world.net, me)))
	var text := "Finding the way..." if _busy else "%s, %s away" % [goal.name, Hud.distance(straight)]
	if way:
		text = say()
		_trim()
	if text != words.text:
		words.text = text


func _show(yes: bool) -> void:
	if visible != yes:
		visible = yes
		if yes and routed:
			_process(0.0)


func _forget() -> void:
	goal = {}
	routed = false
	set_process(false)
	way = null
	_done = {}
	_bus_legs = []
	_asked += 1                      # what is still being looked for is not wanted any more
	_since = APART
	_off = 0.0


## What to do next.
func say() -> String:
	if not _bus_legs.is_empty() and not game.bus.next_stop().is_empty():
		var q: Array = game.bus.next_turn()
		return Wayfinder.say([] if q.is_empty() else [q[2], q[0].left(1), q[1]], game.bus.to_stop(), "")
	if way.behind:
		return "Turn around when you can"
	return Wayfinder.say(Wayfinder.next(way, at), maxf(0.0, way.to - at), way.last)


## The bus knows its own way, and says so beside the wheel: this is the same one. True when there is one.
func _bus() -> bool:
	if game.trade != "bus" or game.bus.net == null or game.bus.path.is_empty() or game.player.truck == null or game.bus.phase() in ["", "lay", "done"]:
		_bus_legs = []
		return false
	if _bus_legs != game.bus.path:
		_bus_legs = game.bus.path.duplicate()
		_take(Wayfinder.along(game.bus.net, _bus_legs))
	return true


# ---------------------------------------------------------------- the way

## What of theirs goes along the street.
func _body() -> Node3D:
	var pl := game.player
	return pl.truck if pl.truck else pl.bike if pl.bike else pl


func _seek(me: Vector2, there: Vector2) -> void:
	_busy = true
	_since = 0.0
	_asked += 1
	var f := -_body().global_basis.z
	# A bus that isn't on its way yet: the corners it can't get round and the closed street count from the start.
	var long: bool = game.trade == "bus" and game.player.truck != null and game.bus.net != null
	var shut := {TransitNet.key(game.bus.active.shut): true} if long and game.bus.active.has("shut") else {}
	_tasks.append(WorkerThreadPool.add_task(_search.bind(game.main.world.net, me, Vector2(f.x, f.z), there, _asked, game.bus.net if long else null, shut)))


## On another thread.
func _search(world: Dictionary, me: Vector2, facing: Vector2, there: Vector2, nr: int, own: TransitNet, shut: Dictionary) -> void:
	if _net == null and own == null:
		_net = Wayfinder.table(world)
	_found.call_deferred(Wayfinder.find(own if own else _net, me, facing, there, shut), nr)


func _found(w: Wayfinder.Way, nr: int) -> void:
	_busy = false                    # one at a time: they share the table of the streets
	if nr != _asked:
		return
	_bus_legs = []
	_take(w)
	game.hud._t = 0.0


func _take(w: Wayfinder.Way) -> void:
	way = w
	at = w.from if w else 0.0
	_most = at
	_piece = 0
	_off = 0.0


func _follow(me: Vector2, seconds: float) -> void:
	var q := Wayfinder._on(way, me, _piece - 2, 40)
	at = q[0]
	_piece = q[2]
	_most = maxf(_most, at)
	if way.behind:
		# Once they face along it they have turned around.
		var f := -_body().global_basis.z
		way.behind = Vector2(f.x, f.z).dot(way.pts[mini(_piece + 1, way.pts.size() - 1)] - way.pts[_piece]) < 0.0
	_off = _off + seconds if q[1] > maxf(LOST, way.off + 25.0) else 0.0


func _reap() -> void:
	for i in range(_tasks.size() - 1, -1, -1):
		if WorkerThreadPool.is_task_completed(_tasks[i]):
			WorkerThreadPool.wait_for_task_completion(_tasks[i])
			_tasks.remove_at(i)


# ---------------------------------------------------------------- the picture

func _process(_delta: float) -> void:
	if face.size.x < 2.0 or not face.visible or not game.hud.visible:
		return
	var pl := game.player
	var body := _body()
	var here := body.global_position
	var f := -body.global_basis.z
	var ahead := Vector2(f.x, f.z).angle() + PI / 2.0       # from straight up
	var turned := 0.0 if GameState.minimap_north else -ahead
	var mid := face.size * (Vector2(0.5, 0.5) if GameState.minimap_north else Vector2(0.5, 0.68))
	_city.transform = Transform2D(turned, Vector2(SCALE, SCALE), 0.0, mid - (Vector2(here.x, here.z) * SCALE).rotated(turned))
	_me.position = mid
	_me.rotation = ahead + turned
	var to := game.hud._mark_at
	_spot.visible = to != Vector3.INF and goal.has("spot") and (goal.spot as Vector2).distance_to(Vector2(to.x, to.z)) > 12.0
	if _spot.visible:
		_spot.position = _city.transform * Vector2(to.x, to.z)
	# Out of the picture the pin stands at its edge, on the side to go to.
	var p: Vector2 = _city.transform * (goal.spot as Vector2) if goal.has("spot") else mid
	var room := Rect2(Vector2(12, 26), face.size - Vector2(24, 32))
	if not room.has_point(p):
		var d := p - mid
		var k := 1.0
		for i in 2:
			if d[i] > 0.01:
				k = minf(k, (room.end[i] - mid[i]) / d[i])
			elif d[i] < -0.01:
				k = minf(k, (room.position[i] - mid[i]) / d[i])
		p = mid + d * k
	_pin.position = p


## An arrow, white with a dark edge: it is told from the pin and from the line by its shape.
func _draw_me() -> void:
	_me.draw_colored_polygon(PackedVector2Array([Vector2(0, -14), Vector2(11, 11), Vector2(0, 5), Vector2(-11, 11)]), Color(0.04, 0.05, 0.06))
	_me.draw_colored_polygon(PackedVector2Array([Vector2(0, -10), Vector2(7.5, 7.5), Vector2(0, 2.5), Vector2(-7.5, 7.5)]), Color.WHITE)


## A pin that stands on the place.
func _draw_pin() -> void:
	for q: Array in [[11.0, 0.0, Color(0.04, 0.05, 0.06)], [9.0, 2.5, Color.WHITE], [6.5, 6.0, Color(0.80, 0.16, 0.12)]]:
		_pin.draw_colored_polygon(PackedVector2Array([Vector2(-q[0], -14), Vector2(q[0], -14), Vector2(0, 2.0 - q[1])]), q[2])
		_pin.draw_circle(Vector2(0, -15), q[0], q[2], true, -1.0, true)
	_pin.draw_circle(Vector2(0, -15), 2.6, Color.WHITE, true, -1.0, true)


## All of it in one piece, for the graphics card as well.
func _paint(n: Node2D, what: String) -> void:
	var m: Array = get(what)
	if not m.is_empty() and not (m[1] as PackedInt32Array).is_empty():
		RenderingServer.canvas_item_add_triangle_array(n.get_canvas_item(), m[1], m[0], m[2])


## A line as wide as it is in the street, square at its ends so that its pieces meet in the bends.
static func _strip(m: Array, a: Vector2, b: Vector2, wide: float, c: Color) -> void:
	var d := (b - a).normalized() * wide * 0.5
	if d == Vector2.ZERO:
		return
	var s := Vector2(-d.y, d.x)
	var i: int = m[0].size()
	m[0].append_array(PackedVector2Array([a - d * 0.6 + s, b + d * 0.6 + s, b + d * 0.6 - s, a - d * 0.6 - s]))
	m[1].append_array(PackedInt32Array([i, i + 1, i + 2, i, i + 2, i + 3]))
	m[2].append_array(PackedColorArray([c, c, c, c]))


## The streets around a place. On another thread.
func _make_streets(net: Dictionary, me: Vector2) -> void:
	var m := [PackedVector2Array(), PackedInt32Array(), PackedColorArray()]
	for big: bool in [false, true]:
		for e: Dictionary in net.edges:
			if (e.cls in ["major", "main", "minor"]) != big or me.distance_to(Vector2(e.pts[0], e.pts[1])) > AROUND + float(e.len):
				continue
			var wide: float = WIDE.get(e.cls, 8.0)
			var a: Array = net.nodes[int(e.a)].p
			var b: Array = net.nodes[int(e.b)].p
			var was := Vector2(a[0], a[2])
			for i in range(0, e.pts.size(), 2):
				var p := Vector2(e.pts[i], e.pts[i + 1])
				_strip(m, was, p, wide, BIG_STREET if big else STREET)
				was = p
			_strip(m, was, Vector2(b[0], b[2]), wide, BIG_STREET if big else STREET)
	_made.call_deferred(m, me)


func _made(m: Array, me: Vector2) -> void:
	_drawing = false
	_mesh = m
	_middle = me
	_streets.queue_redraw()


## What is left of the way, as far as the picture reaches: a white edge with the line in it.
func _trim() -> void:
	var m := [PackedVector2Array(), PackedInt32Array(), PackedColorArray()]
	var end := minf(way.to, at + SHOWN)
	for q: Array in [[24.0, Color.WHITE], [14.0, LINE]]:
		for i in range(maxi(0, _piece), way.pts.size() - 1):
			if way.cum[i] > end:
				break
			var long := way.cum[i + 1] - way.cum[i]
			if way.cum[i + 1] <= at or long < 0.01:
				continue
			_strip(m, way.pts[i].lerp(way.pts[i + 1], maxf(0.0, (at - way.cum[i]) / long)), way.pts[i].lerp(way.pts[i + 1], minf(1.0, (end - way.cum[i]) / long)), q[0], q[1])
	_route = m
	_line.queue_redraw()


# ---------------------------------------------------------------- the room it has

## How large it is with this much of it shown.
func _sized(how: int) -> Vector2:
	face.visible = how > 0
	words.visible = how > -1
	var s := LARGE if GameState.minimap_large and how == 2 else SMALL
	face.custom_minimum_size = s
	words.custom_minimum_size.x = s.x
	place.custom_minimum_size.x = s.x
	return get_combined_minimum_size()


## Stands it with its lower right corner here, in the largest form that keeps clear of `others`.
func stand(corner: Vector2, top: float, others: Array[Rect2]) -> void:
	for how: int in [2, 1, 0, -1] if routed else [-1]:
		var s := _sized(how)
		var r := Rect2(corner - s, s)
		if r.position.y >= top and not others.any(func(o: Rect2) -> bool: return o.intersects(r)):
			fits = how
			size = s
			position = r.position
			return
	fits = -2
	_show(false)
