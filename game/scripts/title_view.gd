class_name TitleView
extends RefCounted
## The picture behind the front page: the crew's truck at the curb on its way to a signal, seen from behind and over
## the road. The menu has the left of the screen, so that the truck and the signal stand to the right of it.

## The scenes there are: the time of day, the districts the signal is in, the music, and how loud the street is there.
## They are all in clear weather, as the front page always was.
const SCENES := {
	"morning": {"hour": 6.75, "in": ["urban", "office"], "music": "hopeful", "street": -2.0},
	"day": {"hour": 12.5, "in": ["downtown"], "music": "still", "street": 0.0},
	"night": {"hour": 21.5, "in": ["downtown"], "music": "night", "street": -6.0},
}
const MIDDLE := 0.44                # where the two stand between them: 0 the middle of the screen, 1 its right edge
const UP := 4.5                     # above the roofs of what drives by
const BACK := [13.0, 11.5, 15.0, 17.0]
const SIDE := [6.5, 5.0, 8.0, 3.5]

var eye := Vector3.ZERO
var turn := 0.0
var tip := 0.0
var score := 1e9                    # how far from the picture that was wanted: over 100, something is in the way


## The scene to show: the one the player always wants, or the one that suits the clock on their wall.
static func choose() -> String:
	if GameState.title_scene > 0:
		return SCENES.keys()[GameState.title_scene - 1]
	return "day" if GameState.automated else by_clock(Time.get_time_dict_from_system().hour)


static func by_clock(h: int) -> String:
	return "morning" if h >= 5 and h < 11 else ("day" if h >= 11 and h < 18 else "night")


## A signal that suits a scene. In the morning the street runs across the low sun, which then lights one side of it.
static func site(scene: String, all: Array) -> SignalSite:
	var fits := all.filter(func(s: SignalSite) -> bool: return s.d.district in SCENES[scene]["in"] and s.d.style != "span")
	if scene == "morning":
		var across := fits.filter(func(s: SignalSite) -> bool: return s.approaches.all(func(a: Dictionary) -> bool: return absf(a.heading[0]) < 0.6 or _far(s, a) > _near(s)))
		fits = across if not across.is_empty() else fits
	if fits.is_empty():
		fits = all.filter(func(s: SignalSite) -> bool: return s.d.district == "downtown" and s.d.style != "span")
	if fits.is_empty():
		return all[0]
	# A long street with a signal at every corner is the most there is to draw, so it is one of the shorter views.
	var seen := {}
	for s: SignalSite in fits:
		seen[s] = _ahead(s, all)
	fits.sort_custom(func(a: SignalSite, b: SignalSite) -> bool: return seen[a] < seen[b])
	return fits[Dice.city.randi() % maxi(1, fits.size() / 4)]


## How many other signals are in front of the truck there, half a kilometer out.
static func _ahead(s: SignalSite, all: Array) -> int:
	var near: Array = s.approaches.filter(func(a: Dictionary) -> bool: return _far(s, a) <= _near(s))
	var way := Vector3(near[0].heading[0], 0, near[0].heading[1])
	return all.filter(func(o: SignalSite) -> bool:
		var to := o.at - s.at
		return o != s and to.length() < 500.0 and to.normalized().dot(way) > 0.7).size()


## How far an approach is from the cabinet: the truck stands at the nearest.
static func _far(s: SignalSite, a: Dictionary) -> float:
	return Vector2(a.stop[0] - s.d.cabinet.p[0], a.stop[2] - s.d.cabinet.p[2]).length()


static func _near(s: SignalSite) -> float:
	return s.approaches.map(func(a: Dictionary) -> float: return _far(s, a)).min()


func _init(game: Game, s: SignalSite) -> void:
	if game == null:
		return
	var truck: Node3D = game.truck
	var where: Array = game.parking(s)
	where[0].y = game.main.world.ground(where[0], where[0].y, where[0].y + 3.0)
	game.truck.put(where[0], where[1])
	var ahead: Vector3 = where[1]
	var stands := []
	for z: float in [-2.4, 0.0, 2.4]:
		stands.append([where[0] - ahead * z, 1.25, true])
	game.main.traffic.obstacles = stands
	var cam: Camera3D = game.player.cam
	var size := cam.get_viewport().get_visible_rect().size
	var wide := tan(deg_to_rad(cam.fov) / 2.0) * size.x / maxf(size.y, 1.0)
	var space := truck.get_world_3d().direct_space_state
	var not_these: Array[RID] = []
	for q in truck.find_children("*", "CollisionObject3D", true, false) + [truck]:
		if q is CollisionObject3D:
			not_these.append((q as CollisionObject3D).get_rid())
	for back: float in BACK:
		for side: float in SIDE:
			frame(where[0], ahead, s.at, back, side, wide, func(from: Vector3, to: Vector3) -> bool:
				var ray := PhysicsRayQueryParameters3D.create(from, to, 3, not_these)
				ray.hit_from_inside = true
				return space.intersect_ray(ray).is_empty())


## Tries one place for the eye, and keeps it if the picture is better than the best so far.
func frame(at: Vector3, ahead: Vector3, signal_: Vector3, back: float, side: float, wide: float, clear: Callable) -> void:
	var right := ahead.cross(Vector3.UP)
	var from := at - ahead * back - right * side + Vector3.UP * UP
	var base := atan2(-ahead.x, -ahead.z)
	# How far right of straight ahead each of them is.
	var t := (at - from)
	var g := (signal_ - from)
	var a := atan2(t.dot(right), t.dot(ahead))
	var b := atan2(g.dot(right), g.dot(ahead))
	var left := atan(MIDDLE * wide) - (a + b) / 2.0
	var xa := tan(clampf(a + left, -1.4, 1.4)) / wide
	var xb := tan(clampf(b + left, -1.4, 1.4)) / wide
	var bad := absf(back - 13.0) * 0.02 + absf(side - 6.5) * 0.02
	bad += maxf(0.0, maxf(xa, xb) - 0.70) * 20.0 + maxf(0.0, 0.12 - minf(xa, xb)) * 20.0
	for to: Vector3 in [at + Vector3.UP * 1.6, at + ahead * 2.0 + Vector3.UP * 1.8, at - ahead * 2.6 + Vector3.UP * 1.2]:
		bad += 0.0 if clear.call(from, to) else 100.0
	bad += 0.0 if clear.call(from, from.lerp(signal_ + Vector3.UP * 5.5, 0.7)) else 30.0
	# Nothing right before the glass.
	for q: float in [-0.7, -0.2, 0.3, 0.8]:
		bad += 0.0 if clear.call(from, from + ahead.rotated(Vector3.UP, left - atan(q * wide)) * 7.0) else 40.0
	if bad < score:
		score = bad
		eye = from
		turn = base + left
		tip = deg_to_rad(-5.0)


## Where the camera is, with the slow drift of a held breath.
func at(t: float) -> Transform3D:
	var look := Basis(Vector3.UP, turn + sin(t * 2.6) * 0.022) * Basis(Vector3.RIGHT, tip + sin(t * 1.7) * 0.006)
	return Transform3D(look, eye + look.x * sin(t * 2.1) * 0.35)
