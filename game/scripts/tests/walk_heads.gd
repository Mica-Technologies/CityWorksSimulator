class_name WalkHeads
extends RefCounted
## The pedestrian heads: each style close up in its three states, one from across the street by day and by night, and one
## from a driver's seat: --auto=walk_heads. The push buttons, each kind close up, a corner with one that speaks, and one
## from across the street: --auto=walk_buttons. The checks need no window; the pictures p_heads_* and p_buttons_* do.

const STATES := [[Controller.WALK, "walk"], [Controller.CLEAR, "clear"], [Controller.DONT_WALK, "hand"]]

var t: Node
var game: Game
var eye := Camera3D.new()


func _init(play: Node) -> void:
	t = play
	game = play.game


func walk_heads() -> void:
	game.main.add_child(eye)
	var sky: SkyDome = game.main.sky
	eye.attributes = sky.lens
	eye.near = 0.05
	var list := game.signals.sites.filter(func(s: SignalSite) -> bool: return _pj(s) >= 0)
	t.ok(not list.is_empty(), "there are signals with pedestrian heads")
	var far := false
	for style: String in ["bare", "hood", "crate"]:
		var of := list.filter(func(s: SignalSite) -> bool: return SiteView.walk_style(s.id) == style)
		t.ok(not of.is_empty(), "some signal has its heads %s" % style)
		if of.is_empty():
			continue
		var s: SignalSite = of[0]
		await _at(s, 13.0)
		await _close(s, style)
		if not far:
			far = true
			await _across(s)
	eye.queue_free()


## A pedestrian head whose phase is used and that is still up.
static func _pj(s: SignalSite) -> int:
	for i in s.d.peds.size():
		if s.ctl.prog.ped_use[int(s.d.peds[i].phase)] and not s.fallen.has(int(s.d.peds[i].pole)):
			return i
	return -1


func _at(s: SignalSite, hour: float) -> void:
	var sky: SkyDome = game.main.sky
	sky.hour = hour
	sky.weather = 0
	sky.settle()
	await game.arrive(s, false)
	# The sky goes by the clock of the signals.
	game.signals.set_clock(hour * 3600.0)
	sky.hour = hour
	sky.settle()
	eye.make_current()
	await t.frames(3)
	t.ok((GameState.night > 0.5) == (hour > 20.0) and absf(sky.hour - hour) < 0.2, "it is %.0f o'clock, and as light as that: %.1f, night %.2f" % [hour, sky.hour, GameState.night])


## Runs it until the head is in a state, and for a countdown until its hand is lit with some seconds left.
func until(s: SignalSite, pj: int, want: int) -> bool:
	var ph := int(s.d.peds[pj].phase)
	for i in 6000:
		if i % 50 == 0:
			_ask(s, ph)
		game.signals.step()
		if s.ctl.ped[ph] != want or (want == Controller.CLEAR and (s.ctl.ped_t[ph] < 2.0 or not s.lit(s.ped_lamps[pj][0]))):
			continue
		if want != Controller.WALK or s.lit(s.ped_lamps[pj][1]):
			return true
	return false


