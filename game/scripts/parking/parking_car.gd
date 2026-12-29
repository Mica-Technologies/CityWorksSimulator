class_name ParkingCar
extends Truck
## Parking enforcement's small car: two amber lamps on its roof, an eye for license plates on each side of it, and a
## tray behind the hatch with wheel boots, ticket envelopes and a vest.
##
## It is `ParkingCar.make()`, and stands by itself in the yard as `Vehicles.mesh("parking")`. Whoever works with it puts
## a Usable at one of PLACES on `tray`, which only shows, and is only within reach, while the hatch is up.

signal hatch(up: bool)

## Where things lie on the tray, from its middle: [place, size to point at].
const PLACES := {
	"boot": [Vector3(-0.34, 0.13, 0.0), Vector3(0.44, 0.30, 0.52)],
	"paper": [Vector3(0.12, 0.09, 0.10), Vector3(0.30, 0.18, 0.34)],
	"vest": [Vector3(0.44, 0.06, 0.06), Vector3(0.28, 0.12, 0.40)],
}

var lights := false                  # the amber lamps
var open_ := false
var tray := Node3D.new()
var _gate := Node3D.new()
var _half: float = Vehicles.LENGTH.parking / 2.0


static func make() -> ParkingCar:
	return ParkingCar.new()


func _ready() -> void:
	GameState.truck = self
	kind = "parking"
	eyes = CabKit.eye(kind)
	collision_layer = 2
	collision_mask = 3
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	var mi := MultiMeshInstance3D.new()
	_view = MultiMesh.new()
	_view.transform_format = MultiMesh.TRANSFORM_3D
	_view.use_colors = true
	_view.use_custom_data = true
	_view.mesh = Vehicles.mesh(kind)
	_view.instance_count = 1
	_view.set_instance_transform(0, Transform3D.IDENTITY)
	_view.set_instance_color(0, Fleet.colour(kind))
	mi.multimesh = _view
	add_child(mi)
	var cs := CollisionShape3D.new()
	_shape = BoxShape3D.new()
	_shape.size = Vector3(1.70, 1.2, _half * 2.0)
	cs.shape = _shape
	cs.position.y = 0.92
	add_child(cs)
	for s: float in [-1.0, 1.0]:
		var l := SpotLight3D.new()
		l.position = Vector3(s * 0.62, 0.70, -_half - 0.08)
		l.rotation_degrees.x = -3.0
		l.spot_range = 55.0
		l.spot_angle = 32.0
		l.light_energy = 11.0
		l.light_color = Color(1.0, 0.95, 0.87)
		l.visible = false
		add_child(l)
		_heads.append(l)
	_beacon.position = Vector3(0, 1.95, 0.09)
	_beacon.omni_range = 12.0
	_beacon.light_color = Color(1.0, 0.55, 0.08)
	_beacon.visible = false
	add_child(_beacon)
	_engine.stream = Sounds.motor()
	_engine.unit_size = 3.0
	_engine.max_distance = 45.0
	add_child(_engine)
	for s: float in [-1.0, 1.0]:
		var u := Usable.make(self, Vector3(s * 0.88, 0.90, -0.27), Vector3(0.14, 1.1, 1.0), "Driver's door" if s < 0.0 else "Passenger door", func() -> void: get_in(GameState.player), "Get in and drive")
		u.second_hint = func() -> String: return "Turn the amber lights " + ("off" if lights else "on")
		u.second = switch_lights
		_cab_doors.append(u)
	_behind()


func working() -> bool:
	return lights


## What it looks like just now, for others too.
func shown() -> String:
	return kind + (":lit" if lights else "")


func set_lights(on: bool) -> void:
	if lights != on:
		lights = on
		_redress()


func switch_lights() -> void:
	set_lights(not lights)


func hints() -> Array:
	return [[Keys.title("forward") + " " + Keys.title("back"), "drive, brake"], [Keys.title("jump"), "hard brake"], [Keys.title("handbrake"), "handbrake"], [Keys.title("use"), "get out"]]


## It carries no cones.
func set_cones(_on: bool) -> void:
	pass


func can_reach(_p: Vector3) -> bool:
	return false


func get_in(pl: Player) -> void:
	set_open(false)
	super(pl)


# ---------------------------------------------------------------- behind the hatch

