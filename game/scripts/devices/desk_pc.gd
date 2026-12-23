class_name DeskPc
extends Node3D
## The computer on the desk at the crew's own shop: sit down, and the day's work, the parts and the books are
## on it. Placed over the monitor that the desk already has.

const SCREEN := Vector2(0.536, 0.313)
const PIXELS := Vector2i(1370, 800)

var game: Game
var screen: TouchScreen
var seat: Usable
var _t := 0.0


## `at` is the middle of the desk's top; its front, where the chair is, faces the way this node's -Z does.
func _ready() -> void:
	screen = TouchScreen.make(SCREEN, PIXELS)
	screen.transform = Transform3D(Basis(Vector3.UP, PI), Vector3(-0.07, 0.2815, 0.1690))
	add_child(screen)
	seat = Usable.make(self, Vector3(-0.07, 0.26, 0.19), Vector3(0.60, 0.44, 0.10), "Computer", sit, "Sit down")
	seat.reach = 1.9
	# Seen from the chair, square on, filling most of the view.
	seat.view = Transform3D(Basis(Vector3.UP, PI), Vector3(-0.07, 0.2815, 0.1690 - 0.410))
	seat.info.computer = true
	_idle()


func sit() -> void:
	game.devices.sit(self)


## Nobody at it: the company's name and the time.
func _idle() -> void:
	screen.clear()
	var back := ColorRect.new()
	back.color = UI.DARK.BG
	back.size = PIXELS
	screen.root.add_child(back)
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	screen.root.add_child(v)
	for q: Array in [[Hud.clock(game.signals.clock), 150, UI.DARK.TEXT], [game.crew.company if game.crew else "Traffic Signal Division", 46, UI.DARK.ACCENT]]:
		var l := UI.label(q[0], q[1], q[2], true)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(l)
	screen.glance()


func _process(delta: float) -> void:
	_t -= delta
	if _t > 0.0:
		return
	_t = 20.0
	if game.windows.into != screen:
		_idle()