func _shot(name_: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	RenderingServer.force_draw()
	RenderingServer.force_draw()
	t.get_viewport().get_texture().get_image().save_jpg("res://../.tmp/a/p_heads_%s.jpg" % name_, 0.92)


func _middle(s: SignalSite, pj: int) -> Vector3:
	return (game.signals.views[s.id] as SiteView).ped_at[pj]


static func _way(s: SignalSite, pj: int) -> Vector3:
	return Vector3(s.d.peds[pj].face[0], 0, s.d.peds[pj].face[1])


func _close(s: SignalSite, style: String) -> void:
	var pj := _pj(s)
	var v: SiteView = game.signals.views[s.id]
	var ph := int(s.d.peds[pj].phase)
	var hand: int = s.ped_lamps[pj][0]
	var mid := _middle(s, pj)
	var f := _way(s, pj)
	eye.fov = 30.0
	eye.look_at_from_position(mid + f * 1.8 - Vector3(0, 0.12, 0), mid)
	await t.frames(20)
	# Whoever stands before it on the walk can point at it, wherever on its pole it hangs, and take its module out.
	var from := mid + f * 1.4 - Vector3(0, 1.05, 0)
	var hit := v.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, mid, Usable.LAYER | 2))
	t.ok(hit.get("collider") == v.uses["mod:%d" % hand] and from.distance_to(hit.position) < v.uses["mod:%d" % hand].reach, "%s: it can be worked on from the walk" % style)
	t.ok(_shown(v, hand) == v._digits[hand], "%s: what is drawn is what is meant from the start" % style)
	_front(s, pj, style)
	eye.look_at_from_position(mid + (f * cos(PI / 6.0) + f.cross(Vector3.UP) * 0.5) * 1.8 - Vector3(0, 0.12, 0), mid)
	await t.frames(20)
	for want: Array in STATES:
		t.ok(until(s, pj, want[0]), "%s: it comes to %s" % [s.d.name, want[1]])
		v.update()
		var n := s.count_shown(pj)
		var clear: bool = want[1] == "clear"
		t.ok(s.lit(hand) == (want[1] != "walk") and s.lit(hand + 1) == (want[1] == "walk"), "%s, %s: one symbol is lit" % [style, want[1]])
		t.ok((n >= 0) == clear and v._digits[hand] == float(n) and _shown(v, hand) == float(n), "%s, %s: the number is %d, drawn %.0f" % [style, want[1], n, v._digits[hand]])
		_shot("%s_%s" % [style, want[1]])
	# Down to nothing, a second at a time, and dark with the steady hand.
	t.ok(until(s, pj, Controller.CLEAR), "it clears again")
	var seen: Array[int] = []
	for i in 600:
		var n := s.count_shown(pj)
		if s.ctl.ped[ph] != Controller.CLEAR:
			t.ok(n == -1, "the number is dark once the hand is steady, not %d" % n)
			break
		if seen.is_empty() or seen[-1] != n:
			seen.append(n)
		game.signals.step()
	t.ok(seen.size() > 2 and seen[-1] == 0 and range(1, seen.size()).all(func(i: int) -> bool: return seen[i] == seen[i - 1] - 1), "it counts down to zero: %s" % [seen])
	# A wire that is off leaves the whole module dark, the number too.
	t.ok(until(s, pj, Controller.CLEAR), "and again")
	var ch: int = s.lamps[hand].circuit / 3
	s.cab.lifted[ch] = true
	for i in 12:
		game.signals.step()
	v.update()
	t.ok(s.ctl.ped[ph] == Controller.CLEAR and s.count_shown(pj) == -1 and v._digits[hand] == -1.0, "with its wires off a module counts nothing: %d" % s.count_shown(pj))
	s.cab.lifted.erase(ch)
	# A dead module: dark in all three, and lit again once it has been changed.
	for k: int in [hand, hand + 1]:
		s.lamps[k].bad = "dead"
	for want: Array in STATES:
		_run_to(s, ph, want[0])
		v.update()
		t.ok(v._lit[hand] == 0.0 and v._lit[hand + 1] == 0.0 and v._digits[hand] == -1.0, "a dead module is dark at %s" % want[1])
	_shot("%s_dead" % style)
	for k: int in [hand, hand + 1]:
		s.lamps[k].bad = ""
	t.ok(until(s, pj, Controller.WALK), "a new one walks")
	v.update()
	t.ok(v._lit[hand + 1] == 1.0, "and is lit")


## Somebody at the button, and somebody on every other street: a walk that nobody waits for may rest as it is.
func _ask(s: SignalSite, ph: int) -> void:
	s.ctl.ped_button[ph] = 1
	for q in range(1, 9):
		if s.ctl.prog.in_use[q]:
			s.ctl.place_call(q)


