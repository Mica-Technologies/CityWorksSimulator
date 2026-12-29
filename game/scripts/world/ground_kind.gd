class_name GroundKind
extends RefCounted
## What lies under a wheel: a street, a gravel yard, a lawn, the woods' floor, the desert. It is read from the materials the
## builder laid down, one square metre at a time, while a square of the map is loaded.

enum {PAVED, GRAVEL, LAWN, EARTH, DESERT, SAND, SNOW}
const NAMES: Array[String] = ["pavement", "gravel", "lawn", "bare earth", "desert", "sand", "snow"]
## Roads, walks, curbs and lots. Whatever one of these touches counts as paved, so nobody parked at a curb is on the grass.
const HARD: Array[String] = ["asphalt", "concrete", "kerb", "tactile"]
const OVER := 24                      # metres past its own edge that a square tells of: a junction on the edge is one square's
const NONE := 255
const VERTS := 5.0                    # metres between the corners of the open ground (STEP of the builder)


## One byte to every square metre of a square of the map and of what it has beyond its edge. Runs on a worker thread.
static func of(f: PackFile, corner: Vector2, chunk: float) -> PackedByteArray:
	var n := int(chunk) + OVER * 2
	corner -= Vector2(OVER, OVER)
	var out := PackedByteArray()
	out.resize(n * n)
	out.fill(NONE)
	var dry := Scenery.dry()
	for s: Dictionary in f.head.surfaces:
		if s.mat != "ground":
			continue
		var a := f.arrays(s)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV2]
		var w := int(VERTS)
		for i in v.size():
			var kind := _open(uv[i], dry)
			var x0 := roundi(v[i].x - corner.x) - w / 2
			var z0 := roundi(v[i].z - corner.y) - w / 2
			for z in range(maxi(z0, OVER), mini(z0 + w, n - OVER)):
				for x in range(maxi(x0, OVER), mini(x0 + w, n - OVER)):
					out[z * n + x] = kind
	for s: Dictionary in f.head.surfaces:
		if s.mat == "grass":
			var a := f.arrays(s)
			var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV2]
			_lay(out, n, corner, a, LAWN if not dry or uv.size() > 0 and uv[0].x < -0.4 else GRAVEL)
	for s: Dictionary in f.head.surfaces:
		if s.mat in HARD:
			_lay(out, n, corner, f.arrays(s), PAVED)
	return out


## The two numbers the ground is drawn with, as land.gdshader reads them.
static func _open(uv: Vector2, dry: bool) -> int:
	if dry:
		if uv.x < -0.4:
			return LAWN               # watered
		if uv.y > 0.5 or uv.x < 0.4:
			return GRAVEL             # packed by those who work and live on it
		return SAND if uv.x > 0.93 else DESERT
	return GRAVEL if uv.y > 0.5 else (EARTH if uv.x > 0.5 else LAWN)


## What that says at a place `at` metres from the corner of the square, or NONE.
static func read(cells: PackedByteArray, at: Vector2, chunk: float) -> int:
	var n := int(chunk) + OVER * 2
	var x := floori(at.x) + OVER
	var z := floori(at.y) + OVER
	return cells[z * n + x] if x >= 0 and z >= 0 and x < n and z < n else NONE


static func _lay(out: PackedByteArray, n: int, corner: Vector2, a: Array, kind: int) -> void:
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	for i in range(0, ix.size(), 3):
		var t: Array[Vector2] = []
		for j in 3:
			t.append(Vector2(v[ix[i + j]].x, v[ix[i + j]].z) - corner)
		var z0 := maxi(floori(minf(t[0].y, minf(t[1].y, t[2].y))), 0)
		var z1 := mini(floori(maxf(t[0].y, maxf(t[1].y, t[2].y))), n - 1)
		for z in range(z0, z1 + 1):
			# How far the triangle reaches within this row.
			var lo := INF
			var hi := -INF
			for j in 3:
				var p := t[j]
				var q := t[(j + 1) % 3]
				if p.y > q.y:
					var h := p
					p = q
					q = h
				if q.y < z or p.y > z + 1:
					continue
				for y: float in [clampf(z, p.y, q.y), clampf(z + 1.0, p.y, q.y)]:
					var x := lerpf(p.x, q.x, (y - p.y) / (q.y - p.y)) if q.y > p.y else p.x
					lo = minf(lo, x)
					hi = maxf(hi, x)
				if q.y <= p.y:
					lo = minf(lo, q.x)
					hi = maxf(hi, q.x)
			for x in range(maxi(floori(lo), 0) if lo < INF else 0, (mini(floori(hi), n - 1) if hi > -INF else -1) + 1):
				out[z * n + x] = kind
