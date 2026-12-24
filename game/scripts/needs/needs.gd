class_name Needs
extends RefCounted
## How the technician is holding up: water, food and energy, each 100 at best and 0 at worst, and what they have with
## them to eat and drink. Plain data, stepped by the minute. Nothing here ever stops anybody working.

enum {OFF, RELAXED, REALISTIC}

const KEYS := ["water", "food", "energy"]
const LOW := 35.0                   # they begin to notice
const POOR := 18.0                  # it begins to show
const BAD := 6.0                    # as bad as it gets
const PACE := [0.0, 0.5, 1.0]
## What each a minute of standing about takes, on a cool day.
const DRAIN := {"water": 0.26, "food": 0.17, "energy": 0.10}
const EFFORT := {"rest": 0.5, "ride": 0.7, "stand": 1.0, "walk": 1.35, "climb": 1.9, "work": 1.9, "run": 2.8}
## The worst of it for each setting: how fast they run, how long handwork takes, how far the view closes in.
const WORST := [[1.0, 1.0, 0.0], [0.88, 1.2, 0.35], [0.72, 1.5, 0.65]]
const REST := 1.5                   # energy back for each minute of a break

## type: [name, price, water, food, energy, seconds, what it looks like, how many it holds when it is kept and filled]
const ITEMS := {
	"bottle": ["Water bottle", 0.0, 25, 0, 0, 3.0, "bottle", 4],
	"thermos": ["Thermos of coffee", 0.0, 6, 0, 18, 3.5, "cup", 3],
	"lunch": ["Packed lunch", 0.0, 10, 60, 8, 6.0, "wrap", 0],
	"water": ["Bottled water", 2.0, 30, 0, 0, 3.0, "bottle", 0],
	"sports": ["Sports drink", 3.5, 36, 3, 5, 3.0, "bottle", 0],
	"tea": ["Iced tea", 3.0, 26, 3, 8, 3.0, "bottle", 0],
	"soda": ["Soda", 2.0, 22, 5, 8, 3.0, "bottle", 0],
	"coffee": ["Hot coffee", 2.5, 6, 0, 26, 4.0, "cup", 0],
	"roll": ["Egg and cheese roll", 5.5, 0, 40, 6, 5.0, "wrap", 0],
	"pizza": ["Slice of pizza", 4.0, 0, 34, 4, 5.0, "wrap", 0],
	"sandwich": ["Turkey sandwich", 7.5, 4, 54, 6, 6.0, "wrap", 0],
	"bar": ["Granola bar", 2.0, 0, 16, 4, 3.0, "bar", 0],
	"chips": ["Bag of chips", 2.0, -4, 14, 2, 3.0, "bar", 0],
	"apple": ["Apple", 1.0, 5, 10, 2, 3.5, "bar", 0],
}
const SHELVES := {
	"drinks": ["water", "sports", "tea", "soda"], "hot": ["coffee", "roll", "pizza"], "food": ["sandwich", "bar", "chips", "apple"],
	"till": ["coffee", "water", "sports", "tea", "soda", "sandwich", "roll", "pizza", "bar", "chips", "apple"], "machine": ["water", "soda", "bar", "chips"],
}
const POCKET := 2
const COOLER := 8
const PAY := 45.0                   # what is left of a day's wages to spend

var setting := RELAXED
var water := 100.0
var food := 100.0
var energy := 100.0
var wallet := 60.0                  # the technician's own, and nothing to do with the shop's account
var pocket: Array = []              # {type, left}
var cooler: Array = []              # the same, in the truck
var packed := false                 # today's lunch has been packed
var paid := false
var breaks: Array = []              # {what, at, minutes}, since the morning
var had := {"drinks": 0, "meals": 0}


func _init() -> void:
	begin()


func begin() -> void:
	wallet = 60.0
	pocket = []
	cooler = [{"type": "bottle", "left": 4}, {"type": "thermos", "left": 0}]
	morning()


## Slept, washed and had breakfast.
func morning() -> void:
	water = 92.0
	food = 86.0
	energy = 100.0
	packed = false
	paid = false
	breaks = []
	had = {"drinks": 0, "meals": 0}


## Out of bed in the middle of the night.
func woken() -> void:
	water = minf(water, 76.0)
	food = minf(food, 72.0)
	energy = 58.0


# ---------------------------------------------------------------- the day goes by

