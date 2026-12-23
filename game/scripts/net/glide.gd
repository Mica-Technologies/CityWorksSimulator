class_name Glide
extends RefCounted
## Takes something of another player's from place to place at an even pace, though word of where it is comes only ten or
## fifteen times a second: from where it is seen to where it was last said to be, in about the time between two words.

const SPAN := 0.1

var at := Transform3D.IDENTITY       # where it is seen
var goal := Transform3D.IDENTITY
var over := 1.0                      # how far past the goal it may go on while the next word is late
var _from := Transform3D.IDENTITY
var _span := SPAN                    # seconds between two words
var _since := 0.0


static func make(where: Transform3D, over_ := 1.0) -> Glide:
	var g := Glide.new()
	g.over = over_
	g.jump(where)
	return g


## There at once.
func jump(to: Transform3D) -> void:
	at = to
	goal = to
	_from = to
	_since = 0.0


func aim(to: Transform3D) -> void:
	# After a silence the time since the last word says nothing about the next.
	_span = lerpf(_span, clampf(_since, 0.02, 0.25), 0.2) if _since < 0.4 else SPAN
	_from = at
	goal = to
	_since = 0.0


func step(delta: float) -> Transform3D:
	_since += delta
	at = _from.interpolate_with(goal, minf(_since / _span, over))
	return at


## Nothing has been heard for a while and it is where it should be.
func there() -> bool:
	return _since > _span + 0.2
