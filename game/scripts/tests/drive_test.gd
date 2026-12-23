class_name DriveTest
extends RefCounted
## A minute at the wheel with the player's own keys, half of it downtown and half in a suburb, always down the same
## streets at the same hour: how long the frames take, how many stand out, and how evenly the view moves.
##   --auto=drive            the old truck checks, then the drive
##   --rough=1               with everything shown only where the physics steps leave it, to compare
##   --who=1                 also says which scripts the longest frames went to
##   --vsync=0               without waiting for the screen, for what a frame really costs
##   --seconds=              for each half, 30 by itself

const LEGS := ["downtown", "suburb"]
const FAST := 21.0                   # metres a second, about 47 mph
## No more than these. The times are generous: other programs may be running.
const MOST_OVER := 0.2               # of the frames over 1.5 medians
const MOST_HITCHES := 0.01           # and over 3
const MOST_SCRIPT := 10.0            # milliseconds of script in 99 frames of 100
const MOST_UNEVEN := 0.12

var t: Node
var game: Game
var p: Player
var log_ := FrameLog.new()
var _pts: PackedVector3Array
var _cum: PackedFloat32Array
var _s := 0.0
var _who := {}                       # node -> microseconds, in the frame under way
var _worst: Array = []


func _init(test: Node) -> void:
	t = test
	game = t.game
	p = t.p


func call_() -> void:
	var a := GameState.args
	if a.has("vsync"):
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if a.vsync == "1" else DisplayServer.VSYNC_DISABLED)
	print("  screen %.0f Hz, vsync %d, limit %d fps, window %s" % [DisplayServer.screen_get_refresh_rate(), DisplayServer.window_get_vsync_mode(), Engine.max_fps, "in front" if t.get_window().has_focus() else "behind"])
	Smooth.on = not a.has("rough")
	t.add_child(log_)
	game.crashes.by_chance = false
	for leg: String in LEGS:
		await _leg(leg, float(a.get("seconds", 30.0)))
	log_.queue_free()


func _leg(district: String, seconds: float) -> void:
	game.signals.clock = 14.0 * 3600.0
	seed(7)
	game.main.traffic._rng.seed = 99
	t.ok(_plan(district, seconds * FAST + 60.0), "%s: there is a street long enough" % district)
	if _pts.is_empty():
		return
	var pts := _pts
	await game._travel(district, pts[0], false, func() -> Array: return [pts[0], (pts[3] - pts[0]).normalized()])
	await t.frames(30)
	game.truck.get_in(p)
	t.ok(p.truck != null, "%s: at the wheel" % district)
	# Through whatever stands in the way: this is about the pictures, not the driving.
	game.truck.collision_mask = 0
	_s = 0.0
	var tree := t.get_tree()
	while game.truck.speed < FAST * 0.75 and _s < 250.0:
		_steer()
		await tree.physics_frame
	log_.subject = p.cam              # what is seen moves with the eyes
	log_.pace = func() -> float: return game.truck.speed
	if GameState.args.has("who"):
		_take_over()
	log_.begin()
	var from := Time.get_ticks_msec()
	var far := 0.0
	var off := 0.0
	var start := _s
	while Time.get_ticks_msec() - from < seconds * 1000.0 and _s < _cum[-1] - 30.0:
		_steer()
		off = maxf(off, _off())
		await tree.physics_frame
	far = _s - start
	var r := log_.report()
	_give_back()
	for k: String in ["forward", "jump", "left", "right"]:
		Input.action_release(k)
	print("  %s: %.0f m at %.0f mph, %.1f m off the line at most" % [district, far, game.truck.speed * 2.237, off])
	print("DRIVE %s: %s" % [district, FrameLog.say(r)])
	t.ok(far > seconds * FAST * 0.6, "%s: it kept moving (%.0f m)" % [district, far])
	t.ok(off < 6.0, "%s: it kept to the street (%.1f m)" % [district, off])
	t.ok(r.uneven < MOST_UNEVEN, "%s: it moves evenly from picture to picture (%.0f%% off)" % [district, r.uneven * 100.0])
	if DisplayServer.get_name() != "headless":
		t.ok(r.over <= r.frames * MOST_OVER, "%s: few frames stand out (%d of %d)" % [district, r.over, r.frames])
		t.ok(r.hitches <= r.frames * MOST_HITCHES, "%s: and hardly any is a hitch (%d)" % [district, r.hitches])
		t.ok(r.script_p99 < MOST_SCRIPT, "%s: the scripts keep within %.0f ms (%.1f)" % [district, MOST_SCRIPT, r.script_p99])
		await t.pic("drive_" + district)
	game.truck.speed = 0.0
	game.truck.collision_mask = 3
	game.truck.get_out()


# ---------------------------------------------------------------- the way

## The straightest way of that length from the first lane that has one, in a part of the city.
func _plan(district: String, want: float) -> bool:
	_pts = PackedVector3Array()
	var tr: Traffic = game.main.traffic
	for s: SignalSite in game.signals.sites:
		if s.d.district != district:
			continue
		for a: Dictionary in s.approaches:
			for x: Dictionary in a.lanes:
				var l := tr.lane(int(x.id))
				var pts := PackedVector3Array()
				var far := 0.0
				var seen := {}
				while l != null and far < want and not seen.has(l.edge):
					seen[l.edge] = true
					pts.append_array(l.pts)
					far += l.length
					var on: Traffic.Lane = null
					for w: Dictionary in l.next:
						if w.mv == "T":
							pts.append_array(w.pts)
							far += w.length
							on = tr.lane(w.to)
							break
					l = on
				if far < want:
					continue
				_pts.append(pts[0])
				_cum = PackedFloat32Array([0.0])
				for q in pts:
					var step := q.distance_to(_pts[-1])
					if step > 0.5:
						_cum.append(_cum[-1] + step)
						_pts.append(q)
				print("  %s: from %s" % [district, s.d.name])
				return true
	return false


