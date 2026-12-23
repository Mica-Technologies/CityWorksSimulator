class_name LoadingScreen
extends CanvasLayer
## What is on screen while the map is put together: what is being built, and how far along it is.

var _what: Label
var _bar: ProgressBar


func _ready() -> void:
	layer = 50
	process_mode = Node.PROCESS_MODE_ALWAYS
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.theme = UI.theme()
	add_child(root)
	var bg := ColorRect.new()
	bg.color = UI.BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(bg)
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	v.offset_left = 72
	v.offset_top = -190
	v.offset_right = 760
	v.offset_bottom = -64
	v.add_theme_constant_override("separation", 10)
	root.add_child(v)
	var mark := ColorRect.new()
	mark.color = UI.ACCENT
	mark.custom_minimum_size = Vector2(64, 6)
	mark.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	v.add_child(mark)
	v.add_child(UI.label("Infrastructure Technician Simulator", 38, UI.TEXT, true))
	v.add_child(UI.label("Version " + str(ProjectSettings.get_setting("application/config/version")), 15, UI.MUTED))
	_what = UI.label("Opening the map", 19, UI.MUTED)
	v.add_child(_what)
	_bar = ProgressBar.new()
	_bar.show_percentage = false
	_bar.max_value = 1.0
	_bar.custom_minimum_size = Vector2(620, 6)
	_bar.add_theme_stylebox_override("background", UI.box(UI.RAISED, 3, 0))
	_bar.add_theme_stylebox_override("fill", UI.box(UI.ACCENT, 3, 0))
	v.add_child(_bar)


func say(what: String, done: float) -> void:
	_what.text = what
	_bar.value = done
