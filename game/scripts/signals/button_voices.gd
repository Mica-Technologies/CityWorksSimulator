class_name ButtonVoices
extends Node3D
## What the push buttons that speak say to whoever stands near: a quiet tick once a second to find the button by, and
## a rapid one while the walk is on. The ticks are in the sound itself, which loops: nothing here counts them. Twice a
## second it looks who is in reach, and ten times a second at those few only.

const REACH := 6.0            # past the 6 to 12 ft at which they are meant to be heard: MUTCD 4K.04
const MOST := 3

var on := {}                  # "signal:head" -> [player, site, head, what it says]


## `views` the signals that are drawn, `ear` where the player stands.
func look(views: Dictionary, ear: Vector3) -> void:
	var near := []
	for id: int in views:
		var v: SiteView = views[id]
		if v.speaking.is_empty() or v.site.at.distance_squared_to(ear) > 3600.0:
			continue
		for pj: int in v.speaking:
			var far := v.button_at[pj].distance_to(ear)
			if far < REACH:
				near.append([far, "%d:%d" % [id, pj], v.site, pj, v.button_at[pj]])
	if near.is_empty() and on.is_empty():
		return
	near.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	near.resize(mini(near.size(), MOST))
	for key: String in on.keys():
		if not near.any(func(q: Array) -> bool: return q[1] == key and q[2] == on[key][1]):
			on[key][0].queue_free()
			on.erase(key)
	for q: Array in near:
		if on.has(q[1]):
			continue
		var a := AudioStreamPlayer3D.new()
		a.unit_size = 1.6
		a.max_distance = REACH
		add_child(a)
		a.global_position = q[4]
		on[q[1]] = [a, q[2], q[3], ""]
	follow()


func follow() -> void:
	for key: String in on:
		var q: Array = on[key]
		var say: String = (q[1] as SignalSite).button_says(q[2])
		if say == q[3]:
			continue
		q[3] = say
		var a: AudioStreamPlayer3D = q[0]
		if say == "":
			a.stop()
			continue
		a.stream = Sounds.crossing(say)
		# As loud as the street about it: it is quieter at night.
		a.volume_db = lerpf(-9.0, -16.0, GameState.night)
		a.play()
