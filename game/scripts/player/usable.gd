class_name Usable
extends StaticBody3D
## Something the player can point at. `label` names it, `hint` says what to do, `act` does it.
## Any of these may be a Callable that works it out at the time.

const LAYER := 8

var label: Variant = ""
var hint: Variant = ""
var act := Callable()
var second := Callable()            # the other thing it does (F)
var second_hint: Variant = ""
var hold := 0.0                     # seconds the key has to be held
var probe := ""                     # a test point for the meter
var part := ""                      # a part that can be pulled and replaced, for the tag
var reach := 2.4
var view := Transform3D.IDENTITY    # where to look from when it is opened up close
var fallback: Usable = null         # what this counts as from farther away
var info := {}


static func make(parent: Node3D, at: Vector3, size: Vector3, name_: Variant, act_ := Callable(), hint_: Variant = "") -> Usable:
	var u := Usable.new()
	u.collision_layer = LAYER
	u.collision_mask = 0
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	cs.shape = b
	u.add_child(cs)
	u.position = at
	u.label = name_
	u.act = act_
	u.hint = hint_
	parent.add_child(u)
	return u


## Takes it away. It is still what the player points at until the next look, and by then it may belong to a job that is over,
## so it has nothing more to say and does nothing.
func retire() -> void:
	label = ""
	hint = ""
	second_hint = ""
	act = Callable()
	second = Callable()
	queue_free()


static func say(v: Variant) -> String:
	return str(v.call()) if v is Callable else str(v)
