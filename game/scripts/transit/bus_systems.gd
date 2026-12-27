class_name BusSystems
extends RefCounted
## What a transit bus does besides rolling: doors, the kneeling front, the ramp, air, brakes held by the doors, and
## what goes wrong with them. Knows nothing of the scene, so it can be tested alone.

signal said(what: String)           # "door", "kneel", "ramp", "bell", "brake", "air", "fault"

const DOOR := 1.25                  # seconds for a door
const KNEEL := 1.8
const RAMP := 3.6
const LOW_AIR := 65.0               # the buzzer sounds below this, and below SPRING the brakes come on by themselves
const SPRING := 40.0
const FULL := 125.0

## What a walk-around can find: [where, what is seen, what is written, must be fixed before it goes out].
const DEFECTS := {
	"tire": ["Right front tire", "The sidewall is cut down to the cord.", "Tire cut to the cord", true],
	"lamp": ["Tail lights", "The left brake light is out.", "Left brake light out", true],
	"mirror": ["Right mirror", "The mirror is loose. It swings when you touch it.", "Right mirror loose", true],
	"ramp": ["Wheelchair ramp", "The hinge is jammed. The ramp won't come out.", "Ramp will not deploy", true],
	"edge": ["Rear door", "The rubber edge is torn, so the door would not feel an arm in it.", "Rear door edge torn", true],
	"wiper": ["Windshield", "One wiper blade hangs off its arm.", "Wiper blade loose", false],
	"extinguisher": ["Fire extinguisher", "The needle is in the red. It has lost its charge.", "Extinguisher has no charge", true],
	"seat": ["Seats and poles", "A seat back is loose in the third row.", "Seat back loose", false],
}
## The points of the walk-around, in the order a driver goes round: key -> what is seen when it is fine.
const POINTS := [["windshield", "Windshield", "Clean, no cracks. Both wipers sit flat."], ["lights", "Headlights and signals", "All lit."], ["tire", "Right front tire", "Good tread, firm, all the lug nuts are there."],
	["ramp", "Wheelchair ramp", "It folds out and back."], ["edge", "Rear door", "The rubber edges are whole and it opens again when touched."], ["rear", "Rear tires", "Good tread on all four, nothing between the pairs."],
	["lamp", "Tail lights", "Brake lights and signals all work."], ["mirror", "Right mirror", "Tight, clean and set."], ["extinguisher", "Fire extinguisher", "Charged, with its pin in."], ["seat", "Seats and poles", "All tight. Nobody left anything behind."]]
const AT := {"wiper": "windshield"}      # a defect that is found at another point than its own name

var front := 0.0                    # 0 shut, 1 open
var rear := 0.0
var front_want := false
var rear_want := false
var kneel := 0.0
var kneel_want := false
var ramp := 0.0
var ramp_want := false
var parked := true                  # the parking brake
var hazards := false
var turn := 0                       # -1 left, 1 right
var air := FULL
var heat := 82.0                    # coolant, C
var bell := false                   # somebody has asked for the next stop
var speed := 0.0
var at_rack := false                 # somebody is before the bus, at the bicycle rack
var in_front := false               # somebody stands in a doorway
var in_rear := false
var faults := {}                    # "door", "air", "hot", "ramp": what is broken while under way
var defects := {}                   # what the walk-around can find: key -> true
var _dead := {}


