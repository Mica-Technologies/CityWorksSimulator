class_name PatientBody
extends Node3D
## The patient as the player sees them: a person who sits, lies or sits on the ground, and the parts of them that can be
## pointed at. There is never a wound to look at: what is wrong is said in words.

const LIE := -0.80                  # where the soles are, lying down
const BACK := 0.45                  # how far the back of the stretcher tips up, in radians
const RAISED := {"head": Vector3(0, 0.26, -0.04), "chest": Vector3(0, 0.14, -0.05), "arm": Vector3(0, 0.12, -0.03)}
const ZONES := ["head", "chest", "arm", "hand", "finger", "leg"]

var who: Human
var pose := "sit"                   # sit, ground, lie, stand
var raised := false                 # lying with the back up
var zones := {}
var _figure := Node3D.new()
var _seat: MeshInstance3D
var _was := ""


static func make(p: Patient, seed_: int, role := "") -> PatientBody:
	var b := PatientBody.new()
	# The same number is always the same person, so look for one who fits.
	for i in 400:
		var k := Look.of(seed_ + i, role)
		if k.woman == p.woman and absf(k.age - clampf((p.age - 20) / 65.0, 0.1, 0.95)) < 0.22 and k.leg != "skirt" and k.leg != "dress":
			b.who = Human.make(seed_ + i, role)
			break
	if b.who == null:
		b.who = Human.make(seed_, role)
	b.who.look.carry = ""
	if role != "firefighter":
		b.who.look.hat = ""
	return b


func _ready() -> void:
	add_child(_figure)
	_figure.add_child(who)
	for z: String in ZONES:
		zones[z] = Usable.make(self, Vector3.ZERO, Vector3(0.24, 0.24, 0.24), z)
	_seat = MeshInstance3D.new()
	_seat.mesh = Ambulance.bag("seat")
	add_child(_seat)
	_place()


func set_pose(what: String) -> void:
	pose = what
	_place()


## Where each part is in this pose, in the patient's own space: they face -Z, and lying down the head is at +Z.
func _spots() -> Dictionary:
	match pose:
		"sit": return {"head": Vector3(0, 1.27, -0.05), "chest": Vector3(0, 0.94, -0.10), "arm": Vector3(-0.30, 0.92, 0), "hand": Vector3(-0.24, 0.68, -0.34), "finger": Vector3(0.24, 0.68, -0.34), "leg": Vector3(0, 0.28, -0.46)}
		"ground": return {"head": Vector3(0, 0.86, 0.0), "chest": Vector3(0, 0.52, -0.05), "arm": Vector3(-0.30, 0.50, 0.05), "hand": Vector3(-0.32, 0.22, -0.28), "finger": Vector3(0.32, 0.22, -0.28), "leg": Vector3(0, 0.13, -0.80)}
		"stand": return {"head": Vector3(0, 1.58, 0), "chest": Vector3(0, 1.25, -0.05), "arm": Vector3(-0.28, 1.2, 0), "hand": Vector3(-0.30, 0.85, 0), "finger": Vector3(0.30, 0.85, 0), "leg": Vector3(0, 0.3, 0)}
	return {"head": Vector3(0, 0.20, 0.76), "chest": Vector3(0, 0.20, 0.43), "arm": Vector3(-0.32, 0.17, 0.42), "hand": Vector3(-0.34, 0.15, 0.0), "finger": Vector3(0.34, 0.15, 0.0), "leg": Vector3(0, 0.16, -0.48)}


func _place() -> void:
	_was = pose
	var at := _spots()
	for z: String in zones:
		(zones[z] as Usable).position = at[z] + (RAISED.get(z, Vector3.ZERO) if raised and pose == "lie" else Vector3.ZERO)
	_seat.visible = pose == "sit"
	_figure.rotation = Vector3(PI / 2.0, 0, 0) if pose == "lie" else Vector3.ZERO
	_figure.position = Vector3(0, 0.13, LIE) if pose == "lie" else (Vector3(0, -0.36, 0) if pose == "ground" else Vector3.ZERO)


## Only what can be pointed at now is there to be pointed at.
func live(on: bool) -> void:
	for z: String in zones:
		(zones[z] as Usable).collision_layer = Usable.LAYER if on else 0


