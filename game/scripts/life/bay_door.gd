class_name BayDoor
extends AnimatableBody3D
## A sectional door big enough for a truck: its panels run up their tracks and back under the
## ceiling. [E] works it, and it opens by itself for a vehicle the player is driving.

const SPEED := 0.42      # of the whole way, a second

var home: MapBuilder
var width := 4.0
var height := 4.0
var open := 0.0
var want := false
var _panels: Array[Node3D] = []
var _shape: CollisionShape3D
var _wait := 0.0


func setup(b: MapBuilder, w: float, h: float, color := "red") -> BayDoor:
	home = b
	width = w
	height = h
	sync_to_physics = false
	add_to_group("mountable")
	var n := maxi(4, roundi(h / 0.62))
	var ph := h / n
	for i in n:
		var k := Props.Parts.new()
		k.box(color, Vector3(-w / 2, 0.004, -0.025), Vector3(w / 2, ph - 0.004, 0.025), 0.006)
		var cols := maxi(3, roundi(w / 0.9))
		for c in cols:
			var x0 := -w / 2 + w * c / cols + 0.09
			var x1 := -w / 2 + w * (c + 1) / cols - 0.09
			for z in [-0.0265, 0.0265]:
				if i == n - 2 or i == n - 3:
					k.box("black", Vector3(x0, 0.09, minf(z, z * 0.9)), Vector3(x1, ph - 0.09, maxf(z, z * 0.9)), 0.0)
				else:
					k.box(color, Vector3(x0, 0.07, minf(z * 1.2, z)), Vector3(x1, ph - 0.07, maxf(z * 1.2, z)), 0.004)
		if i == 0:
			k.box("rubber", Vector3(-w / 2, 0, -0.03), Vector3(w / 2, 0.02, 0.03), 0.0)
		var mi := MeshInstance3D.new()
		mi.mesh = k.mesh(b)
		var hold := Node3D.new()
		hold.add_child(mi)
		add_child(hold)
		_panels.append(hold)
	_shape = CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(w, h, 0.08)
	_shape.shape = box
	_shape.position.y = h / 2
	add_child(_shape)
	_lay()
	set_process(true)
	return self


## Each panel goes up; above the opening it lies back along the ceiling (+Z, into the building).
func _lay() -> void:
	var ph := height / _panels.size()
	for i in _panels.size():
		var s := i * ph + open * height
		var over := s + ph - height
		if over <= 0.0:
			_panels[i].transform = Transform3D(Basis(), Vector3(0, s, 0))
		elif s >= height:
			_panels[i].transform = Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(0, height + 0.06, s - height))
		else:
			var a := over / ph * PI / 2.0
			_panels[i].transform = Transform3D(Basis(Vector3.RIGHT, a), Vector3(0, minf(s, height), 0))


func _process(delta: float) -> void:
	_wait -= delta
	if _wait <= 0.0:
		_wait = 0.3
		for p: Player in get_tree().get_nodes_in_group("player"):
			if p.truck and not home.shell:
				var gap := p.global_position.distance_to(global_position)
				if gap < 13.0:
					want = true
				elif gap > 22.0 and gap < 40.0:
					want = false
	var to := 1.0 if want else 0.0
	if open == to:
		return
	open = move_toward(open, to, SPEED * delta)
	_shape.disabled = open > 0.55
	_lay()


func interaction_text() -> String:
	if home.shell:
		return "Locked: this building is not part of the game you started"
	return "[E] %s the bay door" % ("Close" if want else "Open")


func interact(_who: Node) -> void:
	if not home.shell and home.power:
		want = not want