## Presses or moves a control. What stands in the way comes back in words.
func press(what: String) -> String:
	match what:
		"front":
			if not front_want and speed > 0.6:
				return "Stop first. The doors stay shut while it rolls."
			if front_want and ramp > 0.02:
				return "Fold the ramp in first."
			if front_want and in_front:
				return "Somebody is in the front door."
			front_want = not front_want
			said.emit("door")
		"rear":
			if not rear_want and speed > 0.6:
				return "Stop first. The doors stay shut while it rolls."
			if rear_want and in_rear:
				return "Somebody is in the rear door."
			rear_want = not rear_want
			said.emit("door")
		"kneel":
			if speed > 0.3:
				return "Stop first."
			if kneel_want and ramp > 0.02:
				return "Fold the ramp in first."
			if air < LOW_AIR:
				return "There isn't enough air to raise it."
			kneel_want = not kneel_want
			said.emit("kneel")
		"ramp":
			if speed > 0.1:
				return "Stop first."
			if not ramp_want and front < 0.98:
				return "Open the front door first."
			if ramp_want and in_front:
				return "Somebody is on the ramp."
			if defects.has("ramp") or faults.has("ramp"):
				return "The ramp doesn't move. Its hinge is jammed."
			ramp_want = not ramp_want
			said.emit("ramp")
		"park":
			if not parked and speed > 0.6:
				return "Stop first."
			if parked and air < LOW_AIR:
				return "The air is too low to let the brake off. Give it a moment."
			parked = not parked
			said.emit("brake")
		"hazards":
			hazards = not hazards
		"left":
			turn = 0 if turn == -1 else -1
		"right":
			turn = 0 if turn == 1 else 1
	return ""


func ring() -> void:
	if not bell:
		bell = true
		said.emit("bell")


func shut() -> bool:
	return front < 0.03 and rear < 0.03


## The interlock: with a door open, the ramp out or the front down, the brakes hold and the pedal does nothing.
func held() -> String:
	if parked:
		return "The parking brake is on."
	if front > 0.05 or front_want or rear > 0.05 or rear_want:
		return "A door is open. The brakes hold until it's shut."
	if ramp > 0.02:
		return "The ramp is out."
	if at_rack:
		return "Somebody's at the bike rack in front of you. Wait until they're clear."
	if kneel > 0.25:
		return "The front is still down. Raise it."
	if air < SPRING:
		return "There's no air. The spring brakes are on."
	return ""


## The most speed it will do, m/s.
func top() -> float:
	return 4.0 if heat > 112.0 else 24.5


func warnings() -> Array[String]:
	var out: Array[String] = []
	if air < LOW_AIR:
		out.append("LOW AIR")
	if heat > 104.0:
		out.append("HOT ENGINE")
	if faults.has("door") and front > 0.02 and not front_want:
		out.append("DOOR FAULT")
	return out


func tick(delta: float, running := true) -> void:
	# A door with a fault stops short of shut.
	var least := 0.12 if faults.has("door") else 0.0
	front = move_toward(front, 1.0 if front_want else least if front > least else front, delta / DOOR)
	rear = move_toward(rear, 1.0 if rear_want else 0.0, delta / DOOR)
	kneel = move_toward(kneel, 1.0 if kneel_want else 0.0, delta / KNEEL)
	ramp = move_toward(ramp, 1.0 if ramp_want else 0.0, delta / RAMP)
	if faults.has("air"):
		air = maxf(20.0, air - delta * 0.9)
	elif running:
		air = minf(FULL, air + delta * (3.0 if air < 90.0 else 1.2))
	heat = move_toward(heat, 118.0 if faults.has("hot") else 82.0, delta * (0.55 if faults.has("hot") else 1.5))
	for w in warnings():
		if not _dead.has(w):
			_dead[w] = true
			said.emit("fault")
	if warnings().is_empty():
		_dead.clear()


## Uses some air: a brake, a door.
func use_air(psi: float) -> void:
	air = maxf(0.0, air - psi)


## What is seen at a point of the walk-around: [words, the defect there or ""].
func look(point: String) -> Array:
	for k: String in defects:
		if AT.get(k, k) == point:
			return [DEFECTS[k][1], k]
	for p: Array in POINTS:
		if p[0] == point:
			return [p[2], ""]
	return ["", ""]


## The shop puts it right: a list of defects or faults, or everything.
func mend(what: Array = []) -> void:
	for d: Dictionary in [defects, faults]:
		for k: String in d.keys():
			if what.is_empty() or k in what:
				d.erase(k)
	if not faults.has("hot"):
		heat = minf(heat, 96.0)
	if not faults.has("air"):
		air = maxf(air, 100.0)
