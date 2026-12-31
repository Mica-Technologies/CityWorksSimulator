class_name Packer
extends RefCounted
## The hydraulics of a garbage truck: plates, arms, tailgate and blade, what each is allowed to do, the pressure they
## work at, what lies in the hopper and what is already in the body. Knows nothing of pictures or sound: it says what
## happens through `said`, and TrashRig and TrashTruck show it.

## what: "break", "burst", "absorb", "bounce", "stall", "relief", "full", "jam", "step", "done", "dump", "empty",
## "smoke", "fire", "locked", "unlatched", "spill", "tip", "drop", "no_room".
signal said(what: String, info: Variant)

const LOOSE := 590.0                 # kilograms in a cubic metre once pressed
const IDLE := 650.0
const FAST := 1200.0
const OVERFULL := 1.35               # the plate gets no more than a little beyond this under it
const HOPPER_FULL := "The hopper is full. Run the packer first, then tip."
const HOPPER_BUSY := "The packer is still clearing the hopper. Give it a moment."

var spec: Dictionary
var type := "rear"
# Where everything is, 0 to 1.
var slide := 0.0                     # rear: 0 up, 1 down in the hopper
var sweep := 0.0                     # rear: 0 curled in, 1 swung open
var ram := 0.0                       # side and front: 0 at the cab, 1 at the body
var gate := 0.0
var eject := 0.0
var tip := 0.0                       # rear: the cart tipper
var out := 0.0                       # side: the arm
var up := 0.0
var grip := 0.0
var arms := 0.0                      # front: down to over the hopper
var forks := 0.0                     # front: -0.4 nose down to 1 tipped back
# The controls.
var pto := false
var stop := false
var throttle := false                # fast idle
var key := false                     # the tailgate key is turned
var locked := true
var held := {}                       # levers held now: name -> -1 to 1
var cycle := ""                      # "", "pack" or "reverse"
var step := 0
var auto_pack := true                # side: sweeps the hopper by itself after every cart
# What it reads.
var psi := 0.0
var rpm := IDLE
var oil := 1.0                       # what is in the tank
var hot_oil := 45.0
var air := 118.0
var speed := 0.0                     # of the truck, set from outside
# The load.
var hopper: Array[Dictionary] = []
var kg := 0.0
var m3 := 0.0
var mix := {}                        # kind -> how many went in
var hopper_kg := 0.0
var heat := 0.0                      # a fire in the load, 0 to 1
var faults := {}
var tipping := false                 # a cart is on the tipper
var on_forks := 0.0                  # weight on the forks or in the arm
var coming := 0.0                    # cubic metres in the cart or dumpster that hangs there, set from outside
var heaped := Callable()             # how high what lies in the hopper reaches, 1 being its edge
var stalled := 0.0
var cycles := 0
var last_cycle := 0.0
var res := 0.0                       # how hard it is working, 0 to 1 and over
var _t := 0.0
var _hiss := 0.0
var _said_full := false
var _said_room := false
var _rng := RandomNumberGenerator.new()


func _init(kind := "rearhog", seed_ := 1) -> void:
	spec = TrashModels.SPEC[kind]
	type = spec.type
	_rng.seed = seed_


# ---------------------------------------------------------------- what it holds

## The room for pressed waste, cubic metres.
func room() -> float:
	return float(spec.m3)


func full() -> float:
	return clampf(maxf(m3 / room(), kg / (float(spec.payload) * 1.25)), 0.0, 1.2)


func load_kg() -> float:
	var k := kg
	for i in hopper:
		k += float(i.kg)
	return k


func gross() -> float:
	return float(spec.kg) + load_kg() + on_forks


func overweight() -> bool:
	return load_kg() > float(spec.payload)


## How much of the hopper is taken, 0 to 1 and more.
func hopper_full() -> float:
	var v := 0.0
	for i in hopper:
		v += float(i.m3) * (1.0 - 0.8 * float(i.c))
	return v / float(spec.hopper)


static func loose(kind: String, size: Vector3) -> float:
	return float(TrashItem.KINDS[kind].get("m3", size.x * size.y * size.z * 0.7))


