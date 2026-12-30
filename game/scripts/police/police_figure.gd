class_name PoliceFigure
extends Node3D
## Somebody who directs traffic, seen from outside: an officer in a junction who manages alone, or a flagger with a
## STOP/SLOW paddle at the far end of road work. They turn to whoever they are talking to, and their arms say it.

var who: Human
var officer: Officer                 # the one whose words this figure shows
var paddle: Node3D
var word := Officer.STOP             # of a flagger
var look := Vector3.FORWARD
var _hold := 0.0


static func make(role: String, seed_: int) -> PoliceFigure:
	var f := PoliceFigure.new()
	f.who = Human.make(seed_, role)
	f.add_child(f.who)
	return f


## A STOP/SLOW paddle: an octagon, red with STOP on one side and orange with SLOW in a diamond on the other.
static func sign_() -> Node3D:
	var n := Node3D.new()
	var s := Solid.new()
	s.rod(Vector3(0, 0, 0), Vector3(0, 1.75, 0), 0.016, "steel", 8)
	s.node(n, 0.1)
	var b := SignBoard.node("police paddle", func(q: SignBoard) -> void: q.paddle(0.6096))
	b.position = Vector3(0, 1.98, 0.018)
	b.rotation.y = PI
	n.add_child(b)
	return n


func give_paddle() -> void:
	paddle = sign_()
	add_child(paddle)
	paddle.position = Vector3(0.42, 0.0, -0.30)


func _process(delta: float) -> void:
	who.stand(delta)
	var stop := word == Officer.STOP
	if officer:
		# To the street it told last, then round to the others.
		_hold -= delta
		if _hold <= 0.0:
			_hold = 2.2
			var best := -1
			for i in officer.says.size():
				if best < 0 or officer.since[i] < officer.since[best]:
					best = i
			var i := best if best >= 0 and officer.since[best] < 3.0 else Dice.looks.randi() % officer.says.size()
			var h: Array = officer.site.approaches[i].heading
			look = -Vector3(h[0], 0, h[1])
			word = officer.says[i]
		stop = word == Officer.STOP
	var want := Basis.looking_at(look, Vector3.UP)
	global_basis = global_basis.orthonormalized().slerp(want, minf(1.0, delta * 5.0))
	var k := minf(1.0, delta * 7.0)
	if paddle:
		paddle.rotation.y = lerp_angle(paddle.rotation.y, PI if stop else 0.0, k)
		who._to(Human.ARM_R, 0.75, 0.0, 0.2, k)
		who._to(Human.FORE_R, 0.9, 0.0, 0.0, k)
	elif stop:
		# One arm out in front, the palm up to them.
		who._to(Human.ARM_R, 1.45, 0.0, 0.15, k)
		who._to(Human.FORE_R, 0.35, 0.0, 0.0, k)
	else:
		# Beckoning, forearm over and over.
		who._to(Human.ARM_R, 1.05, 0.0, 0.5, k)
		who._to(Human.FORE_R, 1.2 + 0.8 * sin(Dice.msec() * 0.006), 0.0, 0.0, k)
