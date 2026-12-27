class_name Fuel
extends RefCounted
## What is in the tanks of the company's vehicles, what burns it, what it costs, and what goes wrong when it runs out
## or is the wrong kind. Plain data. Nothing here ever ends a job: help can always be called.

enum {OFF, RELAXED, REALISTIC}

const PACE := [0.0, 3.0, 6.0]       # the city is small, so a mile here counts for several
const LOW := [0.0, 0.35, 0.22]      # the first reminder
const POOR := [0.0, 0.15, 0.08]     # the lamp on the dash
const SHARE := [0.0, 0.6, 1.0]      # what the company card pays of the price on the sign
const RATE := [2.0, 2.4, 1.2]       # gallons a second at the pump
const RESERVE := 0.04               # standing still never takes the last of it
const START := 0.62                 # on the first morning
const FOUL := 0.02                  # this much of the wrong fuel and the engine will not run for long
const FAR := 0.25                   # miles it still goes on the wrong fuel
const CANS := 0.35                  # what a delivery brings, as a share of the tank
const CALL := {"empty": 95.0, "drain": 320.0, "early": 160.0}      # and what each kind of help costs
const MINUTES := {"empty": 35.0, "drain": 60.0, "early": 30.0}
const NAMES := {"gas": "gasoline", "diesel": "diesel", "electric": "electricity"}
const PRICES := {"gas": 3.29, "diesel": 3.89, "electric": 0.44}

## sort: [what it is called, what it takes, gallons, miles a gallon, gallons an hour idling, and with its machinery
## running as well, which side the filler is on: 1 right, -1 left]. Kilowatt hours for an electric one.
const TANKS := {
	"van": ["van", "gas", 26.0, 13.0, 0.5, 0.5, 1],
	"electric": ["electric van", "electric", 105.0, 1.9, 1.5, 1.5, 1],
	"pickup": ["pickup", "gas", 28.0, 15.0, 0.5, 0.5, -1],
	"cruiser": ["cruiser", "gas", 19.0, 15.0, 0.5, 0.5, -1],
	"parking": ["parking car", "gas", 11.0, 30.0, 0.3, 0.3, 1],
	"ambulance": ["ambulance", "diesel", 40.0, 9.0, 0.8, 0.8, -1],
	"bucket": ["bucket truck", "diesel", 40.0, 8.0, 0.8, 1.8, -1],
	"tow": ["tow truck", "diesel", 50.0, 8.0, 0.8, 1.6, 1],
	"road": ["patch truck", "diesel", 50.0, 7.0, 0.9, 1.4, 1],
	"zone": ["traffic control truck", "diesel", 50.0, 8.0, 0.9, 1.2, 1],
	"plow": ["plow", "diesel", 70.0, 5.0, 1.0, 1.6, -1],
	"sweeper": ["street sweeper", "diesel", 50.0, 5.0, 1.0, 2.4, 1],
	"vacuum": ["vacuum truck", "diesel", 50.0, 5.0, 1.0, 2.6, 1],
	"compact": ["small sweeper", "diesel", 18.0, 10.0, 0.5, 1.1, 1],
	"trash": ["garbage truck", "diesel", 70.0, 3.8, 1.0, 2.6, 1],
	"engine": ["fire engine", "diesel", 65.0, 4.5, 1.2, 7.0, -1],
	"bus": ["bus", "diesel", 120.0, 4.5, 1.1, 1.1, 1],
}

var setting := RELAXED
var sort := "van"
var level := START                  # 0 to 1
var wrong := 0.0                    # gallons in it that should not be
var since := 0.0                    # miles driven on them
var receipts: Array = []            # {what, gal, cost, where}, since the morning


func tank() -> float:
	return TANKS[sort][2]


func takes() -> String:
	return TANKS[sort][1]


func side() -> int:
	return TANKS[sort][6]


## Miles left in it, as they count in this city.
func range_() -> float:
	return level * tank() * float(TANKS[sort][3]) / maxf(PACE[setting], 1.0)