## Whether so many cubic metres more would come over the edge, or be more than the plate can get under. Into the open
## top of the other two trucks things fall as they like, and chairs and tables pile up long before the room is used.
func no_room(more: float) -> bool:
	# Two or three things that came back up are no reason to wait, unless they are large.
	if hopper.size() < 3 and (type == "rear" or not heaped.is_valid() or float(heaped.call()) < 0.5):
		return false
	if type == "rear":
		return hopper_full() + more / float(spec.hopper) > OVERFULL
	# Loose, it stands about twice as high as it measures.
	var share := more / float(spec.hopper)
	return hopper_full() + share > 1.0 or (heaped.is_valid() and float(heaped.call()) + share * 2.0 > 0.9)


## Whether a lever moved this way would empty what hangs there into a hopper that cannot take it.
func _spills(l: String) -> bool:
	if coming <= 0.0:
		return false
	match l:
		"forks": return arms > 0.5 and forks >= 0.55 and no_room(coming)
		"arms": return forks > 0.6 and arms >= 0.80 and no_room(coming)
		"up": return type == "side" and up >= 0.55 and no_room(coming)
	return false


## Puts a thing in the hopper. `size` in metres; `node` is what shows it, if anything does.
func add(kind: String, weight: float, size: Vector3, node: Node3D = null, x := NAN, along := NAN) -> Dictionary:
	var d: Dictionary = TrashItem.KINDS[kind]
	var vol := loose(kind, size)
	var half := maxf(0.06, pow(size.x * size.y * size.z, 1.0 / 3.0) / 2.0)
	var i := {"kind": kind, "kg": weight, "m3": vol, "size": size, "half": half, "c": 0.0, "need": int(d.get("need", 1)), "broken": false, "node": node, "lift": 0.0, "dir": Vector3.UP, "spin": Vector3(_rng.randf() * TAU, _rng.randf() * TAU, _rng.randf() * TAU), "squeezed": 0.0}
	var w := (1.0 if type == "rear" else 1.12) - minf(half, 0.6)
	i.x = x if not is_nan(x) else _rng.randf_range(-w, w)
	i.x = clampf(i.x, -w, w)
	if type == "rear":
		var s := along if not is_nan(along) else _rng.randf_range(-0.35, 0.75)
		i.s = clampf(s, -0.55, 0.85)
	else:
		i.s = clampf(along if not is_nan(along) else _rng.randf_range(0.15, 0.85), 0.1, 0.95)
	# On top of what is there already.
	for o in hopper:
		var near := absf(float(o.x) - float(i.x)) < (half + float(o.half)) * 0.85 and absf(float(o.s) - float(i.s)) * (1.0 if type == "rear" else hop_len()) < (half + float(o.half)) * 0.85
		if near:
			i.lift = maxf(i.lift, float(o.lift) + float(o.half) * (1.7 - float(o.c)))
	hopper.append(i)
	hopper_kg += weight
	mix[kind] = int(mix.get(kind, 0)) + 1
	return i


func hop_len() -> float:
	return 1.75 if type == "side" else 2.2


## Takes a thing back out: only with the plates stopped.
func take(i: Dictionary) -> void:
	hopper.erase(i)
	hopper_kg -= float(i.kg)
	mix[i.kind] = int(mix.get(i.kind, 1)) - 1


## What was wedged has been pulled straight with the hook. It has been bent already and gives more easily the next time,
## so that a hopper full of refrigerators goes under in the end.
func unjam() -> void:
	faults.erase("jam")
	for i in hopper:
		i.c = minf(float(i.c), 0.5)
		i.s = 0.0 if type == "rear" else 0.5
		i.give = float(i.get("give", 1.0)) * 0.5


# ---------------------------------------------------------------- the controls

