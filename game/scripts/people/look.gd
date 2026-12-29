class_name Look
extends RefCounted
## What one person looks like: age, build, face, hair and clothes, all from one number, so that the same number
## is always the same person. One below zero is a child on the way to school or home.

const SKIN := ["f3d3bd", "e8bfa2", "dcae8c", "cf9c78", "b98058", "9a6643", "7a4c30", "5a3623", "452a1d"]
const HAIR := ["15110f", "241812", "3a2617", "553720", "7b5230", "a37a48", "c9a468", "6e3319", "8f4322"]
const CLOTH := ["1d2a44", "2f3e5c", "23272d", "3b3f45", "5d646c", "8b9096", "c8c9c6", "e4e2da", "5b2530", "7d3238", "9c5a3c", "8f6b42", "6b6a45", "3d4d38", "2f5648", "3e6b79", "6d8da3", "8a7a9b", "a8687a", "d3b8a4", "8a7034", "4b3a5e"]
const TROUSERS := ["1b2438", "26324a", "34445f", "18191c", "2b2d31", "4a4a4a", "7a6a50", "9a8a6a", "3b3427", "55603f"]
enum { PLAIN, STRIPES, PLAID, SHIRT, JACKET, ZIP, VEST, UNIFORM, PRINT }

var r := RandomNumberGenerator.new()
var woman := false
var age := 0.4             # 0 a student to 1 in their eighties
var tall := 1.0
var heavy := 0.0           # -1 slight to 1 stout
var skin: Color
var hair: Color
var eyes: Color
var top: Color
var under: Color
var tie: Color
var has_tie := false
var bottom: Color
var shoes: Color
var cut := PLAIN
var sleeve := 1.0          # 0 bare arms, 0.45 short, 1 long
var leg := "trousers"      # trousers, jeans, shorts, skirt, dress
var hem := 0.86            # how far down the top hangs
var hair_style := "short"  # none, ring, buzz, short, side, curly, afro, bob, long, tail, bun, scarf
var beard := 0.0           # 0 none, under 0.5 stubble, over it a beard
var hat := ""              # cap, beanie, helmet, officer
var cap: Color             # of the hat
var glasses := false
var carry := ""            # pack, bag
var brows := 0.5
## The face: how far each feature is from the usual, about -1 to 1.
var f := {}
## The walk: length of step, swing of the arms, stoop, sway, toes out.
var gait := {}


static func of(seed_: int, role := "") -> Look:
	var k := Look.new()
	k.r.seed = hash("person %d" % seed_)
	k._draw(role)
	if seed_ < 0 and role == "":
		k._pupil(seed_)
	return k


func _pupil(n: int) -> void:
	age = 0.0
	tall = 0.74 + 0.03 * (-n % 6)
	heavy = clampf(heavy, -0.9, 0.3)
	beard = 0.0
	glasses = -n % 7 == 0
	carry = "pack"
	if hat not in ["", "beanie"]:
		hat = ""
	if hair_style in ["none", "ring", "bun", "scarf"]:
		hair_style = "short"
	gait.stoop = 0.0


func _pick(list: Array) -> Variant:
	return list[r.randi() % list.size()]


func _cloth() -> Color:
	var c := Color.html(_pick(CLOTH))
	c.v = clampf(c.v * r.randf_range(0.80, 1.05), 0.0, 0.88)
	c.s *= 0.82
	return c


