class_name Loudness
extends RefCounted
## How loud every sound of the game is. Each belongs to a tier, and is turned up or down when it is made so that it is heard
## at its tier's level by somebody close to it. So a new sound needs a line in data/loudness.json, not a volume found by ear.
## docs/sound.md has the tiers, and sounds_test.gd measures all of them.

const FILE := "res://data/loudness.json"
const RATE := 22050.0

static var _read := {}


static func table() -> Dictionary:
	if _read.is_empty():
		_read = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	return _read


## What a sound's samples are multiplied by.
static func gain(key: String) -> float:
	var q: Array = table().sounds.get(key, [])
	return db_to_linear(q[1]) if q.size() > 1 else 1.0


## The level a sound should have, in dB, or 0 for one that has no tier.
static func due(key: String) -> float:
	var q: Array = table().sounds.get(key, [])
	return float(table().tiers.get(q[0], 0.0)) if q.size() > 1 else 0.0


# ---------------------------------------------------------------- to measure with

## The sound as an ear weighs it: two soft filters that take out what is low.
static func heard(x: PackedFloat32Array) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(x.size())
	var a := 0.0
	var b := 0.0
	var ka := 1.0 - exp(-TAU * 108.0 / RATE)
	var kb := 1.0 - exp(-TAU * 738.0 / RATE)
	for i in x.size():
		a += (x[i] - a) * ka
		var v := x[i] - a
		b += (v - b) * kb
		out[i] = (v - b) * 1.25
	return out


## The level of every stretch of so many seconds, in dB. A shorter sound is one stretch, with silence after it.
static func levels(x: PackedFloat32Array, secs: float) -> Array:
	var n := int(secs * RATE)
	var out := []
	for at in range(0, maxi(1, x.size() - n + 1), maxi(1, n / 2)):
		var sum := 0.0
		for i in mini(n, x.size() - at):
			sum += x[at + i] * x[at + i]
		out.append(10.0 * log(sum / n + 1e-12) / log(10.0))
	return out


## The loudest tenth of a second.
static func loud(x: PackedFloat32Array) -> float:
	return levels(heard(x), 0.1).max()


## Speech has breaks, so it is the middle of its stretches that are not one.
static func spoken(x: PackedFloat32Array) -> float:
	var l := levels(heard(x), 0.1)
	var top: float = l.max()
	l = l.filter(func(v: float) -> bool: return v > top - 20.0)
	l.sort()
	return l[l.size() / 2]


## Where its strongest note is, in Hz, and how much of the sound is that note: 1 is a pure one, noise is near 0.
static func note(x: PackedFloat32Array) -> Array:
	const N := 1024
	var y := heard(x)
	var from := 0
	if y.size() > N:
		var l := levels(y, N / RATE)
		from = mini(l.find(l.max()) * (N / 2), y.size() - N)
	var n := mini(N, y.size())
	var whole := 1e-9
	var w := PackedFloat32Array()
	w.resize(n)
	for i in n:
		w[i] = y[from + i] * (0.5 - 0.5 * cos(TAU * i / n))
		whole += w[i] * w[i]
	var best := 0.0
	var hz := 0.0
	var f := 100.0
	while f < 9000.0:
		var c := 2.0 * cos(TAU * f / RATE)
		var p := 0.0
		var q := 0.0
		for v in w:
			var r := v + c * p - q
			q = p
			p = r
		var power := p * p + q * q - c * p * q
		if power > best:
			best = power
			hz = f
		f += maxf(20.0, f * 0.01)
	return [hz, clampf(best * 2.0 / (whole * n) * 1.5, 0.0, 1.0)]