## Presses a button. What is wrong comes back in words, or nothing.
func press(b: String) -> String:
	match b:
		"stop":
			stop = true
			cycle = ""
			held.clear()
			return ""
		"release":
			stop = false
			return ""
		"pto":
			if speed > 4.0 and not pto:
				return "The pump won't switch on above 9 mph. Slow down first."
			pto = not pto
			if not pto:
				cycle = ""
			return ""
		"throttle":
			throttle = not throttle
			return ""
		"key":
			key = not key
			return ""
		"pack", "reverse":
			var no := why_not(b)
			if no != "":
				return no
			if b == "pack" and cycle == "pack":
				return ""
			cycle = b
			step = 0
			_t = 0.0
			stalled = 0.0
			return ""
		"tip":
			var no := why_not("tip")
			if no == "":
				tipping = true
			return no
	return ""


func why_not(what: String) -> String:
	if stop:
		return "The red button is in. Pull it out first."
	if not pto:
		return "The pump is off. Switch it on in the cab."
	if faults.has("hose") and oil < 0.35:
		return "There's no oil left to move anything. Fix the leak and fill the tank first."
	match what:
		"pack", "reverse":
			if gate > 0.02:
				return "The packer is locked out while the tailgate is up. Lower it first."
			if type == "front" and arms > 0.15 and arms < 0.75:
				return "The arms are in the way of the lid. Move them all the way up or down first."
		"gate":
			if not key:
				return "The tailgate is locked. Turn its key first."
			if speed > 0.5:
				return "Stop the truck first."
		"eject":
			if gate < 0.85:
				return "The tailgate has to be all the way up before the blade goes out."
		"tip":
			if type != "rear":
				return "This truck has no tipper."
			if no_room(coming):
				return HOPPER_BUSY if cycle == "pack" else HOPPER_FULL
	return ""


## Holds a lever: -1 to 1, 0 lets go. Returns why it will not move.
func hold(lever: String, v: float) -> String:
	if v == 0.0:
		held.erase(lever)
		return ""
	var no := why_not("gate" if lever == "gate" else ("eject" if lever == "eject" and v > 0.0 else "move"))
	if no != "":
		held.erase(lever)
		return no
	if lever in ["slide", "sweep", "ram"]:
		if gate > 0.02:
			return "The packer is locked out while the tailgate is up. Lower it first."
		cycle = ""
	if v > 0.0 and _spills(lever):
		held.erase(lever)
		return HOPPER_BUSY if cycle == "pack" else HOPPER_FULL
	_said_room = false
	held[lever] = v
	return ""


## Things that keep the truck from being driven as usual: [words, the speed it is held to].
func warnings() -> Array:
	var w := []
	if gate > 0.03:
		w.append(["TAILGATE UP", 2.2])
	elif not locked:
		w.append(["TAILGATE NOT LOCKED", 4.5])
	if type == "side" and (out > 0.04 or faults.has("stow")):
		w.append(["ARM OUT", 1.4])
	if type == "front" and arms > 0.35:
		w.append(["ARMS UP", 4.5])
	if type == "rear" and tip > 0.05:
		w.append(["TIPPER UP", 1.4])
	if air < 60.0:
		w.append(["LOW AIR", 0.0])
	if heat > 0.05:
		w.append(["HOPPER HOT", 99.0])
	if overweight():
		w.append(["OVER WEIGHT", 99.0])
	return w


# ---------------------------------------------------------------- the machine at work

func pace() -> float:
	var f := lerpf(0.68, 1.0, inverse_lerp(IDLE, FAST, clampf(rpm, IDLE, FAST)))
	if faults.has("slow"):
		f *= 0.57
	if faults.has("hose") or faults.has("low"):
		f *= clampf(oil, 0.15, 1.0)
	return f


func relief() -> float:
	return 1700.0 if faults.has("slow") else float(spec.psi)


