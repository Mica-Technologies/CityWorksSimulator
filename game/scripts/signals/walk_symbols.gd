class_name WalkSymbols
extends RefCounted
## The raised hand and the walking person of a pedestrian signal, the one source for whatever shows them: the signs over
## the push buttons are cut from these outlines, and the lit faces read them from symbols.png, where every point holds
## how far it is from the edge. Drawn after figure 4I-1 of the MUTCD, 11th edition: the thumb is to the right, and the
## person goes to the right. Two units tall about their own middle, y up.
##
## After a change here: `godot --headless --path game -s res://scripts/signals/walk_symbols_bake.gd`

const PICTURE := "res://textures/symbols.png"
## What the picture covers, in the units of the outlines, its size in points, and how much distance runs from black to
## white. lens.gdshader has the first and the last as well.
const COVERS := Vector2(1.5, 2.25)
const SIZE := Vector2i(128, 192)
const REACH := 1.0

static var _made := {}


## Closed outlines, going round to the left. The person's head is one by itself.
static func outlines(name_: String) -> Array[PackedVector2Array]:
	if not _made.has(name_):
		var out: Array[PackedVector2Array] = []
		if name_ == "hand":
			out.append(_hand())
		else:
			out.append(_round(Vector2(0.086, 0.854), 0.146, 0.0, TAU, 20, true))
			out.append(_body())
		_made[name_] = out
	return _made[name_]


## An arc about c, with or without its last point.
static func _round(c: Vector2, r: float, from: float, to: float, n: int, open := false) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in (n if open else n + 1):
		out.append(c + Vector2.from_angle(lerpf(from, to, float(i) / n)) * r)
	return out


## A curve that leaves a toward m and comes into b from it, without a itself.
static func _bend(a: Vector2, m: Vector2, b: Vector2, n: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in range(1, n + 1):
		var t := float(i) / n
		out.append(a.lerp(m, t).lerp(m.lerp(b, t), t))
	return out


static func _hand() -> PackedVector2Array:
	var o := PackedVector2Array([Vector2(-0.550, -1.0), Vector2(0.120, -1.0)])
	o.append_array(_bend(o[-1], Vector2(0.067, -0.940), Vector2(0.067, -0.885), 3))
	o.append(Vector2(0.067, -0.615))
	# The heel of the hand, and out along the thumb.
	o.append_array(_bend(o[-1], Vector2(0.067, -0.475), Vector2(0.255, -0.365), 5))
	o.append_array(_bend(o[-1], Vector2(0.420, -0.225), Vector2(0.648, 0.235), 7))
	o.append_array(_bend(o[-1], Vector2(0.500, 0.300), Vector2(0.415, 0.168), 5))
	o.append(Vector2(0.255, -0.063))
	o.append_array(_bend(o[-1], Vector2(0.190, -0.130), Vector2(0.177, -0.065), 3))
	# The forefinger, and the others with straight gaps between them.
	for f: Array in [[Vector2(0.071, 0.836), 0.0, -0.004], [Vector2(-0.133, 0.929), -0.049, -0.230], [Vector2(-0.342, 0.836), -0.262, -0.430], [Vector2(-0.553, 0.654), -0.457, 0.0]]:
		if f[1] != 0.0:
			o.append(Vector2(f[1], 0.162))
		o.append_array(_round(f[0], 0.071, 0.0, PI, 7))
		if f[2] != 0.0:
			o.append(Vector2(f[2], 0.162))
	# The side of the palm and in to the wrist.
	o.append(Vector2(-0.648, -0.260))
	o.append_array(_bend(o[-1], Vector2(-0.648, -0.400), Vector2(-0.580, -0.463), 4))
	o.append_array(_bend(o[-1], Vector2(-0.510, -0.520), Vector2(-0.510, -0.615), 4))
	o.append(Vector2(-0.510, -0.911))
	o.append_array(_bend(o[-1], Vector2(-0.510, -0.955), Vector2(-0.550, -1.0), 2))
	o.remove_at(o.size() - 1)
	return o


static func _body() -> PackedVector2Array:
	# Up the front from the crotch: the leg ahead, the arm ahead, and the chest.
	var o := PackedVector2Array([Vector2(-0.130, -0.292), Vector2(-0.006, -0.425), Vector2(0.170, -0.956), Vector2(0.334, -0.894), Vector2(0.184, -0.336), Vector2(0.011, -0.022),
		Vector2(0.077, 0.204), Vector2(0.148, 0.115), Vector2(0.480, 0.004), Vector2(0.529, 0.075), Vector2(0.223, 0.283)])
	o.append_array(_bend(o[-1], Vector2(0.142, 0.640), Vector2(-0.011, 0.681), 7))
	# Over the shoulder, down the arm behind and the back, and the leg behind.
	o.append_array(_bend(o[-1], Vector2(-0.145, 0.705), Vector2(-0.515, 0.425), 7))
	o.append_array(PackedVector2Array([Vector2(-0.515, -0.035), Vector2(-0.423, -0.018), Vector2(-0.387, 0.350), Vector2(-0.281, 0.372)]))
	o.append_array(_bend(o[-1], Vector2(-0.420, 0.040), Vector2(-0.343, -0.146), 7))
	o.append_array(PackedVector2Array([Vector2(-0.529, -0.912), Vector2(-0.400, -1.0)]))
	return o


## How far p is from the edge of a symbol, less than nothing inside it.
static func distance(name_: String, p: Vector2) -> float:
	var near := INF
	var inside := false
	for o in outlines(name_):
		for i in o.size():
			near = minf(near, p.distance_squared_to(Geometry2D.get_closest_point_to_segment(p, o[i], o[(i + 1) % o.size()])))
		inside = inside or Geometry2D.is_point_in_polygon(p, o)
	return -sqrt(near) if inside else sqrt(near)


## The picture: red the hand, green the person.
static func picture() -> Image:
	var im := Image.create_empty(SIZE.x, SIZE.y, false, Image.FORMAT_RGB8)
	for y in SIZE.y:
		for x in SIZE.x:
			var p := (Vector2(x + 0.5, SIZE.y - y - 0.5) / Vector2(SIZE) - Vector2(0.5, 0.5)) * COVERS
			im.set_pixel(x, y, Color(0.5 + distance("hand", p) / REACH, 0.5 + distance("walk", p) / REACH, 0.0))
	return im