## The number that the material has been given, which is what is on the screen. One that was given none shows a nought.
static func _shown(v: SiteView, hand: int) -> float:
	var l: Variant = v._mat.get_shader_parameter("digits")
	return l[hand] if l != null else 0.0


## From straight ahead: the walk and the flashing hand.
func _front(s: SignalSite, pj: int, style: String) -> void:
	for want: Array in STATES.slice(0, 2):
		t.ok(until(s, pj, want[0]), "%s: %s, for the front" % [style, want[1]])
		game.signals.views[s.id].update()
		_shot("%s_front_%s" % [style, want[1]])


func _run_to(s: SignalSite, ph: int, want: int) -> void:
	for i in 6000:
		if i % 50 == 0:
			_ask(s, ph)
		game.signals.step()
		if s.ctl.ped[ph] == want:
			return


## From the far kerb, and from the seat of a car at the line of the street beside the crosswalk.
func _across(s: SignalSite) -> void:
	var pj := _pj(s)
	var mid := _middle(s, pj)
	var f := _way(s, pj)
	var length := 14.0
	for c: Dictionary in s.d.crosswalks:
		if int(c.phase) == int(s.d.peds[pj].phase):
			length = c.len
	var kerb := mid + f * (length + 1.5) - Vector3(0, 1.1, 0)
	var seat := Transform3D.IDENTITY
	for a: Dictionary in s.approaches:
		if Vector3(a.heading[0], 0, a.heading[1]).dot(f) < -0.8:
			var h := Vector3(a.heading[0], 0, a.heading[1])
			seat = Transform3D(Basis.looking_at(h, Vector3.UP), Vector3(a.stop[0], a.stop[1] + 1.25, a.stop[2]) + h.cross(Vector3.UP) * 1.8 - h * 2.0)
	for hour: float in [13.0, 22.0]:
		var say := "day" if hour < 20.0 else "night"
		await _at(s, hour)
		eye.fov = 45.0
		eye.look_at_from_position(kerb, mid - Vector3(0, 0.5, 0))
		await t.frames(30)
		for want: Array in STATES:
			t.ok(until(s, pj, want[0]), "%s: %s" % [say, want[1]])
			game.signals.views[s.id].update()
			_shot("across_%s_%s" % [say, want[1]])
		if seat != Transform3D.IDENTITY:
			eye.fov = 60.0
			eye.global_transform = seat
			await t.frames(30)
			t.ok(until(s, pj, Controller.CLEAR), "%s: clear" % say)
			game.signals.views[s.id].update()
			_shot("driver_%s" % say)


# ---------------------------------------------------------------- the push buttons

func walk_buttons() -> void:
	game.main.add_child(eye)
	eye.attributes = (game.main.sky as SkyDome).lens
	eye.near = 0.05
	_rules()
	var speaking := {}
	for want: Array in [["cast", ""], ["dome", ""], ["flat", ""], ["large", ""], ["drop", "black"], ["drop", "yellow"], ["slab", "yellow"], ["slab", "wave"]]:
		var got := _find(want[0], want[1])
		t.ok(not got.is_empty(), "a button of the kind %s %s stands somewhere" % want)
		if got.is_empty():
			continue
		await _button(got[0], got[1], ("%s_%s" % want).trim_suffix("_"))
		if speaking.is_empty() and want[0] in PushButtons.SPEAKS:
			speaking = {"s": got[0], "pj": got[1]}
	if not speaking.is_empty():
		await _heard(speaking.s, speaking.pj)
	eye.queue_free()


func _find(kind: String, colour: String) -> Array:
	for s in game.signals.sites:
		for pj in s.d.peds.size():
			if not s.d.peds[pj].get("button", false) or not s.ctl.prog.ped_use[int(s.d.peds[pj].phase)] or s.fallen.has(int(s.d.peds[pj].pole)):
				continue
			var b := s.button(pj)
			if b.kind == kind and (colour == "" or (b.touchless if colour == "wave" else b.colour == colour and not b.touchless)):
				return [s, pj]
	return []