func tick(delta: float) -> void:
	var busy := cycle != "" or not held.is_empty() or tipping or (type == "rear" and tip > 0.0)
	rpm = move_toward(rpm, FAST if (throttle or cycle != "") and pto else IDLE, delta * 700.0)
	var v := pace()
	var was := [slide, sweep, ram]
	res = 0.0
	if pto and not stop:
		if cycle != "":
			_cycle(delta, v)
		_levers(delta, v)
		if type == "rear":
			_tipper(delta, v)
	_crush(was)
	# Pressure: a little to turn the pump over, more as the load answers back.
	var want := 0.0
	if pto:
		want = 180.0
		if busy and not stop:
			want = lerpf(650.0, relief(), clampf(res, 0.0, 1.0))
		if stalled > 0.0:
			want = relief()
	psi = lerpf(psi, want * (1.0 if not (faults.has("hose") or faults.has("low")) else clampf(oil, 0.1, 1.0) * 0.6), minf(1.0, delta * 5.0))
	hot_oil = move_toward(hot_oil, 92.0 if faults.has("slow") and busy else (68.0 if busy else 48.0), delta * (0.9 if busy else 0.3))
	_hiss = maxf(0.0, _hiss - delta)
	if psi > relief() * 0.96 and busy and _hiss <= 0.0:
		_hiss = 1.1
		said.emit("relief", psi)
	# A burst hose: whatever hangs, sinks.
	if faults.has("hose"):
		oil = maxf(0.0, oil - delta * (0.030 if pto else 0.004))
		if not faults.get("valve", false):
			gate = maxf(0.0, gate - delta * 0.02)
			up = maxf(0.0, up - delta * 0.03)
			arms = maxf(0.0, arms - delta * 0.02)
	if faults.has("air"):
		air = maxf(40.0, air - delta * 0.6)
	else:
		air = move_toward(air, 120.0, delta * 2.0)
	# The lock: hooks drop in when the gate is right down.
	if gate <= 0.0 and not locked and not held.has("gate") and pto:
		if faults.has("latch"):
			pass
		else:
			locked = true
			said.emit("locked", null)
	# Fire in the load feeds on being stirred.
	if heat > 0.0:
		var before := heat
		heat = minf(1.0, heat + delta / 90.0 * (2.2 if cycle == "pack" else 1.0))
		if before < 0.12 and heat >= 0.12:
			said.emit("smoke", heat)
		if before < 0.6 and heat >= 0.6:
			said.emit("fire", heat)


func _times() -> Array:
	var c := float(spec.cycle) / 17.0
	return [4.0 * c, 3.0 * c, 3.0 * c, 7.0 * c]


## Moves one of the plates toward `to` in `seconds` for the whole way; true once it is there.
func _go(name_: String, to: float, seconds: float, delta: float, v: float) -> bool:
	var now: float = get(name_)
	var f := v * lerpf(1.0, 0.42, clampf(res, 0.0, 1.0))
	if res > 1.0:
		f = 0.0
		stalled += delta
	else:
		stalled = maxf(0.0, stalled - delta * 2.0)
	now = move_toward(now, to, delta / seconds * f)
	set(name_, now)
	return is_equal_approx(now, to)


func _cycle(delta: float, v: float) -> void:
	_t += delta
	var t := _times()
	if type != "rear":
		_ram_cycle(delta, v)
		return
	if cycle == "reverse":
		# Lets go of whatever it has hold of: the lower plate opens, then both go up.
		var there := false
		if step == 0:
			there = _go("sweep", 1.0, t[0] * 0.7, delta, v)
		else:
			there = _go("slide", 0.0, t[1], delta, v)
		if there:
			step += 1
			said.emit("step", step)
			if step > 1:
				cycle = ""
				if faults.has("jam"):
					faults.jam = "free"
		return
	res = _resistance()
	var done := false
	match step:
		0: done = _go("sweep", 1.0, t[0], delta, v)
		1: done = _go("slide", 1.0, t[1], delta, v)
		2: done = _go("sweep", 0.0, t[2], delta, v)
		3: done = _go("slide", 0.0, t[3], delta, v)
	if stalled > 1.6:
		cycle = ""
		stalled = 0.0
		if full() >= 0.97:
			said.emit("full", full())
		else:
			if not faults.has("jam"):
				faults.jam = "tight"
			said.emit("jam", null)
		return
	if done:
		step += 1
		said.emit("step", step)
		if step > 3:
			_absorb()
			cycles += 1
			last_cycle = _t
			cycle = ""
			said.emit("done", _t)


