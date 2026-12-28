class_name MarksPlay
extends RefCounted
## The first lesson of every trade, come up to from 300 m off at the wheel and on foot, with the small steps back and forth of
## somebody who looks for the place. The step may not flip on the way, and a step that has a place always has a mark.
## Run with --auto=marks, and --trade=zone,road for some of them.

const FROM := 300.0
const EACH := 2.0                    # metres between two looks

var t: Node
var game: Game


func _init(test: Node) -> void:
	t = test
	game = test.game


func call_() -> void:
	turn_()
	var ids: Array = Array(str(GameState.args.trade).split(",")) if GameState.args.has("trade") else ["signal"] + game.crews.keys().filter(func(k: String) -> bool: return k != "dispatch")
	for id: String in ids:
		await _trade(id)


func _trade(id: String) -> void:
	game.windows.show_("title")
	game.started = false
	GameState.trade = id
	var lessons: Dictionary = game.crews[id].lessons() if game.crews.has(id) else Coach.LESSONS
	var name_: String = GameState.args.get("lesson", lessons.keys()[0])
	await game.lesson(name_)
	await t.frames(5)
	if game.work.active.is_empty():
		t.ok(false, "%s: the lesson has a job" % id)
		return
	var at: Vector3 = game.spot(game.work.active).at
	for wheel: bool in [true, false]:
		if wheel and (id == "metro" or game.truck == null):
			continue
		await _come(id, at, wheel)
	game.work.give_up()
	await t.frames(3)


func _come(id: String, at: Vector3, wheel: bool) -> void:
	var pl := game.player
	if pl.truck:
		_stand(at + _from(at) * FROM, _from(at), true)      # where there is room beside it
		await t.frames(3)
		pl.truck.get_out()
		await t.frames(3)
	await game.settle(at)
	await t.frames(30)
	var way := _from(at)
	var pts: Array[Vector3] = []
	var d := FROM
	while d > 1.0:
		for back: float in [0.0, 1.5]:
			pts.append(at + way * (d + back))
		d -= EACH
	if wheel:
		_stand(pts[0], way, true)
		game.truck.get_in(pl)
		await t.frames(3)
	var was := ""
	var log_ := []
	var none := 0
	var bare := ""                    # a step with a place and no mark
	var turns: Array[Vector2] = []    # where along the way the step changed
	for i in pts.size():
		_stand(pts[i], way, wheel)
		await t.get_tree().process_frame
		game.helper.refresh()
		var s: Dictionary = game.helper.step
		var now: String = s.get("id", "-")
		var w: Variant = game.helper.where()
		if w == null:
			none += 1
		var act := str(s.get("act", [""])[0])
		# On the way there is always somewhere to go, and what a hand has to be put on is always shown.
		if w == null and not s.is_empty() and (pts[i].distance_to(at) > 36.0 and act not in ["lever", "report"] or act in ["use", "put", "hold", "drive", "go"]):
			bare = "%s at %d m" % [now, roundi(pts[i].distance_to(at))]
		var line := "%s %s" % [now, "no mark" if w == null else "mark %d m off" % roundi(pl.global_position.distance_to(w))]
		var key := now + str(w == null)
		if key != was:
			log_.append("%5.0f m  %s" % [pts[i].distance_to(at), line])
		if was != "" and was.trim_suffix("true").trim_suffix("false") != now:
			turns.append(Vector2(pts[i].distance_to(at), i))
		was = key
	print("  %s %s %s: %d changes, no mark at %d of %d looks" % [id, game.helper.lesson, "at the wheel" if wheel else "on foot", log_.size() - 1, none, pts.size()])
	for l: String in log_.slice(0, 14):
		print("      ", l)
	var most := 0
	for q in turns:
		most = maxi(most, turns.filter(func(o: Vector2) -> bool: return absf(o.x - q.x) <= 5.0).size())
	var how := "at the wheel" if wheel else "on foot"
	t.ok(most <= 1, "%s %s: the step changes at most once in 10 m (%d)" % [id, how, most])
	t.ok(bare == "", "%s %s: every step on the way in has a mark %s" % [id, how, bare])


## Where the mark goes on the screen, as somebody turns all the way around beside a thing.
func turn_() -> void:
	var room := Vector2(1600, 900)
	var cam := Camera3D.new()
	t.add_child(cam)
	for far: float in [2.0, 12.0, 90.0]:
		for up: float in [-1.4, 0.0]:
			var was := Vector2.INF
			var jump := 0.0
			for i in 361:
				cam.global_transform = Transform3D(Basis(Vector3.UP, deg_to_rad(i)) * Basis(Vector3.RIGHT, -0.1), Vector3(0, 1.6, 0))
				var at := Vector3(0, 1.6 + up, -far)
				var l := cam.global_transform.affine_inverse() * at
				var p := cam.unproject_position(at) * room / Vector2(t.get_viewport().get_visible_rect().size) if l.z < 0.0 else Vector2.ZERO
				var q: Vector2 = Hud.mark_place(l, p, room)[0]
				if was != Vector2.INF:
					jump = maxf(jump, was.distance_to(q))
				was = q
			t.ok(jump < 160.0, "%d m off and %.1f m up, the mark runs around the edge: at most %d px a degree" % [far, up, jump])
	cam.queue_free()
	var f := Vector3(0, 0, -1)
	t.ok(Hud.side(Vector3(9, 0, -9), f) == "ahead on your right" and Hud.side(Vector3(-9, 0, 0), f) == "on your left" and Hud.side(Vector3(1, 0, 9), f) == "behind you", "and says which side it's on")


## The way in, along whichever of eight is the longest street.
func _from(at: Vector3) -> Vector3:
	return Vector3(1, 0, 0)


func _stand(at: Vector3, way: Vector3, wheel: bool) -> void:
	var q := at
	q.y = game.main.world.ground(q, at.y, at.y + 3.0)
	if wheel:
		game.truck.speed = 0.0
		game.truck.put(q, -way)
	else:
		game.player.global_position = q + Vector3(0, 0.05, 0)
		game.player.velocity = Vector3.ZERO
		game.player.face(atan2(way.x, way.z), 0.0)
