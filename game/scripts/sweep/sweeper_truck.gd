class_name SweeperTruck
extends RoadTruck
## The street sweeper: brooms that fetch the dirt out of the gutter, a head that blows it loose and sucks it up, water for
## the dust, and a hopper that fills and has to be tipped out in the yard. What it does to a street is in DirtField.

signal full                          # nothing more goes into the hopper
signal dry_                          # the water is used up
signal poured(m3: float, at: Vector3)

const HOPPER := 5.5                  # cubic metres
const TANK := 230.0                  # gallons
const DRINKS := 0.13                 # gallons to a metre swept
const GOOD := 4.6                    # metres a second, 10 mph: faster than this it leaves a trail
const ARM := 1.72                  # how far its right broom reaches, from the middle of the truck
const HEAD := 1.24                   # and its head and left broom to the other side
## [its name in Keys.LIST, the lever or switch, words]
const KEYS := [["sweep_brooms", "brooms", "Brooms down, up"], ["sweep_head", "head", "Pickup head down, up"], ["sweep_fan", "fan", "Fan"], ["sweep_water", "water", "Water"], ["sweep_tip", "tip", "Tip the hopper"]]

var dirt: DirtField                  # the streets that have any, or nothing
var brooms := false
var head := false
var fan := false
var water := false
var tip := false                     # the hopper goes up, or down again
var load_ := 0.0                     # cubic metres in the hopper
var tank := TANK
var may_tip := Callable()            # why it cannot be tipped out here, or ""
var raining := false                 # and so there is no dust
var under := []                      # what DirtField.find says of the curb beside it
var dusty := 0.0                     # metres swept with no water
var trail := 0.0                     # and too fast
var against := 0.0                   # and the wrong way up the street
var swept := 0.0                     # metres of curb
var picked := 0.0                    # cubic metres since the job began
var _parts := {}
var _lean := 0.0                     # how far the hopper is up, 0 to 1
var _drop_ := 0.0                    # how far the brooms are down
var _low := 0.0                      # and the head
var _last := Vector3.INF
var _done := []                      # the curb and the cell that was swept last
var _busy := 0.0
var _roar := AudioStreamPlayer3D.new()
var _brush := AudioStreamPlayer3D.new()
var _spray: GPUParticles3D
var _dust: GPUParticles3D
var _pour: GPUParticles3D


static func make() -> RoadTruck:
	return SweeperTruck.new()


func rack() -> Dictionary:
	return {}


func holds() -> Dictionary:
	return {}


func _bed() -> Mesh:
	return SweepModels.bed()


func _ready() -> void:
	kind = "sweeper"
	burns = "sweeper"
	number = 438
	super()
	var h := Node3D.new()
	h.position = SweepModels.HINGE
	add_child(h)
	_mesh(h, SweepModels.hopper(), 0.45)
	var d := Node3D.new()
	d.position = SweepModels.LID - Vector3(0, SweepModels.HINGE.y, 0)
	h.add_child(d)
	_mesh(d, SweepModels.door(), 0.45)
	_parts = {"hopper": h, "door": d}
	for e: float in [-1.0, 1.0]:
		var a := Node3D.new()
		a.position = Vector3(e * 0.92, 0, -0.37)
		add_child(a)
		var arm := _mesh(a, SweepModels.arm(), 0.6)
		if e < 0.0:
			arm.rotation.y = PI
		var b := Node3D.new()
		a.add_child(b)
		_mesh(b, SweepModels.broom(), 0.6)
		_parts["arm" + ("l" if e < 0.0 else "r")] = a
		_parts["broom" + ("l" if e < 0.0 else "r")] = b
	var q := Node3D.new()
	q.position = Vector3(0, 0, 0.45)
	add_child(q)
	_mesh(q, SweepModels.head(), 0.6)
	_parts.head = q
	_mesh(self, SweepModels.hose(), 0.5)
	# The board of lamps stands on the hopper and goes up with it.
	for n in get_children():
		if n is MeshInstance3D and n.position.z == 3.0 and n.position.y > 2.3:
			n.position += Vector3(0, 0.44, -0.16)
			n.reparent(h)
	_roar.stream = TrashSounds.pump()
	_roar.unit_size = 5.0
	_roar.max_distance = 70.0
	_roar.position = Vector3(0, 1.8, -1.0)
	add_child(_roar)
	_brush.stream = TrashSounds.roll()
	_brush.unit_size = 4.0
	_brush.max_distance = 50.0
	add_child(_brush)
	_spray = SweepModels.stream(self, Vector3(0, 0.42, -4.22), "spray", Vector3(1.1, 0.02, 0.03))
	_dust = SweepModels.stream(self, Vector3(0.4, 0.3, 0.2), "dust", Vector3(1.0, 0.1, 0.6))
	_pour = SweepModels.stream(self, Vector3(0, 1.25, 3.05), "pour", Vector3(0.7, 0.2, 0.1))
	_pose()