func _ram_cycle(delta: float, v: float) -> void:
	res = _resistance()
	var c := float(spec.cycle)
	var there := _go("ram", 1.0 if step == 0 and cycle == "pack" else 0.0, c * (0.62 if step == 0 else 0.38), delta, v)
	if stalled > 1.6:
		cycle = ""
		stalled = 0.0
		if full() >= 0.97:
			said.emit("full", full())
		else:
			if not faults.has("jam"):
				faults.jam = "tight"
			said.emit("jam", null)
		return
	if there:
		if cycle == "reverse":
			cycle = ""
			if faults.has("jam"):
				faults.jam = "free"
			return
		if step == 0:
			_absorb()
		step += 1
		said.emit("step", step)
		if step > 1:
			cycles += 1
			last_cycle = _t
			cycle = ""
			said.emit("done", _t)


## How hard the plates have to push now, 1 being all the pump can do.
func _resistance() -> float:
	var most := relief() / 2500.0
	var push := 0.0
	var kn := 0.0
	for i in hopper:
		kn += float(TrashItem.KINDS[i.kind].get("kn", 1.0)) * float(i.get("give", 1.0)) * (1.0 - 0.4 * float(i.c)) if float(i.squeezed) > 0.0 else 0.0
	if type == "rear":
		if step == 2:
			push = (1.0 - sweep) * 0.35 * minf(1.5, hopper_full()) + kn / 95.0
		elif step == 3:
			push = 0.12 + (1.0 - slide) * 0.35 * minf(1.5, hopper_full()) + kn / 120.0 + (1.0 - slide) * 0.42 * smoothstep(0.2, 1.0, full())
			if full() > 0.97 and hopper.size() > 0 and slide < 0.6:
				push = 1.2
	elif step == 0 and cycle == "pack":
		push = 0.10 + ram * 0.40 * minf(1.5, hopper_full()) + kn / 120.0 * ram + ram * 0.42 * smoothstep(0.2, 1.0, full())
		if full() > 0.97 and hopper.size() > 0 and ram > 0.45:
			push = 1.2
	# What is wedged holds the plate from going on, never from backing off.
	if faults.get("jam", "") == "tight" and ((type == "rear" and step == 2 and sweep < 0.5) or (type == "rear" and step == 3) or (type != "rear" and cycle == "pack" and ram > 0.5)):
		push = 1.3
	# Too much at once will not go under.
	if hopper_full() > 1.45 and ((type == "rear" and step == 2 and sweep < 0.4) or (type != "rear" and cycle == "pack" and ram > 0.6)):
		push = 1.25
	return push / most


func _levers(delta: float, v: float) -> void:
	for l: String in held:
		var d: float = held[l]
		var s := 1.0
		var lo := 0.0
		match l:
			"sweep": s = _times()[0]
			"slide": s = _times()[1] if d > 0.0 else _times()[3]
			"ram": s = float(spec.cycle) * 0.55
			"gate": s = 11.0
			"eject": s = 22.0 if d > 0.0 else 12.0
			"out": s = 1.5
			"up": s = 2.1
			"grip": s = 0.7
			"arms": s = 7.4
			"forks":
				s = 2.6
				lo = -0.4
		if l == "slide" and d < 0.0 or l == "sweep" and d < 0.0:
			var was_step := step
			step = 3 if l == "slide" else 2
			res = maxf(res, _resistance())
			step = was_step
		if l == "up" and d > 0.0 and out > 0.12 and up > 0.60:
			continue
		if l == "out" and d > 0.0 and up > 0.66:
			continue
		if d > 0.0 and _spills(l):
			if not _said_room:
				_said_room = true
				said.emit("no_room", null)
			continue
		if l == "eject" and d > 0.0:
			res = maxf(res, 0.55 * smoothstep(0.0, 0.5, full()))
		if l == "gate" and d > 0.0 and locked:
			locked = false
			said.emit("unlatched", null)
		if l in ["arms", "up"] and d > 0.0:
			res = maxf(res, on_forks / (3600.0 if l == "arms" else 725.0))
			if res > 1.0:
				continue
		var was: float = get(l)
		var now := clampf(was + d * delta / s * v * lerpf(1.0, 0.6, clampf(res, 0.0, 1.0)), lo, 1.0)
		set(l, now)
		if l == "eject" and now > was and load_kg() > 0.0:
			var part := (now - was) / maxf(1.0 - was, 0.0001)
			var gone := kg * part
			kg -= gone
			m3 -= m3 * part
			for i in hopper:
				gone += float(i.kg)
				if is_instance_valid(i.node):
					i.node.queue_free()
			hopper.clear()
			hopper_kg = 0.0
			said.emit("dump", gone)
			if now >= 1.0 or kg < 5.0:
				kg = 0.0
				m3 = 0.0
				heat = 0.0
				mix.clear()
				_said_full = false
				said.emit("empty", null)
		if type == "rear" and l == "slide" and d < 0.0 and now <= 0.0 and was > 0.0:
			_absorb()
		if type != "rear" and l == "ram" and d > 0.0 and now >= 1.0 and was < 1.0:
			_absorb()