func _behind() -> void:
	# The hatch as it stands open, hinged at the back of the roof, and the dark opening it leaves.
	add_child(_gate)
	_solid(_gate, func(s: Solid) -> void:
		var top := Vector3(0, 1.53, _half - 0.42)
		s.at = Transform3D(Basis(Vector3.RIGHT, 0.10), top + Vector3(0, 0.03, 0.02))
		s.box(Vector3(0, 0.0, 0.33), Vector3(0.62, 0.018, 0.33), "white", 0.015)
		s.box(Vector3(0, -0.021, 0.31), Vector3(0.52, 0.004, 0.24), "screen", 0.0)
		s.box(Vector3(0, -0.030, 0.80), Vector3(0.66, 0.030, 0.16), "white", 0.02)
		s.at = Transform3D.IDENTITY
		for m: float in [-1.0, 1.0]:
			s.rod(Vector3(m * 0.60, 1.02, _half - 0.02), Vector3(m * 0.57, 1.54, _half + 0.02), 0.010, "steel", 6)
		s.box(Vector3(0, 0.80, _half + 0.006), Vector3(0.62, 0.19, 0.006), "black", 0.002)
		var way := Vector3(0, 0.43, -0.31)
		s.box(Transform3D(Basis(Vector3.RIGHT, -atan2(-way.z, way.y)), Vector3(0, 1.235, _half - 0.165)), Vector3(0.58, 0.24, 0.006), "black", 0.002))
	tray.name = "Tray"
	tray.position = Vector3(0, 0.62, _half + 0.24)
	add_child(tray)
	_solid(tray, func(s: Solid) -> void:
		s.box(Vector3(0, -0.02, 0.05), Vector3(0.62, 0.02, 0.34), "trim", 0.008)
		s.box(Vector3(0, 0.03, 0.385), Vector3(0.62, 0.06, 0.012), "steel", 0.004)
		for m: float in [-0.62, 0.62]:
			s.box(Vector3(m, 0.03, 0.05), Vector3(0.010, 0.06, 0.34), "steel", 0.004)
		# Two wheel boots, one on the other: a yellow plate, the jaw that goes round the tire, and a lock.
		for i in 2:
			s.at = Transform3D(Basis(Vector3.UP, 0.12 * i), PLACES.boot[0] + Vector3(0, -0.07 + i * 0.13, 0.05))
			s.rod(Vector3(0, -0.02, 0), Vector3(0, 0.015, 0), 0.165, "#e0a80c:0.5", 18)
			s.box(Vector3(0, 0.015, -0.17), Vector3(0.05, 0.035, 0.09), "#e0a80c:0.5", 0.01)
			s.box(Vector3(0, 0.045, -0.24), Vector3(0.09, 0.02, 0.025), "#b3271e:0.5", 0.008)
			s.rod(Vector3(0, 0.015, 0), Vector3(0, 0.045, 0), 0.045, "steel", 12)
		s.at = Transform3D.IDENTITY
		# A carton of envelopes with the next ones standing in it.
		var c: Vector3 = PLACES.paper[0]
		s.box(c + Vector3(0, -0.03, 0), Vector3(0.12, 0.06, 0.14), "#9a7448:0.9", 0.004)
		for i in 9:
			s.box(c + Vector3(0, 0.02, -0.11 + i * 0.027), Vector3(0.10, 0.055, 0.004), "#d98a1c:0.8" if i % 2 else "#efe7d2:0.8", 0.0)
		# The vest, folded.
		c = PLACES.vest[0]
		s.box(c + Vector3(0, -0.02, 0), Vector3(0.12, 0.028, 0.17), "#b6d416:0.9", 0.02)
		s.box(c + Vector3(0, 0.010, 0), Vector3(0.122, 0.003, 0.03), "#d9dcdc:0.4", 0.002))
	var u := Usable.make(self, Vector3(0, 1.02, _half + 0.02), Vector3(1.2, 0.9, 0.14), "Hatch", func() -> void: set_open(not open_), func() -> String: return "Close it" if open_ else "Open it")
	u.reach = 3.0
	bins.append(u)
	set_open(false)


func _solid(parent: Node3D, make_: Callable) -> void:
	var s := Solid.new()
	make_.call(s)
	s.node(parent, 0.1)


func set_open(yes: bool) -> void:
	open_ = yes
	tray.visible = yes
	_gate.visible = yes
	for c in tray.get_children():
		if c is Usable:
			(c as Usable).collision_layer = Usable.LAYER if yes else 0
	hatch.emit(yes)