func _draw(role: String) -> void:
	woman = r.randf() < (0.5 if role in ["", "office"] else 0.2)
	age = clampf(r.randfn(0.42, 0.24), 0.0, 1.0) if role == "" else r.randf_range(0.15, 0.75)
	tall = r.randfn(0.965 if woman else 1.03, 0.038)
	tall = clampf(tall - 0.03 * maxf(0.0, age - 0.7) / 0.3, 0.86, 1.13)
	heavy = clampf(r.randfn(0.05 + 0.25 * age, 0.42), -0.9, 1.15)
	var tone := r.randi() % SKIN.size()
	skin = Color.html(SKIN[tone])
	skin.v *= 0.94
	skin.h += r.randf_range(-0.008, 0.008)
	hair = Color.html(HAIR[r.randi() % (HAIR.size() if tone < 4 else (4 if tone < 6 else 2))])
	eyes = Color.html(_pick(["3b2414", "2a1a10", "4b3319", "5f7a8c", "6f7f55", "7d5a2c"] if tone < 4 else ["2a1a10", "3b2414"]))
	var grey := clampf((age - 0.48) * 2.2 + r.randf_range(-0.35, 0.3), 0.0, 1.0)
	hair = hair.lerp(Color(0.55, 0.56, 0.57), grey)
	brows = r.randf_range(0.0, 0.5) if woman else r.randf_range(0.35, 1.0)
	for k: String in ["wide", "long", "jaw", "chin", "nose", "bridge", "nostril", "cheek", "brow", "eye", "lip", "ear", "neck"]:
		f[k] = clampf(r.randfn(0.0, 0.55), -1.3, 1.3)
	if woman:
		f.jaw -= 0.7
		f.brow -= 0.7
		f.chin -= 0.3
		f.lip += 0.4
		f.neck -= 0.8
	f.wide += heavy * 0.7
	_hair_cut(tone)
	match role:
		"office": _office()
		"worker": _worker()
		"police": _police()
		"traffic": _traffic()
		"firefighter": _firefighter()
		_: _street()
	glasses = r.randf() < 0.14 + 0.35 * age
	gait = {"step": r.randf_range(0.88, 1.12) - 0.18 * maxf(0.0, age - 0.65) / 0.35, "swing": r.randf_range(0.6, 1.25), "stoop": r.randf_range(-0.02, 0.05) + 0.24 * maxf(0.0, age - 0.72) / 0.28, "sway": r.randf_range(0.6, 1.3) * (1.3 if woman else 0.9), "toes": r.randf_range(0.02, 0.20), "elbow": r.randf_range(0.18, 0.45)}


func _hair_cut(tone: int) -> void:
	if woman:
		hair_style = _pick(["bob", "long", "long", "tail", "bun", "short", "side"] if tone < 6 else ["afro", "curly", "bun", "tail", "short", "bob"])
		if r.randf() < 0.05:
			hair_style = "scarf"
		return
	hair_style = _pick(["short", "short", "side", "side", "buzz", "curly"] if tone < 6 else ["buzz", "buzz", "short", "curly", "afro"])
	if r.randf() < age * 0.62:
		hair_style = _pick(["none", "ring", "ring", "buzz"])
	var q := r.randf()
	beard = 0.0 if q < 0.45 else (r.randf_range(0.15, 0.45) if q < 0.78 else r.randf_range(0.55, 1.0))
	if hair_style == "long":
		beard = 0.0


func _street() -> void:
	top = _cloth()
	under = _cloth()
	if absf(top.v - under.v) < 0.25:
		under = Color(0.86, 0.85, 0.81) if top.v < 0.5 else Color(0.10, 0.12, 0.17)
	bottom = Color.html(_pick(TROUSERS))
	leg = "jeans" if r.randf() < 0.5 else "trousers"
	if leg == "jeans":
		bottom = Color.html(_pick(["1f2c44", "2c3f60", "43587a", "17191d"]))
	shoes = Color.html(_pick(["1a1715", "3c2616", "d8d5cd", "2a2d33", "6b2b27", "8b8d90"]))
	match r.randi() % 9:
		0, 1:
			cut = _pick([PLAIN, STRIPES, PRINT, PRINT])
			sleeve = 0.45
		2: cut = PLAID
		3:
			cut = SHIRT
			sleeve = _pick([0.45, 1.0])
			hem = 0.90
		4, 5: cut = ZIP
		6:
			cut = JACKET
			hem = 0.83
		7:
			cut = JACKET
			hem = r.randf_range(0.50, 0.70)      # a long coat
		8:
			cut = STRIPES if r.randf() < 0.4 else PLAIN
			sleeve = 1.0
	if woman and r.randf() < 0.30 and hem > 0.75:
		leg = _pick(["dress", "skirt"])
		if leg == "dress":
			bottom = top
			cut = _pick([PLAIN, PLAIN, STRIPES])
			sleeve = _pick([0.0, 0.45, 1.0])
		hem = 0.93
	elif r.randf() < 0.13 and hem > 0.75 and sleeve < 0.9:
		leg = "shorts"
		bottom = Color.html(_pick(["7a6a50", "2f3e5c", "4a4a4a", "55603f"]))
	if hair_style != "scarf":
		hat = _pick(["", "", "", "", "", "", "", "cap", "cap", "beanie"])
	cap = Color.html(_pick(["1d2230", "2b2d31", "5b2530", "3d4d38", "7a6a50", "26324a", "6b2b27", "8b8d90"]))
	carry = _pick(["", "", "", "pack", "bag"])