func _off() -> float:
	var at: Vector3 = Traffic.along(_pts, _cum, _s)[0]
	return Vector2(at.x - game.truck.global_position.x, at.z - game.truck.global_position.z).length()


## Holds the keys as somebody would who looks a little way ahead.
func _steer() -> void:
	var y := game.truck
	var at := y.global_position
	for i in 12:
		var q := Traffic.along(_pts, _cum, _s)
		var on: float = (at - q[0]).dot(q[1])
		if absf(on) < 0.05:
			break
		_s = clampf(_s + on, 0.0, _cum[-1])
	var ahead := 7.0 + y.speed * 0.6
	var to: Vector3 = Traffic.along(_pts, _cum, _s + ahead)[0] - at
	var f := -y.global_basis.z
	var turn := Vector2(f.x, f.z).angle_to(Vector2(to.x, to.z))
	var want := atan(2.0 * Truck.BASE * sin(-turn) / ahead)
	var k := clampf(want / lerpf(0.58, 0.07, clampf(absf(y.speed) / 24.0, 0.0, 1.0)), -1.0, 1.0)
	_hold("left", maxf(k, 0.0))
	_hold("right", maxf(-k, 0.0))
	# Slower where the street bends.
	var here: Vector3 = Traffic.along(_pts, _cum, _s + 4.0)[1]
	var bend := here.angle_to(Traffic.along(_pts, _cum, _s + 12.0 + y.speed * 1.2)[1])
	var top := clampf(FAST * (1.0 - bend * 1.1), 7.0, FAST)
	_hold("forward", 1.0 if y.speed < top else 0.0)
	_hold("jump", 1.0 if y.speed > top + 2.0 else 0.0)


func _hold(k: String, how: float) -> void:
	if how > 0.0:
		Input.action_press(k, how)
	else:
		Input.action_release(k)


# ---------------------------------------------------------------- whose time it is

## Stands in for the engine in calling the big systems, with a watch on each. The order stays the engine's.
var _clocks: Array = []

class Watch:
	extends Node
	var of: Node
	var test: DriveTest
	func _process(delta: float) -> void:
		if not is_instance_valid(of):
			return
		var a := Time.get_ticks_usec()
		of.call("_process", delta)
		test._who[of] = Time.get_ticks_usec() - a


## What other threads have asked of the renderer, meshes to upload above all, is done by the first script of a frame
## that asks it anything: so this one asks first, and has the bill.
class Uploads:
	extends Node
	var test: DriveTest
	func _init() -> void:
		process_priority = -99999
	func _process(_d: float) -> void:
		var a := Time.get_ticks_usec()
		RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
		test._who[self] = Time.get_ticks_usec() - a


class Tally:
	extends Node
	var test: DriveTest
	func _init() -> void:
		process_priority = 99999
	func _process(_d: float) -> void:
		test._tally()


func _take_over() -> void:
	for up: Node in [game.main, game, game.main.world]:
		for n in up.get_children():
			if n.is_processing() and n.has_method("_process") and not n is Player and n.get_script() != null:
				var w := Watch.new()
				w.of = n
				w.test = self
				w.process_priority = n.process_priority
				n.set_process(false)
				up.add_child(w)
				up.move_child(w, n.get_index() + 1)
				_clocks.append(w)
	var u := Uploads.new()
	u.test = self
	t.add_child(u)
	_clocks.append(u)
	var y := Tally.new()
	y.test = self
	t.add_child(y)
	_clocks.append(y)
	_worst = []


func _tally() -> void:
	var sum := 0
	var most: Array = []
	for n: Node in _who:
		sum += _who[n]
		if _who[n] > 700:
			most.append([_who[n], n.get_script().get_global_name() if not n is Uploads else &"uploads"])
	_who = {}
	most.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	_worst.append([sum, most])


func _give_back() -> void:
	if _clocks.is_empty():
		return
	var sums := {}
	for w: Array in _worst:
		for m: Array in w[1]:
			var q: Array = sums.get(m[1], [0, 0, 0])
			sums[m[1]] = [q[0] + 1, maxi(q[1], m[0]), q[2] + m[0]]
	for k: String in sums:
		print("    %s: over 0.7 ms in %d frames, %.1f ms then, %.1f at worst" % [k, sums[k][0], sums[k][2] / 1000.0 / sums[k][0], sums[k][1] / 1000.0])
	_worst.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for w: Array in _worst.slice(0, 12):
		print("    %.1f ms: %s" % [w[0] / 1000.0, ", ".join(w[1].map(func(m: Array) -> String: return "%s %.1f" % [m[1], m[0] / 1000.0]))])
	for n: Node in _clocks:
		if n is Watch and is_instance_valid(n.of):
			n.of.set_process(true)
		n.queue_free()
	_clocks = []
