class_name Lay
extends MeshInstance3D
## A strip of one lane that is being paved, in squares of half a metre: what has been milled, swept, tacked and
## laid, how hot the mat is and how tightly it has been rolled.

const LONG := 34.0
const WIDE := 3.3
const N := 68
const M := 6
const FADE := 5.0                    # so many degrees colder, and it is drawn again
const COOL := 0.0030                # how fast a mat gives up its heat, a second
const LOOSE := 0.80

var milled := PackedFloat32Array()
var dust := PackedFloat32Array()
var tack := PackedFloat32Array()
var laid := PackedFloat32Array()
var heat := PackedFloat32Array()    # degrees Fahrenheit
var dens := PackedFloat32Array()    # of what it would weigh with no air in it
var torn := PackedFloat32Array()
var passes := PackedInt32Array()
var cold := PackedInt32Array()      # passes made when it was too cold to do any good
var cured := 0.0
var air := 60.0
var _a := ImageTexture.new()
var _b := ImageTexture.new()
var _mat := ShaderMaterial.new()
var _pts := PackedVector3Array()
var _cum := PackedFloat32Array()
var _s0 := 0.0
var _wait := 0.0
var _dirty := true
var _faded := 0.0                    # degrees the hottest of it has cooled since it was last drawn
var _y := PackedFloat32Array()


func setup(pts: PackedVector3Array, cum: PackedFloat32Array, s0: float, world: World, old := true) -> void:
	_pts = pts
	_cum = cum
	_s0 = s0
	milled.resize(N * M); dust.resize(N * M); tack.resize(N * M); laid.resize(N * M); heat.resize(N * M); dens.resize(N * M); torn.resize(N * M)
	passes.resize(N * M)
	cold.resize(N * M)
	if old:
		dust.fill(0.0)
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var idx := PackedInt32Array()
	for i in N + 1:
		for k in M + 1:
			var p := spot(float(i) / N * LONG, (float(k) / M - 0.5) * WIDE)
			p.y = world.ground(p, p.y, p.y + 1.5) + 0.018
			v.append(p)
			_y.append(p.y)
			uv.append(Vector2(float(k) / M, float(i) / N))
			uv2.append(Vector2((float(k) / M - 0.5) * WIDE, float(i) / N * LONG))
	for i in N:
		for k in M:
			var o := i * (M + 1) + k
			idx.append_array([o, o + M + 1, o + 1, o + 1, o + M + 1, o + M + 2])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in v.size():
		st.set_uv(uv[i])
		st.set_uv2(uv2[i])
		st.set_smooth_group(0)
		st.add_vertex(v[i])
	for i in idx:
		st.add_index(i)
	st.generate_normals()
	mesh = st.commit()
	# Whichever way the strip runs, its faces look up.
	_mat.shader = load("res://shaders/mat.gdshader")
	material_override = _mat
	extra_cull_margin = 1.0
	_paint()


## A place on the strip: `s` along it the way the traffic goes, `x` to the right of its middle.
func spot(s: float, x: float) -> Vector3:
	var a: Array = Traffic.along(_pts, _cum, clampf(_s0 + s, 0.1, _cum[-1] - 0.1))
	var d: Vector3 = a[1]
	d.y = 0.0
	d = d.normalized()
	return a[0] + d.cross(Vector3.UP) * x


func heading(s: float) -> Vector3:
	var d: Vector3 = spot(s + 0.5, 0.0) - spot(s - 0.5, 0.0)
	return d.normalized()


## Where a point of the street is on the strip.
func find(p: Vector3) -> Vector2:
	var best := INF
	var out := Vector2(-99, -99)
	for i in N + 1:
		var s := float(i) / N * LONG
		var c := spot(s, 0.0)
		var d := Vector2(c.x - p.x, c.z - p.z).length_squared()
		if d < best:
			best = d
			var h := heading(s)
			var g := p - c
			out = Vector2(s + g.dot(h), g.dot(h.cross(Vector3.UP)))
	return out


func cell(s: float, x: float) -> int:
	var i := floori(s / LONG * N)
	var k := floori((x / WIDE + 0.5) * M)
	return -1 if i < 0 or k < 0 or i >= N or k >= M else i * M + k