## Every button of the map: square to its crossing, toward the crosswalk, its arrow across the street, and the ones that
## speak on the fewer corners and never two so close that nobody could tell them apart.
func _rules() -> void:
	var n := 0
	var speak := 0
	var early := 0            # beside a walk that comes on before the green
	var early_speak := 0
	var wrong := []
	for s in game.signals.sites:
		for pj in s.d.peds.size():
			if not s.d.peds[pj].get("button", false):
				continue
			n += 1
			var b := s.button(pj)
			var f := _way(s, pj).normalized()
			var out := PushButtons.looks(s.d, pj)
			var right := Basis.looking_at(-out, Vector3.UP).x      # of whoever faces it
			if absf(out.dot(f)) > 0.01 or absf(right.dot(f)) < 0.99 or (right.dot(f) > 0.0) != PushButtons.rightward(s.d, pj):
				wrong.append("%s %d points the wrong way" % [s.d.name, pj])
			if b != PushButtons.at(s.id, s.d, pj):
				wrong.append("%s %d changes" % [s.d.name, pj])
			var lead: bool = s.d.phases[str(int(s.d.peds[pj].phase))].has("lead")
			early += int(lead)
			if b.kind in PushButtons.SPEAKS:
				speak += 1
				early_speak += int(lead)
				if PushButtons.crowded(s.d, pj):
					wrong.append("%s %d speaks beside another" % [s.d.name, pj])
	t.ok(wrong.is_empty(), "every button is right: %d are not, %s" % [wrong.size(), wrong.slice(0, 4)])
	print("push buttons: %d, of which %d speak; %d at an early walk, of which %d speak" % [n, speak, early, early_speak])
	t.ok(early_speak == early, "at an early walk every button speaks, or who listens for the traffic never hears of it: %d of %d" % [early_speak, early])
	if game.signals.sites.any(func(s: SignalSite) -> bool: return s.d.style == "west"):
		return      # out there all of them speak
	t.ok(n > 0 and speak - early_speak > (n - early) / 20 and speak - early_speak < (n - early) * 2 / 5, "the ones that speak are the fewer elsewhere: %d of %d" % [speak - early_speak, n - early])
	t.ok(speak < n / 2, "and in the whole city: %d of %d" % [speak, n])


func _button(s: SignalSite, pj: int, name_: String) -> void:
	await _at(s, 13.0)
	var v: SiteView = game.signals.views[s.id]
	var at := v.button_at[pj]
	var out := PushButtons.looks(s.d, pj)
	eye.fov = 34.0
	eye.look_at_from_position(at + out * 1.05 + out.cross(Vector3.UP) * 0.22 + Vector3(0, 0.34, 0), at + Vector3(0, 0.16, 0))
	await t.frames(20)
	_pic("buttons_" + name_)
	t.ok(absf(at.y - (s.d.poles[int(s.d.peds[pj].pole)].p[1] + PushButtons.UP)) < 0.01, "%s: 42 in up" % name_)
	var face := ButtonArt.face_of(PushButtons.sign_of(s.button(pj)), PushButtons.rightward(s.d, pj))
	t.ok(face.at.size() == 4, "%s: its sign is in the picture" % name_)
	var u: Usable = v.uses["button:%d" % pj]
	t.ok(u.act.is_valid() and u.global_position.distance_to(at) < 0.06, "%s: there to be pressed" % name_)
	# Pressed: the lamp is on until the walk, and the walk comes.
	var ph := int(s.d.peds[pj].phase)
	for i in 4000:
		if s.ctl.ped[ph] == Controller.DONT_WALK and s.ctl.ped_call[ph] == 0:
			break
		for q in range(1, 9):
			if q != ph and s.ctl.prog.in_use[q] and i % 50 == 0:
				s.ctl.place_call(q)
		game.signals.step()
	v.update()
	t.ok(not s.button_lit(pj), "%s: no lamp before a press" % name_)
	u.act.call()
	game.signals.step()
	game.signals.step()
	v.update()
	if s.ctl.ped[ph] == Controller.DONT_WALK:
		t.ok(s.button_lit(pj) and _lamp(v, pj), "%s: its lamp says the press was taken" % name_)
		_pic("buttons_%s_pressed" % name_)
	var walked := false
	for i in 4000:
		if s.ctl.ped[ph] == Controller.WALK:
			walked = true
			break
		if not s.button_lit(pj):
			t.ok(false, "%s: the lamp went out before the walk" % name_)
			break
		game.signals.step()
	v.update()
	t.ok(walked and not s.button_lit(pj) and not _lamp(v, pj), "%s: the walk came, and the lamp is out" % name_)


