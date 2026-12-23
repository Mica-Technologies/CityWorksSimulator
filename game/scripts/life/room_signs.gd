class_name RoomSigns
extends RefCounted
## The small signs beside doors: room names and numbers, restroom figures, stair letters and
## "Employees only". They come from the rooms' names; a room's `sign` in the map overrides the
## words ("" for none, "TOP|SMALL LINE" for two lines).

## Rooms the public has no business in.
const STAFF := ["kitchen", "front office", "storage", "laundry", "electrical", "riser", "mechanical", "custodian", "it room",
	"fire command", "warehouse", "mail room", "manager", "back office", "employee"]
const HEIGHT := 1.52
const RAISED := 0.0012

var builder: MapBuilder
var placed: Array = []      # {"room", "text", "at"}: for the self-test


func _init(b: MapBuilder) -> void:
	builder = b


## What a room's sign says: {"big", "small", "figure"}, or empty for a room without one.
static func words(room: Dictionary) -> Dictionary:
	var name: String = room.get("name", "")
	if room.has("sign"):
		if String(room.sign) == "":
			return {}
		var parts := String(room.sign).split("|")
		return {"big": parts[0], "small": parts[1] if parts.size() > 1 else "", "figure": ""}
	var low := name.to_lower()
	if low.contains("restroom"):
		var who := "women" if low.contains("women") or low.contains("girl") else ("men" if low.contains("men") or low.contains("boy") else "both")
		return {"big": {"women": "GIRLS" if low.contains("girl") else "WOMEN", "men": "BOYS" if low.contains("boy") else "MEN", "both": "RESTROOM"}[who],
			"small": "", "figure": who}
	var parts := name.split(" ")
	var last := parts[-1]
	if low.begins_with("stair") and parts.size() >= 4:
		return {"big": "STAIR " + parts[1], "small": "FLOOR " + last, "figure": ""}
	if parts.size() > 1 and last.length() >= 3 and last.is_valid_int():
		return {"big": last, "small": "" if low.begins_with("guest") else " ".join(parts.slice(0, -1)).to_upper(), "figure": ""}
	# A plain digit at the end only tells the storeys' rooms apart.
	if parts.size() > 1 and last.length() <= 2 and last[0].is_valid_int():
		name = " ".join(parts.slice(0, -1))
	if low.begins_with("front office"):
		name = "Office"
	return {"big": name.to_upper(), "small": "EMPLOYEES ONLY" if STAFF.any(func(s): return low.contains(s)) else "", "figure": ""}


## Puts up the sign for one doorway. `into` is the room it belongs to; the sign hangs outside it,
## on the side `n` points to, beside the door's handle.
func beside(mid: Vector2, dir: Vector2, n: Vector2, half_w: float, t: float, y: float, top: float, wall_from: float, wall_to: float, into: Dictionary) -> void:
	var w := words(into)
	if w.is_empty():
		return
	var size := _size(w)
	var h := y + HEIGHT
	var gap := half_w + 0.10 + size.x / 2.0
	for s: float in [1.0, -1.0]:
		# Is there wall for it on this side of the door, with nothing else on it?
		if gap + size.x / 2.0 + 0.03 > (wall_to if s > 0.0 else wall_from):
			continue
		var p := mid + dir * gap * s + n * (t / 2.0)
		if _free(Vector3(p.x, h, p.y), size):
			_hang(w, size, Vector3(p.x, h, p.y), n)
			return
	var p := mid + n * (t / 2.0)
	if _free(Vector3(p.x, y + top + 0.09 + size.y / 2.0, p.y), size):
		_hang(w, size, Vector3(p.x, y + top + 0.09 + size.y / 2.0, p.y), n)