func _process(delta: float) -> void:
	if not who.is_node_ready():
		return
	match pose:
		"stand": who.stand(delta)
		"sit": who.sit(delta)
		"ground":
			who.sit(delta)
			for side in 2:
				var th: int = [Human.THIGH_L, Human.THIGH_R][side]
				who._to(th, 1.52, (0.10 if side == 0 else -0.10), 0.0)
				who._to(th + 1, -0.22, 0.0, 0.0)
				who._to([Human.ARM_L, Human.ARM_R][side], 0.10, 0.0, 0.22 if side == 1 else -0.22)
				who._to([Human.FORE_L, Human.FORE_R][side], 0.35, 0.0, 0.0)
		_:
			who.lie(delta)
			who._to(Human.ARM_L, 0.05, 0.0, -0.22)
			who._to(Human.ARM_R, 0.05, 0.0, 0.22)
			who._to(Human.FORE_R, 0.15, 0.0, 0.0)
			if raised:
				# The trunk comes up from the hips with the back of the stretcher, and the legs stay where they are.
				who._to(Human.HIPS, -BACK, 0.0, 0.0)
				who._to(Human.THIGH_L, BACK, 0.0, -0.06)
				who._to(Human.THIGH_R, BACK, 0.0, 0.06)
				who._to(Human.SHIN_L, 0.0, 0.0, 0.0)


## Somebody who works beside the player: walks after them, stands, or kneels at the patient.
class Partner:
	extends Node3D
	var who: Human
	var to := Vector3.INF               # where they mean to be
	var facing := Vector3.INF
	var kneel := false
	var press := false
	var ground := Callable()
	var _t := 0.0

	static func make(h: Human) -> Partner:
		var p := Partner.new()
		p.who = h
		p.add_child(h)
		return p

	func _process(delta: float) -> void:
		if to == Vector3.INF or not who.is_node_ready():
			return
		_t += delta
		var way := to - global_position
		way.y = 0.0
		var far := way.length()
		if far > 22.0:
			global_position = to
			far = 0.0
		var v := 0.0
		if far > 0.25:
			v = minf(3.2 if far > 4.0 else 1.6, far / maxf(delta, 0.001))
			global_position += way.normalized() * v * delta
			rotation.y = lerp_angle(rotation.y, atan2(-way.x, -way.z), 1.0 - exp(-delta * 8.0))
		elif facing != Vector3.INF:
			var f := facing - global_position
			rotation.y = lerp_angle(rotation.y, atan2(-f.x, -f.z), 1.0 - exp(-delta * 8.0))
		if ground.is_valid():
			global_position.y = lerpf(global_position.y, ground.call(global_position), 1.0 - exp(-delta * 12.0))
		if v > 0.1 or not kneel:
			who.walk(v, delta)
			return
		# On both knees, the trunk over the patient; with compressions, straight arms that go down and up.
		var k := 1.0 - exp(-delta * 7.0)
		var push := 0.5 + 0.5 * sin(_t * TAU * 1.83) if press else 0.0
		who._hips(Vector3(0, 0.50, 0), k)
		who._to(Human.HIPS, 0.0, 0.0, 0.0, k)
		who._to(Human.SPINE, -0.45 - push * 0.10, 0.0, 0.0, k)
		who._to(Human.CHEST, -0.30, 0.0, 0.0, k)
		who._to(Human.HEAD, -0.15, 0.0, 0.0, k)
		for side in 2:
			var sg := -1.0 if side == 0 else 1.0
			var th: int = [Human.THIGH_L, Human.THIGH_R][side]
			who._to(th, 0.05, 0.0, sg * 0.10, k)
			who._to(th + 1, -1.60, 0.0, 0.0, k)
			who._to(th + 2, -0.9, 0.0, 0.0, k)
			who._to([Human.ARM_L, Human.ARM_R][side], 1.05 if press else 0.8, 0.0, -sg * (0.16 if press else 0.0), k)
			who._to([Human.FORE_L, Human.FORE_R][side], 0.06 if press else 0.6, 0.0, 0.0, k)
