class_name Roadside
extends RefCounted
## What a signal technician is sent to besides signals: flashers over STOP signs, the beacons of a
## school zone, STOP signs with lights of their own, and crossings with rapid beacons. Jobs, the
## walk-through, the map, a save and other players' computers ask here, and no kind of place by name. For another sort of place,
## write its jobs like these and put it in `sorts`.
##
## A place has `id` (a number of its own among all places), `at`, `d` (with `name`, and `approaches` and `poles` to park by),
## `notes`, `state` (what differs from how the map has it), `fine()` and `fits(state)`.
## Its jobs have KINDS, CAUSES and TELLS as Jobs has them, and
##   PLACE                         what a step of the walk-through calls it: "fl" in "fl:door"
##   places() -> Node              what has all of them: `list`, find(id), put(place, state), table() for the Ledger, and `done`
##   owns(place), suits(kind, place), group(place) (all that one call is about), ready(place) (whether a call can begin there)
##   inject(j, rng), heal(place), truth(j) (the real cause), choices(j, rng), checks(j, ok), watch(j, ok, delta) -> ok
##   steps(coach), point(j, name) -> where that is, or null
##   box(place) -> where one works at it, note(place) -> what the work order adds, about(place) -> what the map says of it, COLOR of it there

static func sorts() -> Array:
	return [FlasherJobs, SchoolJobs, StopJobs, CrossingJobs]


static func main() -> Node3D:
	return Party.game.main if is_instance_valid(Party.game) else null


## The jobs of the sort of place that has this kind of call, or null.
static func of_kind(kind: Variant) -> Variant:
	for q: Variant in sorts():
		if q.KINDS.has(kind):
			return q
	return null


## The same by the place. Null for a signal.
static func of(place: Variant) -> Variant:
	for q: Variant in sorts():
		if place != null and q.owns(place):
			return q
	return null


## KINDS, CAUSES or TELLS of all of them, or of the kinds that this map has a place for.
static func all(what: String, here := false) -> Dictionary:
	var out := {}
	for q: Variant in sorts():
		if not here or not of_sort(q).is_empty():
			for k: String in q.get_script_constant_map()[what]:
				if not here or not fit_for(k).is_empty():
					out[k] = q.get_script_constant_map()[what][k]
	return out


static func of_sort(q: Variant) -> Array:
	return q.places().list if main() and q.places() else []


## Every such place on this map.
static func places() -> Array:
	var out := []
	for q: Variant in sorts():
		out.append_array(of_sort(q))
	return out


static func find(id: int) -> Variant:
	for q: Variant in sorts() if main() else []:
		var p: Variant = q.places().find(id)
		if p != null:
			return p
	return null


static func put(place: Variant, state: Dictionary) -> void:
	of(place).places().put(place, state)


## Those of a kind of call that could have it now, by `also` if that is given.
static func fit_for(kind: String, also := Callable()) -> Array:
	var q: Variant = of_kind(kind)
	return of_sort(q).filter(func(p: Variant) -> bool: return q.suits(kind, p) and (not also.is_valid() or also.call(p)))


static func nearest(kind: String, to: Vector3) -> Variant:
	var best: Variant = null
	for p: Variant in fit_for(kind):
		if best == null or p.at.distance_squared_to(to) < best.at.distance_squared_to(to):
			best = p
	return best


## Whether somebody is sent there already, or something is wrong there that nobody has called about.
static func busy(place: Variant, jobs: Array) -> bool:
	var q: Variant = of(place)
	var all_: Array = q.group(place)
	return not q.ready(place) or jobs.any(func(j: Dictionary) -> bool: return j.get("site") != null and j.site in all_)
