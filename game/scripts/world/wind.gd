class_name Wind
extends Node
## The wind over the city, and what swings in it. Wind.gdshaderinc moves it: a head on a span wire knows where it hangs, and
## the graphics chip does the rest. This says once a frame how hard it blows and which way. The time in it is the city's
## clock, so that a head is at the same point of its swing on every player's screen.
##
## To let something swing that is a node of its own and hangs from its origin, call `swing` once when it is all there.

## By SkyDome's weather, 0 to 1.
const FORCE := [0.12, 0.22, 0.50, 1.0]
const SNOW := 0.25                      # more in heavy snow
const CALM := 0.12                      # and no more than this for whoever asked for a steady view
const AGAIN := 600.0                    # as in wind.gdshaderinc
const TIED := 0.4                       # how freely heads swing that have a tether below them
## Nobody is this near a head, m, who is not up beside it.
const NEAR := 4.0
const GROUP := &"hung"
const FORMAT := (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT) | (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM2_SHIFT)

static var on := true                   # off for comparing what it costs: --still=1
static var people: Array[Vector3] = []  # where the players are
static var force := 0.12
static var time := 0.0                  # within the ten minutes
static var way := Vector2.RIGHT         # which way it blows: x and z

var sky: SkyDome
var _look := 0.0
var _new := true


func _init(of: SkyDome) -> void:
	sky = of
	on = not GameState.args.has("still")


func _process(delta: float) -> void:
	var goal := strength(sky.weather, sky.snowing)
	force = goal if _new else move_toward(force, goal, delta * 0.03)
	var now := fposmod(sky.hour * 3600.0, AGAIN)
	var off := wrapf(now - time - delta, -AGAIN / 2.0, AGAIN / 2.0)
	# The clock goes in steps of a tenth of a second.
	time = now if _new or absf(off) > 2.0 else fposmod(time + delta + off * minf(1.0, delta * 0.5), AGAIN)
	way = Vector2.from_angle(0.45 + 0.6 * sin(sky.hour * TAU / 24.0 * 3.0))
	_new = false
	send()
	_hold(delta)


static func strength(weather: int, snowing: float) -> float:
	var f: float = minf(FORCE[weather] + SNOW * snowing, 1.0)
	return minf(f, CALM) if GameState.steady_view else f


static func send() -> void:
	RenderingServer.global_shader_parameter_set("wind", Vector4(way.x, way.y, force, time))


## Goes to what the weather is now at once, and to a moment of the ten minutes if there is one: for pictures and tests.
func settle(at := -1.0) -> void:
	_new = true
	_process(0.0)
	if at >= 0.0:
		time = fposmod(at, AGAIN)
		send()


## What somebody works on hangs still, and all else on its wire: it comes to rest while they come up.
func _hold(delta: float) -> void:
	_look -= delta
	if _look > 0.0:
		return
	_look = 0.05
	for m: MeshInstance3D in get_tree().get_nodes_in_group(GROUP):
		var heads: PackedVector3Array = m.get_meta(GROUP)
		var goal := 0.0
		for p in people:
			for h in heads:
				if h.distance_squared_to(p) < NEAR * NEAR:
					goal = 1.0
		var is_: float = m.get_meta(&"held", 0.0)
		if is_ != goal:
			is_ = move_toward(is_, goal, 0.05 / 1.5)
			m.set_meta(&"held", is_)
			m.set_instance_shader_parameter(&"held", smoothstep(0.0, 1.0, is_))


# ---------------------------------------------------------------- what swings

## Lets a node swing about its own origin with all the meshes under it. `drop`: from there down to the middle of what hangs.
## `number` is any that is always the same for it. `heads`: where in the world somebody would work on it.
static func swing(n: Node3D, drop: float, number: int, heads: PackedVector3Array, freely := 1.0) -> void:
	for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		var over := m.material_override as ShaderMaterial
		if over:
			if not over.shader.resource_path.ends_with("_hung.gdshader"):
				over.shader = load(over.shader.resource_path.replace(".gdshader", "_hung.gdshader"))
		else:
			for i in m.mesh.get_surface_count():
				m.set_surface_override_material(i, moving(m.mesh.surface_get_material(i)))
		m.set_instance_shader_parameter(&"hang", Vector4(drop, phase("%d hangs" % number), freely, 0.0))
		watch(m, heads)


## The same for what hangs from a wire that moves: `beat` is where in its swing the wire is, `give` how much of its bounce there is there.
static func swing_on_wire(n: Node3D, drop: float, beat: float, heads: PackedVector3Array, freely: float, give: float) -> void:
	swing(n, drop, 0, heads, freely)
	for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		m.set_instance_shader_parameter(&"hang", Vector4(drop, beat, freely, give))


## A mesh that swings: it is not left out of the picture for being out of its place, and keeps still for whoever works on it.
static func watch(m: MeshInstance3D, heads: PackedVector3Array) -> void:
	m.extra_cull_margin = 1.2
	m.set_meta(GROUP, heads)
	m.add_to_group(GROUP)


static func phase(words: String) -> float:
	return (hash(words) % 1000) / 1000.0


static var _moving := {}