## `load` is over 1 for a heavy truck, or one that pushes snow. `working`: its pump, boom or packer runs off the engine.
func burn(miles: float, hours: float, working := false, load := 1.0) -> void:
	var pace: float = PACE[setting]
	if pace <= 0.0 or miles <= 0.0 and hours <= 0.0:
		return
	var t: Array = TANKS[sort]
	var still: float = hours * float(t[5] if working else t[4]) * pace / float(t[2])
	level = maxf(minf(level, RESERVE), level - still)
	level = maxf(0.0, level - miles / float(t[3]) * load * pace / float(t[2]))
	if wrong > 0.0:
		since += miles


## A drive that was skipped takes its fuel too, but never strands anybody.
func skipped(miles: float, load := 1.0) -> void:
	var was := level
	burn(miles, 0.0, false, load)
	level = maxf(level, minf(was, RESERVE))
	since = minf(since, FAR * 0.9)


func foul() -> bool:
	return wrong > FOUL * tank()


## Why the engine will not run, or "": "empty" or "drain".
func stopped() -> String:
	if setting == OFF:
		return ""
	return "empty" if level <= 0.0 else ("drain" if foul() and since > FAR else "")


## 0 fine, 1 getting low, 2 nearly empty, 3 empty.
func state() -> int:
	return 3 if level <= 0.0 else (2 if level < POOR[setting] else (1 if level < LOW[setting] else 0))


static func unit(kind: String) -> String:
	return "kWh" if kind == "electric" else "gal"


## Whether one could be put into a tank for the other at all.
static func fits(kind: String, tank_: String) -> bool:
	return (kind == "electric") == (tank_ == "electric")


## What a gallon costs at a station: the price on its sign.
static func price(kind: String, id := "") -> float:
	return snappedf(float(PRICES[kind]) + float(absi(hash(id)) % 7 - 3) * (0.01 if kind == "electric" else 0.06), 0.01)


## Lets some in and says how much went.
func pour(kind: String, gal: float) -> float:
	var n := minf(gal, (1.0 - level) * tank())
	if n <= 0.0:
		return 0.0
	level = 1.0 if n < gal else minf(1.0, level + n / tank())
	if kind != takes():
		wrong += n
	return n


## Help comes out: a few gallons for an empty tank, or a pump for a full one with the wrong thing in it. What it costs.
func help(where := "") -> Dictionary:
	var how := "drain" if stopped() == "drain" else ("early" if foul() else "empty")
	var gal := CANS * tank()
	level = maxf(level, CANS) if how == "empty" else CANS
	wrong = 0.0
	since = 0.0
	var r := {"what": {"empty": "Charge brought out" if takes() == "electric" else "Fuel brought out", "drain": "Tank drained and engine flushed", "early": "Tank drained"}[how], "kind": takes(), "gal": gal, "cost": snappedf(float(CALL[how]) * float(SHARE[setting]) + gal * price(takes()) * float(SHARE[setting]), 0.01), "where": where, "how": how}
	receipts.append(r)
	return r


func paid(kind: String, gal: float, each: float, where: String) -> Dictionary:
	var r := {"what": "%.1f %s of %s" % [gal, unit(kind), NAMES[kind]], "kind": kind, "gal": gal, "cost": snappedf(gal * each * float(SHARE[setting]), 0.01), "where": where, "how": "pump"}
	receipts.append(r)
	return r


func spent() -> float:
	return receipts.reduce(func(sum: float, r: Dictionary) -> float: return sum + float(r.cost), 0.0)


# ---------------------------------------------------------------- between sessions

func pack() -> Dictionary:
	return {"level": level, "wrong": wrong, "since": since}


func unpack(d: Dictionary) -> void:
	level = clampf(float(d.get("level", START)), 0.0, 1.0)
	wrong = clampf(float(d.get("wrong", 0.0)), 0.0, tank())
	since = maxf(0.0, float(d.get("since", 0.0)))
