class_name RoamCrew
extends Crew
## Free roam: the city with no work in it. It answers to the names of a trade, so that whatever asks what the player does
## finds somebody else than the signal crew, with no calls. It is never on the list of trades and never has a career:
## `practice` stays on, which is what keeps saving, fuel, food and the storm duty off.

const ID := "roam"
const FAR := 400.0                  # metres: farther than this from any street there is nothing to go to
const HOURS := [["Morning", 8.0], ["Noon", 12.0], ["Evening", 18.5], ["Night", 22.5]]
const SKIES := ["Clear", "Cloudy", "Rain", "Thunderstorm", "Fog", "Snow"]
const GUIDE := [
	["Getting around", """Walk, take the bicycle or drive the city pickup. They wait side by side wherever you go.
{map} opens the map. Pick any spot on it and press Go there, and you, the pickup and the bicycle are all there at once. It takes no time off the clock.
If you'd rather drive or ride, press Show the way, and the small map takes you there turn by turn."""],
	["The bicycle", """{forward} pedals, {back} brakes, {left} and {right} steer, {run} pedals hard and {jump} brakes hard. {work} rings the bell and {use} gets off."""],
	["Time and weather", """Pick the time of day and the weather on their own page. The clock runs on from there, and after a while the weather changes by itself again."""],
	["No strings attached", """There are no calls, no marks and no bills. You don't get hungry and the tank stays full. Nothing you do here is saved, and your careers stay just as you left them."""],
]


var goal := {}                      # {name, at}: where they asked to be shown the way to


func _init() -> void:
	id = ID
	title = "Free roam"
	icon = "pin"
	company = "Free roam"
	channel = ""                    # nobody on the radio is talking to them
	vehicle = "pickup"
	tools = ["Hands", "", ""]
	guide = GUIDE
	practice = true
	pages = RoamPages.new()


## Nothing here runs by itself: there is no call to wait for.
func _wire() -> void:
	home = Maps.at("signals")
	set_process(false)
	helper.set_process(false)


func begin(_how: String) -> void:
	practice = true
	var bike: Usable = game.bikes.bike.use
	bike.second = Callable()         # no parts to carry
	bike.second_hint = ""


func tabs() -> Array:
	return ["Map", RoamPages.SKY, "Guide"]


## The city's pickup, with its work gear shut away.
func outfit() -> void:
	game.truck.be_pickup()
	for u: Usable in game.truck.bins + [game.truck._rear]:
		u.collision_layer = 0


## A map without the city's own yard still has a corner to start from.
func turn_up(_driven: bool) -> bool:
	if base() or not game.main.premises.places.is_empty():
		return false
	await game.arrive(game.signals.sites[0], false)
	return true


# ---------------------------------------------------------------- going places

## What is at a spot on the map: {name, at, go}, or {} when no street comes near it. `near` is how far off the mark a
## building or a signal may be, in metres.
func place(at: Vector3, near: float) -> Dictionary:
	for p: Premises.Place in game.main.premises.places:
		if p.gap(at) < near * 0.5:
			return {"name": p.d.name, "at": p.at(p.d.size[0] / 2.0, 0.0, p.d.size[1] / 2.0), "go": func() -> void: await game.visit(p, false)}
	var best: SignalSite = null
	for s: SignalSite in game.signals.corners:
		var d := Vector2(s.at.x - at.x, s.at.z - at.z).length()
		if d < near:
			near = d
			best = s
	if best:
		return {"name": best.d.name, "at": best.at, "go": func() -> void: await game.arrive(best, false)}
	var net: Dictionary = game.main.world.net
	var to := Vector2(at.x, at.z)
	var least := FAR
	var on := Vector2.ZERO
	var street := {}
	for e: Dictionary in net.edges:
		if e.cls == "ramp":
			continue
		var pts: Array = e.pts
		for i in range(0, pts.size() - 3, 2):
			var q := Geometry2D.get_closest_point_to_segment(to, Vector2(pts[i], pts[i + 1]), Vector2(pts[i + 2], pts[i + 3]))
			var d := q.distance_to(to)
			if d < least:
				least = d
				on = q
				street = e
	if street.is_empty():
		return {}
	var spot_ := Vector3(on.x, net.nodes[int(street.a)].p[1], on.y)
	var name_: String = street.name if str(street.get("name", "")) != "" else "This street"
	return {"name": name_, "at": spot_, "go": func() -> void: await game.reach(name_, spot_, false)}


## Goes there at once. The bicycle comes along, so that there is a choice wherever they are.
func jump(to: Dictionary) -> void:
	goal = {}
	await to.go.call()
	var ahead: Vector3 = -game.truck.global_basis.z
	game.bikes.leave_at(game.player.global_position + ahead * 1.6, ahead)


## They would rather go there themselves: the small map shows the way.
func lead(to: Dictionary) -> void:
	goal = {"name": to.name, "at": to.at}
	GameState.minimap = true
	game.hud._t = 0.0


func arrived() -> void:
	GameState.toast.emit("Here you are: %s." % goal.name, "good")
	goal = {}


# ---------------------------------------------------------------- the time and the weather

func set_hour(hour: float) -> void:
	game.signals.set_clock(hour * 3600.0)


func skies() -> Array:
	return SKIES if Maps.offers("snow") else SKIES.slice(0, 5)


func sky_now() -> String:
	var sky: SkyDome = game.main.sky
	return "Snow" if game.winter.on else ("Fog" if sky.fog_stays and sky.weather < SkyDome.RAIN else SKIES[sky.weather])


## It stays that way for as long as any weather does.
func set_sky(what: String) -> void:
	if what == "Snow":
		if not game.winter.on:
			game.winter.come()
	else:
		game.winter.end()
		game.main.sky.weather = SkyDome.CLOUDY if what == "Fog" else SKIES.find(what)
		game.main.sky.fog = 0.9 if what == "Fog" else 0.0
		game.main.sky.fog_stays = what == "Fog"
		game.main.sky.drizzle = false
	game._weather_t = Dice.city.randf_range(1500.0, 5000.0)