## The material for the same thing when it swings.
static func moving(m: Material) -> Material:
	if _moving.has(m):
		return _moving[m]
	var out := ShaderMaterial.new()
	if m is ShaderMaterial:
		var path: String = m.shader.resource_path
		out = m if path.ends_with("_hung.gdshader") else m.duplicate()
		if out != m:
			out.shader = load(path.replace(".gdshader", "_hung.gdshader"))
	else:
		var s := m as StandardMaterial3D
		out.shader = load("res://shaders/hung.gdshader")
		out.set_shader_parameter("color", s.albedo_color)
		out.set_shader_parameter("metal", s.metallic)
		out.set_shader_parameter("shine", s.metallic_specular)
		out.set_shader_parameter("roughness_", s.roughness)
		if s.albedo_texture:
			out.set_shader_parameter("grain", s.albedo_texture)
		if s.roughness_texture:
			out.set_shader_parameter("dull", s.roughness_texture)
	_moving[m] = out
	return out


## Hangs surfaces, as Hardware.surfaces has them, from `pivot`. `how`: as CUSTOM2 in wind.gdshaderinc. On any thread.
static func hung(surfaces: Array, pivot: Vector3, drop: float, how: Vector4) -> Array:
	if not on:
		return surfaces
	for q: Array in surfaces:
		stamp(q[1], pivot, drop, how)
		q[0] += "~"
	return surfaces


static func stamp(arrays: Array, pivot: Vector3, drop: float, how: Vector4) -> void:
	var n: int = arrays[Mesh.ARRAY_VERTEX].size()
	var a := PackedFloat32Array([pivot.x, pivot.y, pivot.z, drop])
	var b := PackedFloat32Array([how.x, how.y, how.z, how.w])
	arrays[Mesh.ARRAY_CUSTOM1] = _times(a, n)
	arrays[Mesh.ARRAY_CUSTOM2] = _times(b, n)


static func _times(one: PackedFloat32Array, n: int) -> PackedFloat32Array:
	var out := one.duplicate()
	while out.size() < n * 4:
		out.append_array(out)
	out.resize(n * 4)
	return out


## The same for a wire: `of` gives [pivot, drop, how] for each corner.
static func strung(surfaces: Array, of: Callable) -> Array:
	if not on:
		return surfaces
	for q: Array in surfaces:
		var a := PackedFloat32Array()
		var b := PackedFloat32Array()
		for v: Vector3 in q[1][Mesh.ARRAY_VERTEX]:
			var w: Array = of.call(v)
			a.append_array([w[0].x, w[0].y, w[0].z, w[1]])
			b.append_array([w[2].x, w[2].y, w[2].z, w[2].w])
		q[1][Mesh.ARRAY_CUSTOM1] = a
		q[1][Mesh.ARRAY_CUSTOM2] = b
		q[0] += "~"
	return surfaces


## How far something leans at a moment, in radians: along the wind and across it. The sums of wind.gdshaderinc.
static func tilt(place: Vector3, drop: float, freely: float, at_phase: float, f: float, t: float, w := Vector2.RIGHT) -> Vector2:
	var often := func(times: float) -> float: return TAU * times * t / AGAIN
	var gust := gusts(place, t, w)
	var swing_ := 0.012 + 0.075 * f * (0.4 + 0.6 * gust)
	var beat := floorf(AGAIN / (TAU * sqrt(maxf(drop, 0.3) / 9.81)) + 0.5)
	return Vector2(f * (0.02 + 0.16 * gust * f) + swing_ * sin(often.call(beat) + TAU * at_phase), 0.6 * swing_ * sin(often.call(beat + 7.0) + TAU * at_phase * 3.0)) * freely


## Where a corner at `v` is at a moment that hangs from `pivot`, all of it in the world: `blow` of wind.gdshaderinc.
static func moved(v: Vector3, pivot: Vector3, drop: float, how: Vector4, f: float, t: float, w := Vector2.RIGHT) -> Vector3:
	var lean := tilt(pivot, drop, how.y, how.z, f, t, w)
	var way_ := Vector3(w.x, 0, w.y)
	var push := way_ * lean.x + Vector3(-w.y, 0, w.x) * lean.y
	var often := func(times: float) -> float: return TAU * times * t / AGAIN
	var gust := gusts(pivot, t, w)
	if push.length() > 0.00001:
		v = pivot + (v - pivot).rotated(push.normalized().cross(Vector3.UP), push.length())
	return v + (way_ * f * (0.02 + 0.10 * gust) + Vector3(0, (0.004 + 0.035 * f * (0.4 + 0.6 * gust)) * sin(often.call(437.0) + TAU * how.w), 0)) * how.x


static func gusts(place: Vector3, t: float, w: Vector2) -> float:
	var often := func(times: float) -> float: return TAU * times * t / AGAIN
	var far := Vector2(place.x, place.z).dot(w)
	return clampf(0.45 + 0.30 * sin(often.call(29.0) - far * 0.021) + 0.20 * sin(often.call(67.0) - far * 0.043 + 1.7) + 0.15 * sin(often.call(131.0) - far * 0.08 + 0.6), 0.0, 1.0)
