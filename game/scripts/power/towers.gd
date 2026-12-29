class_name Towers
extends Node3D
## The big lines out in the open, where a map has them (`towers` in grid.json, from tools/world/towers.mjs): several side by side,
## each with towers of its own. They are seen from kilometers away, much farther than the squares of the map are drawn in full, so
## they do not belong to those. A tower is a model as long as it is near; farther off it is a web of thin strips, one to each bar,
## which cover as much of a pixel as the bar is thick. So it fades in the distance as real ones do, and nothing in it flickers.

## To where the models are drawn, by the setting for detail; the web from there on. In full only from very near.
const SOLID: Array[float] = [90.0, 230.0, 340.0]
const FULL: Array[float] = [0.0, 50.0, 75.0]
## To where their wires are drawn.
const WIRES: Array[float] = [900.0, 1700.0, 2800.0]
## And the webs: as far as the haze lets one see, but on the lowest setting not so far.
const WEBS: Array[float] = [1500.0, 4000.0, 0.0]
const SPANS := 3                    # to a mesh of wires

var world: World
var _webs := {}                     # kind -> the mesh for far off
var _dressed := -1                  # the setting that the distances are for
var _trims := {}                    # kind -> its thin wires, or null


func _ready() -> void:
	name = "Towers"
	var d := world.grid.towers
	for k: int in d.kinds.size():
		var kind: Dictionary = d.kinds[k]
		var web := PowerGrid.Strands.new()
		for i in range(0, kind.web.size(), 7):
			var q: Array = kind.web.slice(i, i + 7)
			web.add(PackedVector3Array([Vector3(q[0], q[1], q[2]), Vector3(q[3], q[4], q[5])]), q[6], int(kind.tone))
		_webs[k] = web.mesh()
		var trim := PowerGrid.Strands.new()
		for t: Array in kind.get("trim", []):
			var pts := PackedVector3Array()
			for i in range(2, t.size(), 3):
				pts.append(Vector3(t[i], t[i + 1], t[i + 2]))
			trim.add(pts, t[0], int(t[1]))
		_trims[k] = trim.mesh()
	for l: Dictionary in d.lines:
		for i in range(0, l.at.size(), 6):
			_tower(_stand(l, i), int(l.at[i + 5]))
		for i in range(0, l.at.size() - 6, 6 * SPANS):
			_wires(l, i, mini(i + 6 * SPANS, l.at.size() - 6))
	dress()


## Where one stands. The poles of an old line do not all stand up straight any more, and their wires go with them.
func _stand(l: Dictionary, i: int) -> Transform3D:
	var at := Transform3D(Basis.looking_at(Vector3(l.at[i + 3], 0, l.at[i + 4]), Vector3.UP), Vector3(l.at[i], l.at[i + 1], l.at[i + 2]))
	if world.grid.towers.kinds[int(l.at[i + 5])].name == "tower_old":
		at.basis = at.basis * Basis(Vector3.RIGHT, 0.055 * sin(i * 1.7)) * Basis(Vector3.BACK, 0.035 * sin(i * 0.9))
	return at


func _tower(at: Transform3D, k: int) -> void:
	var name_: String = world.grid.towers.kinds[k].name
	for q: Array in [["full", world._prefabs.get(name_ + "~near")], ["solid", world._prefabs.get(name_)], ["trim", _trims[k]], ["web", _webs[k]]]:
		if q[1] == null:
			continue
		var m := MeshInstance3D.new()
		m.mesh = q[1]
		m.transform = at
		m.set_meta("what", q[0])
		if q[0] in ["web", "trim"]:
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(m)


## From each to the next, all in one mesh about its own middle.
func _wires(l: Dictionary, from: int, to: int) -> void:
	var s := PowerGrid.Strands.new()
	var mid := Vector3(l.at[from], l.at[from + 1], l.at[from + 2]).lerp(Vector3(l.at[to], l.at[to + 1], l.at[to + 2]), 0.5)
	var twin: float = l.get("twin", 0.0)
	for i in range(from, to, 6):
		var a := _stand(l, i)
		var b := _stand(l, i + 6)
		a.origin -= mid
		b.origin -= mid
		var p: Dictionary = world.grid.towers.kinds[int(l.at[i + 5])]
		var q: Dictionary = world.grid.towers.kinds[int(l.at[i + 11])]
		var into: Array = q.get("back", q.hooks)
		for n in mini(p.hooks.size(), into.size()):
			for side: float in ([-0.5, 0.5] if twin > 0.0 else [0.0]):
				var u := a * (_v(p.hooks[n]) + Vector3(0, 0, side * twin))
				var v := b * (_v(into[n]) + Vector3(0, 0, side * twin))
				PowerGrid._wire(s, u, v, deep(u.distance_to(v)), l.w, PowerGrid.BARE, 14)
		for n in mini(p.peaks.size(), q.peaks.size()):
			var u := a * _v(p.peaks[n])
			var v := b * _v(q.peaks[n])
			PowerGrid._wire(s, u, v, deep(u.distance_to(v)) * 0.75, 0.007, PowerGrid.BARE, 12)
	var m := MeshInstance3D.new()
	m.mesh = s.mesh()
	m.position = mid
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.set_meta("what", "wires")
	add_child(m)


static func _v(p: Array) -> Vector3:
	return Vector3(p[0], p[1], p[2])


## How deep a wire of theirs hangs: the same sum as TOWER_SAG in tools/world/towers.mjs, which keeps it off everything below.
static func deep(l: float) -> float:
	return minf(0.000062 * l * l, 0.019 * l)


func _process(_delta: float) -> void:
	if _dressed != GameState.g_detail:
		dress()


## Puts the distances to the setting for detail.
func dress() -> void:
	_dressed = GameState.g_detail
	var g := clampi(GameState.g_detail, 0, 2)
	for m: MeshInstance3D in get_children():
		match m.get_meta("what"):
			"full":
				m.visible = FULL[g] > 0.0
				m.visibility_range_end = FULL[g]
			"solid":
				m.visibility_range_begin = FULL[g]
				m.visibility_range_end = SOLID[g]
			"trim":
				m.visibility_range_end = SOLID[g]
			"web":
				m.visibility_range_begin = SOLID[g]
				m.visibility_range_end = WEBS[g]
			"wires":
				m.visibility_range_end = WIRES[g]
