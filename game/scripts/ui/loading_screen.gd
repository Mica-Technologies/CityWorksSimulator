class_name LoadingScreen
extends CanvasLayer
## What is on screen while the map is put together, or while the player is on the way somewhere: what is happening, and
## how far along it is. The picture is OpeningPicture's, the same that is there from the first second on.

var picture: OpeningPicture


func _ready() -> void:
	layer = 50
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Nothing behind it is to be clicked.
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.theme = UI.theme()
	add_child(root)
	if Boot.on:
		Boot.move_in(get_canvas())
		picture = Boot.picture
	else:
		picture = OpeningPicture.new(get_canvas())
		_process(0.0)


func _process(_delta: float) -> void:
	if not Boot.on:                  # which draws it itself
		var size := get_viewport().get_visible_rect().size
		picture.draw(size, get_viewport().get_screen_transform().get_scale().x, UI.light)


## The front page is already behind it while the graphics get ready, and no key is to reach that.
func _input(_event: InputEvent) -> void:
	if Boot.on:
		get_viewport().set_input_as_handled()


## There is nothing to open: says why, with a way out.
func stop(why: String) -> void:
	if Boot.on:
		Boot.over()
	picture.plain = true
	picture.what = why
	var b := Button.new()
	b.text = "Quit"
	b.pressed.connect(func() -> void: get_tree().quit())
	get_child(0).add_child(b)
	b.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	b.offset_left = OpeningPicture.LEFT
	b.grab_focus()


func say(what: String, done: float) -> void:
	picture.what = what
	picture.done = done
	if Boot.on:
		Boot.say(what, done)