func _solids() -> void:
	for q: Array in [[Vector3(0, 1.55, -3.05), Vector3(2.1, 2.0, 2.1)], [Vector3(0, 1.75, -1.75), Vector3(2.06, 1.9, 1.5)], [Vector3(0, 1.75, 1.05), Vector3(2.26, 1.9, 4.1)]]:
		var cs := CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = q[1]
		cs.shape = b
		cs.position = q[0]
		add_child(cs)


func _racks() -> void:
	var pl := TrashModels.places(P)
	for e: float in [-1.0, 1.0]:
		Usable.make(self, Vector3(e * 1.10, 1.55, float(pl.front) + 0.56), Vector3(0.14, 1.5, 0.95), "Driver's door" if e < 0.0 else "Passenger door", func() -> void: get_in(GameState.player), "Get in and drive")


func _words() -> void:
	var pl := TrashModels.places(P)
	var ink := Color(0.10, 0.12, 0.14)
	for e: float in [-1.0, 1.0]:
		_word("CITY OF " + Maps.city().to_upper(), Vector3(e * 1.028, 1.42, float(pl.front) + 0.56), PI / 2.0 * e, 0.058, ink)
		_word("STREET SWEEPING", Vector3(e * 1.028, 1.30, float(pl.front) + 0.56), PI / 2.0 * e, 0.048, ink)
		_word(str(number), Vector3(e * 1.028, 1.10, float(pl.front) + 0.56), PI / 2.0 * e, 0.12, ink)
	_word("KEEP BACK 200 FEET", Vector3(0, 0.735, 3.104), 0.0, 0.055)


# ---------------------------------------------------------------- the levers

func all_back() -> bool:
	return true


func reset() -> void:
	brooms = false
	head = false
	fan = false
	water = false
	tip = false
	dusty = 0.0
	trail = 0.0
	against = 0.0
	swept = 0.0
	picked = 0.0
	mode = "off"
	_done = []


func stowed() -> bool:
	return not (brooms or head or fan or water or tip) and _lean < 0.02


## A lever or a switch of the cab, by its name in KEYS.
func push(what: String) -> void:
	match what:
		"brooms": brooms = not brooms
		"head": head = not head
		"fan": fan = not fan
		"water":
			if not water and tank <= 0.0:
				GameState.toast.emit("The water tank is empty. Fill it at the yard.", "warn")
				return
			water = not water
		"tip":
			if not tip:
				var why: String = may_tip.call() if may_tip.is_valid() else ""
				if absf(speed) > 0.2:
					why = "Stop the truck first."
				elif brooms or head:
					why = "Lift the brooms and the pickup head first."
				if why != "":
					GameState.toast.emit(why, "warn")
					return
			tip = not tip
	_air.play()


func _unhandled_input(e: InputEvent) -> void:
	if driver == null or driver.frozen or not e is InputEventKey or e.echo or not e.pressed:
		return
	for k: Array in KEYS:
		if e.is_action(k[0]):
			push(k[1])


func turn_board() -> void:
	pass


func drive(delta: float, gas: float, turn: float, brake: bool) -> void:
	# With the hopper in the air it stays where it is.
	if _lean > 0.02 and gas != 0.0:
		gas = 0.0
		brake = true
	super(delta, gas, turn, brake)


func _physics_process(delta: float) -> void:
	super(delta)
	work()