## Calls `f` for every square a tool passes over, going from s0 to s1.
func over(s0: float, s1: float, x: float, w: float, f: Callable) -> void:
	var i0 := floori(s0 / LONG * N)
	var i1 := floori(s1 / LONG * N)
	if i0 == i1:
		return
	var step := 1 if i1 > i0 else -1
	for i in range(i0 + step, i1 + step, step):
		if i < 0 or i >= N:
			continue
		for k in M:
			var c := (k + 0.5) / M * WIDE - WIDE / 2.0
			if absf(c - x) <= w / 2.0 + 0.05:
				f.call(i * M + k)
	_dirty = true


func mill(c: int) -> void:
	milled[c] = 1.0
	dust[c] = 1.0
	tack[c] = 0.0


func sweep(c: int) -> void:
	dust[c] = 0.0


func spray(c: int) -> void:
	tack[c] = minf(1.0, tack[c] + 0.8)
	cured = 0.0


func pave(c: int, temp: float, rough: float) -> void:
	laid[c] = 1.0
	heat[c] = temp
	dens[c] = LOOSE - 0.03 * rough
	torn[c] = rough


## One pass of a roller. Hot mix gives way; cold mix only breaks its stones.
func press(c: int, wet: bool) -> void:
	if laid[c] < 0.5:
		return
	passes[c] += 1
	var k := 0.42 if heat[c] > 220.0 else (0.20 if heat[c] > 175.0 else 0.02)
	if heat[c] <= 175.0:
		cold[c] += 1
	dens[c] += (0.985 - dens[c]) * k
	if not wet and heat[c] > 160.0:
		torn[c] = minf(1.0, torn[c] + 0.5)


func share(l: PackedFloat32Array, over_: float) -> float:
	return share_of(l, over_)


static func share_of(l: PackedFloat32Array, over_: float) -> float:
	var n := 0
	for q in l:
		if q > over_:
			n += 1
	return float(n) / l.size()


func rolled(times := 2) -> float:
	var n := 0
	for q in passes:
		if q >= times:
			n += 1
	return float(n) / passes.size()


## How much of it is as tight as it should be: 92 to 97 percent.
func good() -> float:
	var n := 0
	for d in dens:
		if d >= 0.92 and d <= 0.97:
			n += 1
	return float(n) / dens.size()


func fill(l: PackedFloat32Array, v: float) -> void:
	l.fill(v)
	_dirty = true


func _process(delta: float) -> void:
	cured = minf(1.0, cured + delta / 14.0) if share(tack, 0.5) > 0.5 else 0.0
	_mat.set_shader_parameter("cured", smoothstep(0.2, 1.0, cured))
	_wait += delta
	if _wait < 0.12:
		return
	var gone := _wait                # a little more than that, and the more the slower the frames come
	_wait = 0.0
	var keep := exp(-COOL * gone)
	var most := 0.0
	for c in heat.size():
		if laid[c] > 0.5:
			var over_ := heat[c] - air
			most = maxf(most, over_)
			heat[c] = air + over_ * keep
	_faded += most * (1.0 - keep)
	if _dirty or _faded > FADE:
		_paint()


func _paint() -> void:
	_dirty = false
	_faded = 0.0
	var a := PackedByteArray()
	var b := PackedByteArray()
	a.resize(N * M * 4)
	b.resize(N * M * 4)
	for c in N * M:
		a[c * 4] = int(milled[c] * 255.0)
		a[c * 4 + 1] = int(dust[c] * 255.0)
		a[c * 4 + 2] = int(tack[c] * 255.0)
		a[c * 4 + 3] = int(laid[c] * 255.0)
		b[c * 4] = int(clampf((dens[c] - 0.7) / 0.3, 0.0, 1.0) * 255.0)
		b[c * 4 + 1] = int(clampf(heat[c] / 350.0, 0.0, 1.0) * 255.0)
		b[c * 4 + 2] = int((clampf(0.60 - (dens[c] - 0.77) * 1.9, 0.12, 0.6) if laid[c] > 0.5 else 0.0) * 255.0)
		b[c * 4 + 3] = int(torn[c] * 255.0)
	for q: Array in [[_a, a, "state"], [_b, b, "feel"]]:
		var im := Image.create_from_data(M, N, false, Image.FORMAT_RGBA8, q[1])
		if (q[0] as ImageTexture).get_width() == M:
			(q[0] as ImageTexture).update(im)
		else:
			(q[0] as ImageTexture).set_image(im)
			_mat.set_shader_parameter(q[2], q[0])