## The air outdoors, in degrees Fahrenheit: warmest in the middle of the afternoon.
static func warmth(hour: float, weather: int) -> float:
	var c: Dictionary = Maps.here().get("climate", {"low": 58.0, "high": 84.0})
	return (c.high + c.low) / 2.0 + (c.high - c.low) / 2.0 * cos((hour - 15.0) / 24.0 * TAU) - [0.0, 5.0, 11.0, 14.0][clampi(weather, 0, 3)]


static func dark(hour: float) -> bool:
	return hour < 5.5 or hour >= 21.0


## `effort` is one of EFFORT, or between two of them; `gear` is over 1 in heavy protective clothes.
func step(minutes: float, effort: float, hour: float, weather: int, gear := 1.0) -> void:
	var m: float = minutes * PACE[setting]
	if m <= 0.0:
		return
	var heat := (1.0 + 0.9 * clampf((warmth(hour, weather) - 68.0) / 16.0, 0.0, 1.0)) * gear
	var tired: float = (1.8 if dark(hour) else 1.0) * [1.0, 1.0, 1.1, 1.35][clampi(weather, 0, 3)] * (1.25 if water < LOW or food < LOW else 1.0)
	water = maxf(0.0, water - DRAIN.water * m * effort * heat)
	food = maxf(0.0, food - DRAIN.food * m * sqrt(effort))
	energy = maxf(0.0, energy - DRAIN.energy * m * effort * tired * sqrt(gear))


func rest(minutes: float) -> void:
	energy = minf(100.0, energy + REST * minutes)


# ---------------------------------------------------------------- what it does to them

## 0 fine, 1 getting low, 2 it shows, 3 as bad as it gets.
func level(k: String) -> int:
	var v: float = get(k)
	return 3 if v < BAD else (2 if v < POOR else (1 if v < LOW else 0))


static func _strain(v: float) -> float:
	return clampf((POOR - v) / (POOR - BAD), 0.0, 1.0)


## A share of the usual running speed.
func pep() -> float:
	return lerpf(1.0, WORST[setting][0], maxf(_strain(water), _strain(energy)))


## How many times as long handwork takes.
func toil() -> float:
	return lerpf(1.0, WORST[setting][1], maxf(_strain(minf(food, water)), _strain(energy)))


## How dark the edges of the view are. Only at the very worst.
func narrow() -> float:
	return lerpf(0.0, WORST[setting][2], clampf(1.0 - minf(water, minf(food, energy)) / (BAD + 4.0), 0.0, 1.0))


# ---------------------------------------------------------------- food and drink

static func title(it: Dictionary) -> String:
	var n: String = ITEMS[it.type][0]
	if kept(it.type):
		return "%s, %s" % [n, "empty" if it.left <= 0 else "%d of %d left" % [it.left, ITEMS[it.type][7]]]
	return n


## Whether it stays with them when it is empty.
static func kept(type: String) -> bool:
	return ITEMS[type][7] > 0


static func drink(type: String) -> bool:
	return ITEMS[type][6] in ["bottle", "cup"]


static func gives(type: String) -> Array:
	return ITEMS[type].slice(2, 5)


## In words, for a label.
static func about(type: String) -> String:
	var out := []
	var g := gives(type)
	for i in 3:
		if g[i] >= 6:
			out.append(["thirst", "hunger", "tiredness"][i])
	return "Good for " + " and ".join(out)


func take(type: String) -> void:
	var g := gives(type)
	for i in 3:
		set(KEYS[i], clampf(float(get(KEYS[i])) + g[i], 0.0, 100.0))
	had["drinks" if drink(type) else "meals"] += 1


## Uses up one helping of it.
func finish(it: Dictionary) -> void:
	take(it.type)
	it.left -= 1
	if it.left <= 0 and not kept(it.type):
		for l: Array in [pocket, cooler]:
			for i in range(l.size() - 1, -1, -1):
				if is_same(l[i], it):
					l.remove_at(i)


func at_hand(by_truck: bool) -> Array:
	return (pocket + (cooler if by_truck else [])).filter(func(it: Dictionary) -> bool: return it.left > 0)