## What it has done to the street since the last time it was asked.
func work() -> void:
	if dirt == null or dirt.curbs.is_empty():
		under = []
		return
	var here := global_position
	if _last == Vector3.INF or _last.distance_to(here) > 30.0:
		_last = here
		_done = []
	var went := Vector2(here.x - _last.x, here.z - _last.z)
	if went.length() < 0.3:
		return
	var f := Vector2(-global_basis.z.x, -global_basis.z.z).normalized()
	var ahead := went.dot(f) > 0.0
	_last = here
	under = dirt.find(Vector2(here.x, here.z))
	if under.is_empty() or not ahead or not (brooms or head):
		_done = []
		return
	var c: DirtField.Curb = under[0]
	var way: Vector2 = TrashRoute.on(dirt.net.edges[c.e], under[1])[1]
	var with := way.dot(f) * (1.0 if c.side == 0 else -1.0)
	if absf(with) < 0.5:
		return
	var i := c.cell(under[1])
	if not _done.is_empty() and _done[0] == c and _done[1] == i:
		return
	var from := i
	if not _done.is_empty() and _done[0] == c:
		from = int(_done[1]) + (1 if i > int(_done[1]) else -1)
	_done = [c, i]
	var pace := absf(speed)
	# The broom only throws it before the head, and the head only takes what the fan pulls.
	var pull := (0.97 - 0.62 * clampf((pace - GOOD - 0.6) / 5.0, 0.0, 1.0)) if fan else 0.12
	var spray := water and tank > 0.0
	# Going against the traffic the curb is on its left, where the broom does not reach as far.
	var x: float = under[2]
	var x0 := x - (ARM if with > 0.0 else HEAD)
	var x1 := x + (HEAD if with > 0.0 else ARM)
	var got := 0.0
	var k := from
	while true:
		got += dirt.sweep(c, k, x0, x1, pull if brooms and head else (0.10 if brooms else 0.0), pull if head else 0.0, spray, HOPPER - load_ - got)
		swept += c.long()
		if spray:
			tank = maxf(0.0, tank - DRINKS * c.long())
		elif got > 0.0 and not raining:
			dusty += c.long()
		if pace > GOOD + 1.8 and head:
			trail += c.long()
		if with < 0.0:
			against += c.long()
		if k == i:
			break
		k += 1 if i > k else -1
	_busy = 0.6 if got > 0.0 else 0.0
	if water and tank <= 0.0:
		water = false
		dry_.emit()
	if got > 0.0:
		load_ += got
		picked += got
		if load_ >= HOPPER - 0.02:
			load_ = HOPPER
			full.emit()


# ---------------------------------------------------------------- every frame

func _process(delta: float) -> void:
	# The board says caution while it is at work, as the beacons do.
	mode = "caution" if driver and (brooms or head or fan or _lean > 0.02) else "off"
	super(delta)
	# It stands in the street for hours: its beacon is for the drivers behind, not for the one in the cab.
	_beacon.light_energy *= 0.3
	var moved := _drop_ != (1.0 if brooms else 0.0) or _low != (1.0 if head else 0.0) or _lean != (1.0 if tip else 0.0)
	if moved:
		_drop_ = move_toward(_drop_, 1.0 if brooms else 0.0, delta * 1.1)
		_low = move_toward(_low, 1.0 if head else 0.0, delta * 1.2)
		_lean = move_toward(_lean, 1.0 if tip else 0.0, delta * 0.16)
		_pose()
	var turning := brooms and driver != null
	if turning:
		_parts.brooml.rotation.y -= delta * 7.0
		_parts.broomr.rotation.y += delta * 7.0
	_busy = maxf(0.0, _busy - delta)
	_spray.emitting = water and driver != null and (brooms or head)
	_dust.emitting = _busy > 0.0 and not water and not raining and absf(speed) > 0.5
	var out := _lean > 0.55 and load_ > 0.0
	_pour.emitting = out
	if out:
		var m3 := minf(load_, delta * 1.1)
		load_ -= m3
		if load_ < 0.02:
			m3 += load_
			load_ = 0.0
		poured.emit(m3, to_global(Vector3(0, 0, 4.8)))
	_hum(_roar, fan and driver != null, 0.9 + 0.1 * absf(speed) / GOOD, -7.0)
	_hum(_brush, turning and absf(speed) > 0.3, 1.3, -10.0)
	if driver:
		_dash.text = "HOPPER %d%%\nWATER %d gal\nCURB %s" % [roundi(load_ / HOPPER * 100.0), int(tank), "%.1f ft" % curb_feet() if curb_feet() < 12.0 else "--"]


## From its side to the curb, in feet. 99 where there is none to sweep.
func curb_feet() -> float:
	return maxf(0.0, (float(under[2]) - 1.16) / 0.3048) if not under.is_empty() else 99.0


func _hum(a: AudioStreamPlayer3D, on: bool, pitch: float, db: float) -> void:
	if a.playing != on:
		if on:
			a.play()
		else:
			a.stop()
	if on:
		a.pitch_scale = pitch
		a.volume_db = db


func _pose() -> void:
	for e: float in [-1.0, 1.0]:
		var side := "l" if e < 0.0 else "r"
		var u := smoothstep(0.0, 1.0, _drop_)
		_parts["arm" + side].position = Vector3(e * lerpf(0.62, 0.94, u), lerpf(0.30, 0.0, u), -0.37)
		_parts["broom" + side].position.x = e * 0.22
		# A little toward the gutter, so that the outer edge does the work.
		_parts["arm" + side].rotation.z = -e * 0.06 * u
	_parts.head.position.y = lerpf(0.20, 0.015, _low)
	_parts.hopper.rotation.x = smoothstep(0.0, 1.0, _lean) * 0.86
	_parts.door.rotation.x = -clampf(_lean * 2.2, 0.0, 1.0) * 1.25