func _tipper(delta: float, v: float) -> void:
	var was := tip
	if tipping:
		tip = minf(1.0, tip + delta / 3.4 * v)
		if was < 0.72 and tip >= 0.72:
			said.emit("tip", null)
		if tip >= 1.0:
			_t += delta
			if _t > 0.9:
				tipping = false
				_t = 0.0
	elif tip > 0.0:
		tip = maxf(0.0, tip - delta / 3.4 * v)
		if tip <= 0.0:
			said.emit("drop", null)


# ---------------------------------------------------------------- crushing

func blade_angle() -> float:
	var q := TrashModels.rear(spec)
	return lerpf(q["in"], q["out"], smoothstep(0.0, 1.0, sweep))


func hinge() -> Vector2:
	var q := TrashModels.rear(spec)
	return (q.up as Vector2).lerp(q.down, slide)


func ram_face() -> float:
	return lerpf(ram_from(), float(spec.body[0]) + 0.15, smoothstep(0.0, 1.0, ram))


func ram_from() -> float:
	return -2.52 if type == "side" else -2.76


## Pushes, squeezes and breaks what the plates meet.
func _crush(was: Array) -> void:
	if hopper.is_empty():
		return
	if type == "rear":
		var q := TrashModels.rear(spec)
		var a := blade_angle()
		var h := hinge()
		var closing := sweep < float(was[1]) and slide > 0.55
		var lowering := slide > float(was[0]) and sweep > 0.5
		var rising := slide < float(was[0]) and sweep < 0.3
		var widths := 0.0
		for i in hopper:
			widths += float(i.half) * 2.0 * minf(1.0, float(i.half) * 1.9 / 2.03 * 1.4)
		var most_room := (a + 1.30) * float(q.r) * 0.8
		for i in hopper:
			var c: float = i.c
			i.squeezed = maxf(0.0, float(i.squeezed) - 0.05)
			if lowering:
				var top: float = float(q.down.y) - cos(float(i.s)) * (float(q.r) - float(i.half) - float(i.lift)) + float(i.half)
				var over := top - (h.y - 0.05)
				if over > 0.0 and float(i.s) > -0.5:
					c = maxf(c, minf(0.62, over / (float(i.half) * 2.0)))
					i.dir = Vector3(0, 1, 0.15)
					i.squeezed = 1.0
					i.lift = maxf(0.0, float(i.lift) - over * 0.5)
			if closing:
				# What lies on top comes down as the plate pulls the heap in under itself.
				i.lift = lerpf(float(i.lift), 0.0, clampf((float(was[1]) - sweep) * 2.6, 0.0, 1.0))
				var arm := maxf(0.42, float(q.r) - float(i.half) - float(i.lift))
				var edge := a - (float(i.half) * (1.0 - 0.6 * c) + 0.12) / arm
				if edge < -0.35:
					c = maxf(c, minf(0.75, (-0.35 - edge) * 0.9))
				if float(i.s) > edge:
					i.s = maxf(edge, -1.25)
					i.squeezed = 1.0
				if most_room < widths:
					c = maxf(c, minf(0.80, 1.0 - most_room / widths))
					i.dir = Vector3(0, sin(float(i.s)), cos(float(i.s)))
					i.squeezed = 1.0
			if rising and not i.get("back", false):
				c = maxf(c, lerpf(0.45, 1.0, clampf((1.0 - slide) * 1.15, 0.0, 1.0)))
				i.dir = Vector3(0, -0.9, 0.45)
				i.squeezed = 1.0
				i.carried = true
			elif sweep > 0.35:
				i.carried = false
				i.back = false
			_squeeze(i, c)
	else:
		var face := ram_face()
		var pushing := ram > float(was[2])
		var far := float(spec.body[0]) + 0.75
		var widths := 0.0
		for i in hopper:
			widths += float(i.half) * 2.0 * minf(1.0, float(i.half) * 2.0 / 2.2) * 0.75
		var left := far - face
		for i in hopper:
			i.squeezed = maxf(0.0, float(i.squeezed) - 0.05)
			if not pushing:
				continue
			var c: float = i.c
			var z := ram_from() + float(i.s) * hop_len()
			if z - float(i.half) * (1.0 - 0.7 * c) < face:
				z = face + float(i.half) * (1.0 - 0.7 * c)
				i.s = (z - ram_from()) / hop_len()
				i.squeezed = 1.0
			if left < widths:
				c = maxf(c, minf(1.0, 1.0 - left / widths))
				i.dir = Vector3(0, 0.1, 1)
				i.squeezed = 1.0
			if ram > 0.82:
				c = maxf(c, lerpf(0.5, 1.0, (ram - 0.82) / 0.18))
				i.squeezed = 1.0
			_squeeze(i, c)