## What does the most good now, or {} when nothing does any. The lower something is, the more it counts.
func best(list: Array, want := "") -> Dictionary:
	var top := 2.0
	var out := {}
	for it: Dictionary in list:
		var g := gives(it.type)
		var sum := 0.0
		for i in 3:
			if want != "" and KEYS[i] != want:
				continue
			var v: float = get(KEYS[i])
			sum += minf(g[i], 100.0 - v) * pow((100.0 - v) / 100.0, 2.0)
		if sum > top:
			top = sum
			out = it
	return out


## Where a new thing would go: "pocket", "cooler", or "" when there is no room.
func room(by_truck: bool) -> String:
	return "pocket" if pocket.size() < POCKET else ("cooler" if by_truck and cooler.size() < COOLER else "")


func put(type: String, by_truck: bool) -> String:
	var to := room(by_truck)
	if to != "":
		get(to).append({"type": type, "left": 1})
	return to


func can_pay(price: float) -> bool:
	return wallet >= price - 0.001


## Pays for something and puts it away. "" when it worked, or why it did not.
func buy(type: String, by_truck: bool) -> String:
	var price: float = ITEMS[type][1]
	if not can_pay(price):
		return "You only have $%.2f on you." % wallet
	if put(type, by_truck) == "":
		return "You have no room for it."
	wallet -= price
	return ""


## Moves something between the pocket and the cooler.
func move(it: Dictionary) -> bool:
	var from: Array = pocket if pocket.any(func(q: Dictionary) -> bool: return is_same(q, it)) else cooler
	var to: Array = cooler if is_same(from, pocket) else pocket
	if to.size() >= (COOLER if is_same(to, cooler) else POCKET):
		return false
	for i in from.size():
		if is_same(from[i], it):
			from.remove_at(i)
			break
	to.append(it)
	return true


## Fills what is kept and at hand: the water bottle or the thermos. False when it is not here.
func fill(type: String, by_truck: bool) -> bool:
	for it: Dictionary in pocket + (cooler if by_truck else []):
		if it.type == type:
			it.left = ITEMS[type][7]
			return true
	return false


## Today's lunch, from the fridge into the cooler.
func pack_lunch() -> String:
	if packed:
		return "You've already packed today's lunch."
	if cooler.size() + 2 > COOLER:
		return "The cooler is full."
	packed = true
	cooler.append({"type": "lunch", "left": 1})
	cooler.append({"type": "apple", "left": 1})
	return ""


# ---------------------------------------------------------------- the day's end

## The day's spending money, once a day. More for overtime.
func pay_day(over: float) -> float:
	if paid:
		return 0.0
	paid = true
	var n := PAY + snappedf(minf(over, 240.0) / 6.0, 1.0)
	wallet += n
	return n


func lunch_taken() -> bool:
	return breaks.any(func(b: Dictionary) -> bool: return b.what == "lunch")


func summary() -> String:
	var out := []
	for b: Dictionary in breaks:
		out.append("%s at %s, %d minutes" % ["Lunch" if b.what == "lunch" else "Break", Hud.clock(b.at), b.minutes])
	return "; ".join(out) if not out.is_empty() else "None. You're allowed one, you know"


# ---------------------------------------------------------------- between sessions

func pack() -> Dictionary:
	return {"water": water, "food": food, "energy": energy, "wallet": wallet, "pocket": pocket, "cooler": cooler, "packed": packed, "paid": paid, "breaks": breaks, "had": had}


func unpack(d: Dictionary) -> void:
	for k: String in KEYS:
		set(k, clampf(float(d.get(k, 90.0)), 0.0, 100.0))
	wallet = maxf(0.0, float(d.get("wallet", 60.0)))
	packed = bool(d.get("packed", false))
	paid = bool(d.get("paid", false))
	for k: String in ["pocket", "cooler"]:
		var l := []
		for it: Dictionary in d.get(k, []):
			if ITEMS.has(it.get("type", "")):
				l.append({"type": it.type, "left": int(it.left)})
		set(k, l)
	breaks = []
	for b: Dictionary in d.get("breaks", []):
		breaks.append({"what": str(b.what), "at": float(b.at), "minutes": int(b.minutes)})
	had = {"drinks": int(d.get("had", {}).get("drinks", 0)), "meals": int(d.get("had", {}).get("meals", 0))}
	# They never go without the two they own.
	for k: String in ["bottle", "thermos"]:
		if not (pocket + cooler).any(func(it: Dictionary) -> bool: return it.type == k):
			cooler.append({"type": k, "left": 0})