func _free(at: Vector3, size: Vector2) -> bool:
	for d in builder.map.get("devices", []):
		var q := Vector3(d.at[0], d.at[1], d.at[2])
		if absf(q.y - at.y) < size.y / 2.0 + 0.28 and Vector2(q.x - at.x, q.z - at.z).length() < size.x / 2.0 + 0.28:
			return false
	for p in builder.map.get("props", []):
		var b: Array = p.box
		var lo := Vector3(minf(b[0], b[3]), minf(b[1], b[4]), minf(b[2], b[5])) - Vector3(0.12, 0, 0.12)
		var hi := Vector3(maxf(b[0], b[3]), maxf(b[1], b[4]), maxf(b[2], b[5])) + Vector3(0.12, 0, 0.12)
		if AABB(lo, hi - lo).intersects(AABB(at - Vector3(size.x, size.y, size.x) / 2.0, Vector3(size.x, size.y, size.x))):
			return false
	return true


static func _size(w: Dictionary) -> Vector2:
	if w.figure != "":
		return Vector2(0.20, 0.27)
	var cap := _cap(w)
	return Vector2(maxf(0.20, maxf(w.big.length() * cap * 0.86, w.small.length() * 0.020 * 0.86) + 0.05), 0.12 if w.small == "" else 0.16)


## The big line's letters: numbers are larger than words.
static func _cap(w: Dictionary) -> float:
	return 0.058 if String(w.big).is_valid_int() else 0.033


func _hang(w: Dictionary, size: Vector2, at: Vector3, n: Vector2) -> void:
	var key := "sign %s|%s|%s" % [w.big, w.small, w.figure]
	if not builder._models.has(key):
		var k := Props.Parts.new()
		var hx := size.x / 2.0
		var hy := size.y / 2.0
		k.box("sign_edge", Vector3(-hx, -hy, -0.005), Vector3(hx, hy, 0.0), 0.002)
		k.box("sign", Vector3(-hx + 0.005, -hy + 0.005, -0.0065), Vector3(hx - 0.005, hy - 0.005, -0.004), 0.0)
		var big_y := 0.0 if w.small == "" else 0.02
		if w.figure != "":
			big_y = -hy + 0.036
			if w.figure == "both":
				_figure(k, "men", Vector2(0.045, 0.03))
				_figure(k, "women", Vector2(-0.045, 0.03))
			else:
				_figure(k, w.figure, Vector2(0, 0.03))
		var m := k.mesh(builder)
		var white := Props.material("sign_text", builder)
		Remodel._text(m, w.big, _cap(w) if w.figure == "" else 0.024, Vector3(0, big_y, -0.0066), white, RAISED)
		if w.small != "":
			Remodel._text(m, w.small, 0.020, Vector3(0, -hy + 0.034, -0.0066), white, RAISED)
		builder._models[key] = m
	var mi := MeshInstance3D.new()
	mi.mesh = builder._models[key]
	mi.position = at + Vector3(n.x, 0, n.y) * 0.0015
	mi.rotation.y = atan2(-n.x, -n.y)   # its face is -Z
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 30.0
	mi.add_to_group("room_signs")
	builder.root.add_child(mi)
	placed.append({"text": w.big, "small": w.small, "at": at})


## The restroom figures: a head, and a body in trousers or a dress. Drawn about `c`.
static func _figure(k: Props.Parts, who: String, c: Vector2) -> void:
	const Z := -0.0076
	var head := PackedVector2Array()
	for i in 20:
		head.append(c + Vector2(0, 0.066) + Vector2.from_angle(TAU * i / 20.0) * 0.0125)
	k.flat("sign_text", head, Z)
	var half: Array
	if who == "women":
		half = [[0.0, 0.050], [0.016, 0.050], [0.022, 0.044], [0.036, 0.006], [0.028, 0.003], [0.017, 0.032], [0.030, -0.022], [0.016, -0.022], [0.016, -0.066], [0.004, -0.066], [0.004, -0.022], [0.0, -0.022]]
	else:
		half = [[0.0, 0.050], [0.022, 0.050], [0.029, 0.043], [0.029, -0.006], [0.021, -0.006], [0.021, 0.032], [0.018, 0.032], [0.018, -0.066], [0.003, -0.066], [0.003, -0.012], [0.0, -0.012]]
	var body := PackedVector2Array()
	for p in half:
		body.append(c + Vector2(p[0], p[1]))
	for i in range(half.size() - 1, -1, -1):
		if half[i][0] > 0.0:
			body.append(c + Vector2(-half[i][0], half[i][1]))
	k.flat("sign_text", body, Z)