func _office() -> void:
	bottom = Color.html(_pick(["1b2438", "18191c", "2b2d31", "4a4a4a", "7a6a50", "3b3427"]))
	shoes = Color.html(_pick(["1a1715", "3c2616", "2a1a12"]))
	under = Color.html(_pick(["e8e8e6", "dfe6ee", "c4d3e4", "f0e6da"]))
	tie = Color.html(_pick(["5b1f28", "1d2a55", "2f5648", "6a5a20", "3b2a4d"]))
	hem = 0.90
	match r.randi() % 5:
		0:
			cut = JACKET
			top = bottom if r.randf() < 0.6 else Color.html(_pick(["2b2d31", "1b2438", "5d646c"]))
			hem = 0.80
			has_tie = not woman or r.randf() < 0.1
		1, 2:
			cut = SHIRT
			top = Color.html(_pick(["e6e6e2", "b9cbe0", "d9c4cf", "8fa8c4", "e8dcc0", "6f8a8c"]))
			sleeve = _pick([1.0, 1.0, 0.45])
		3:
			cut = PLAIN
			top = _cloth()      # a sweater
			hem = 0.87
		4:
			cut = PLAIN if woman else STRIPES
			top = _cloth()
			sleeve = 0.45
	if woman and r.randf() < 0.35:
		leg = _pick(["dress", "skirt", "skirt"])
		if leg == "dress":
			bottom = _cloth()
			top = bottom
			cut = PLAIN


func _worker() -> void:
	cut = VEST
	var lime := r.randf() < 0.6
	top = Color.html("a8c81e" if lime else "e0561a")
	under = Color.html("e0561a" if lime else "b9d620")
	sleeve = _pick([0.45, 1.0])
	bottom = Color.html(_pick(["26324a", "7a6a50", "3b3427"]))
	leg = "jeans"
	shoes = Color.html("5a3a1e")
	hat = "helmet"
	hem = 0.86


func _firefighter() -> void:
	cut = JACKET
	var own: Array = Maps.livery("fire_clothes", ["8d7548", "84703f"])
	top = Color.html(own[0])
	under = Color.html("c9b52a")
	bottom = Color.html(own[1])
	leg = "trousers"
	shoes = Color.html("17171a")
	sleeve = 1.0
	hem = 0.68
	hat = "fire"
	cap = Color.html("d2b11c" if r.randf() < 0.6 else "17181a")
	hair_style = "bun" if woman else "none"


## An officer who directs traffic wears the vest over the uniform.
func _traffic() -> void:
	_police()
	cut = VEST
	under = top
	top = Color.html("a8c81e")


func _police() -> void:
	cut = UNIFORM
	var own: Array = Maps.livery("police_clothes", ["1a2238", "171c2b"])
	top = Color.html(own[0])
	bottom = Color.html(own[1])
	shoes = Color.html("0e0e10")
	sleeve = _pick([0.45, 1.0])
	hat = "officer"
	hem = 0.92
	if hair_style in ["long", "afro"]:
		hair_style = "bun" if woman else "short"