func _squeeze(i: Dictionary, c: float) -> void:
	var was: float = i.c
	i.c = clampf(c, was, 1.0)
	var d: Dictionary = TrashItem.KINDS[i.kind]
	if not i.broken and i.c >= float(d.get("snap", 0.35)):
		i.broken = true
		said.emit("break", i)
		if d.get("fire", 0.0) > 0.0 and _rng.randf() < float(d.fire) and heat <= 0.0:
			heat = 0.02
	elif i.c - was > 0.0 and floorf(i.c * 7.0) > floorf(was * 7.0):
		said.emit("crunch", i)


## What has been pressed far enough joins the load; springy things come back for a second go.
func _absorb() -> void:
	var stay: Array[Dictionary] = []
	for i in hopper:
		var reached := float(i.c) > 0.55 if type == "rear" else float(i.c) > 0.4
		if reached and int(i.need) > 1:
			i.need = int(i.need) - 1
			i.c = 0.52
			i.s = 0.05 if type == "rear" else 0.7
			i.lift = 0.0
			i.carried = false
			i.back = true
			stay.append(i)
			said.emit("bounce", i)
		elif reached:
			kg += float(i.kg)
			m3 += maxf(float(i.kg) / LOOSE, float(i.m3) * float(TrashItem.KINDS[i.kind].get("left", 0.25)))
			hopper_kg -= float(i.kg)
			said.emit("absorb", i)
			if is_instance_valid(i.node):
				i.node.queue_free()
		else:
			stay.append(i)
	hopper = stay
	if full() >= 0.97 and not _said_full:
		_said_full = true
		said.emit("nearly_full", full())


## Where a thing in the hopper is, in the truck's space.
func at(i: Dictionary) -> Vector3:
	if type == "rear":
		var q := TrashModels.rear(spec)
		var r := float(q.r) - float(i.half) * (1.0 - 0.6 * float(i.c)) - float(i.lift) * (1.0 - 0.7 * float(i.c)) - 0.02
		var h: Vector2 = q.down
		if i.get("carried", false):
			h = hinge()
		return Vector3(float(i.x) * (1.0 - 0.1 * float(i.c)), h.y - cos(float(i.s)) * r, h.x + sin(float(i.s)) * r)
	return Vector3(i.x, float(spec.floor) + 0.03 + float(i.half) * (1.0 - 0.5 * float(i.c)) + float(i.lift) * (1.0 - 0.6 * float(i.c)), ram_from() + float(i.s) * hop_len())