static func _lamp(v: SiteView, pj: int) -> bool:
	return v._pilots.any(func(q: Array) -> bool: return q[2] == pj and q[3])


func _pic(name_: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	for i in 2:
		RenderingServer.force_draw()
	t.get_viewport().get_texture().get_image().save_jpg("res://../.tmp/a/p_%s.jpg" % name_, 0.92)


## One that speaks: silent from afar and in flash, a slow tick near by, a rapid one for the walk, and the slow one again.
func _heard(s: SignalSite, pj: int) -> void:
	await _at(s, 13.0)
	var v: SiteView = game.signals.views[s.id]
	var at := v.button_at[pj]
	var out := PushButtons.looks(s.d, pj)
	var ph := int(s.d.peds[pj].phase)
	var voices: ButtonVoices = game.signals.voices
	var key := "%d:%d" % [s.id, pj]
	voices.look(game.signals.views, at + Vector3(40, 0, 0))
	t.ok(not voices.on.has(key), "nothing is heard from across the street")
	voices.look(game.signals.views, at + out)
	t.ok(voices.on.has(key), "it is heard from beside it")
	t.ok(until(s, pj, Controller.DONT_WALK), "a steady hand")
	voices.follow()
	t.ok(voices.on[key][3] == "here", "a tick to find it by: %s" % voices.on[key][3])
	t.ok(until(s, pj, Controller.WALK), "the walk")
	voices.follow()
	t.ok(voices.on[key][3] == "walk" and voices.on[key][0].stream == Sounds.crossing("walk"), "it ticks fast for the walk")
	t.ok(until(s, pj, Controller.CLEAR), "the hand flashes")
	voices.follow()
	t.ok(voices.on[key][3] == "here", "and slowly while they finish")
	s.stuck_button[pj] = "dead"
	voices.follow()
	t.ok(voices.on[key][3] == "", "a dead one says nothing")
	s.stuck_button.erase(pj)
	s.cab.sw.flash = true
	game.signals.step()
	voices.follow()
	t.ok(voices.on[key][3] == "", "nor does one at a signal that flashes")
	s.cab.sw.flash = false
	voices.look(game.signals.views, at + Vector3(40, 0, 0))
	t.ok(voices.on.is_empty(), "and nothing is left when the player has gone")
	# The corner as somebody walking up to it sees it, and from the other side of the street.
	var f := _way(s, pj)
	eye.fov = 50.0
	eye.look_at_from_position(at + out * 3.2 - f * 1.6 + Vector3(0, 0.75, 0), at + Vector3(0, 0.45, 0))
	await t.frames(30)
	_pic("buttons_corner")
	eye.fov = 40.0
	# It faces the crosswalk and not the street, so straight across shows its edge. This is from the far corner.
	eye.look_at_from_position(at + f * 12.0 + out * 11.0 + Vector3(0, 0.6, 0), at + Vector3(0, 0.7, 0))
	await t.frames(30)
	_pic("buttons_across")
