extends Node
## The first of the game to run. The engine reads every script there is before it draws anything, which takes seconds. So this one
## puts the opening picture up, has another thread do the reading, and keeps the window alive meanwhile. The rest of
## the game then finds itself already read. It names none of the game's other classes but the picture, or they would have to be read first.
##
## While the city is put together after that, work that takes long calls `breathe` now and then: the window
## answers, and the bar moves on.

const REST := "res://scenes/main.tscn"
const READ := 0.3                    # how much of the bar the reading gets
const HANDS := 3
const EVERY := 40                    # ms from one picture to the next

var on := false                      # until the front page is there
var picture: OpeningPicture
var marks := false                   # --marks: for tools/startup.mjs
var longest := 0                     # ms, the longest the window has gone without a picture, and during what
var during := ""
var step := ""                       # what part of it, for the marks
var _light := false
var _scale := 1.0
var _canvas := RID()
var _window := RID()
var _drawn := 0                      # when the last picture was finished,
var _begun := 0                      # and when it was begun
var _rest: Resource                  # held until it is in use


func _init() -> void:
	var said := Array(OS.get_cmdline_user_args())
	marks = said.has("--marks")
	var bare := DisplayServer.get_name() == "headless"
	# Tests and picture runs go the straight way. The check of a finished build goes this one, as it is what players get.
	if said.any(func(a: String) -> bool: return a.begins_with("--test") or a.begins_with("--shot") or a.begins_with("--gear") or a.begins_with("--auto")) or bare and not (marks or said.has("--smoke")) or Engine.is_editor_hint():
		return
	mark("first line")
	on = true
	_taste()
	_canvas = RenderingServer.canvas_create()
	_window = RenderingServer.viewport_create()
	RenderingServer.viewport_attach_canvas(_window, _canvas)
	RenderingServer.viewport_set_disable_3d(_window, true)
	RenderingServer.viewport_set_update_mode(_window, RenderingServer.VIEWPORT_UPDATE_ALWAYS)
	RenderingServer.viewport_set_active(_window, true)
	picture = OpeningPicture.new(_canvas)
	picture.what = "Getting the game ready"
	# There is nothing to save yet, so closing the window ends it here and now.
	DisplayServer.window_set_window_event_callback(func(e: DisplayServer.WindowEvent) -> void:
		if e == DisplayServer.WINDOW_EVENT_CLOSE_REQUEST:
			OS.kill(OS.get_process_id()))
	breathe(true)
	mark("first picture")
	if ResourceLoader.load_threaded_request(REST) != OK:
		return
	var began := Time.get_ticks_msec()
	while ResourceLoader.load_threaded_get_status(REST) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		# The engine cannot say how far it is within a script, so the bar slows down the longer it takes.
		picture.done = READ * (1.0 - exp((began - Time.get_ticks_msec()) / 3000.0))
		breathe()
		OS.delay_msec(10)
	_rest = ResourceLoader.load_threaded_get(REST)
	mark("scripts read")


## What the player has chosen that shows here. The settings themselves are read later, with everything else.
func _taste() -> void:
	var c := ConfigFile.new()
	c.load("user://settings.cfg")
	_scale = clampf(float(c.get_value("settings", "ui_scale", 1.0)), 0.6, 2.0)
	var colours: int = c.get_value("settings", "colours", 0)
	_light = colours == 2 or colours == 0 and DisplayServer.is_dark_mode_supported() and not DisplayServer.is_dark_mode()


## The picture goes over into the game's own window, once there is one: `canvas` is the layer it is in.
func move_in(canvas: RID) -> void:
	picture = OpeningPicture.new(canvas) if picture == null else picture
	RenderingServer.canvas_item_set_parent(picture._item, canvas)
	if _window.is_valid():
		RenderingServer.free_rid(_window)
		RenderingServer.free_rid(_canvas)
		_window = RID()


func say(what: String, done: float) -> void:
	if not on:
		return
	picture.what = what
	picture.done = done
	breathe(true)


## Long work calls this wherever it likes to. It does nothing unless the opening picture is up and is due again. Keys
## and clicks from before the front page are for nobody.
func breathe(now := false) -> void:
	var t := Time.get_ticks_msec()
	if not on or not now and t - _drawn < EVERY or OS.get_thread_caller_id() != OS.get_main_thread_id():
		return
	_gap(t)
	DisplayServer.force_process_and_drop_events()
	if not on:
		return
	draw()
	RenderingServer.force_draw(true, EVERY / 1000.0)
	_drawn = Time.get_ticks_msec()


## How many pieces of work are handed to other threads at a time where a lot of them come at once: a few while the game
## opens, as nobody is waiting to play yet, and all of them in play.
func hands() -> int:
	return HANDS if on else 1 << 30


## Waits for work on other threads, with the window alive.
func wait(tasks: Array[int]) -> void:
	for id in tasks:
		while on and not WorkerThreadPool.is_task_completed(id):
			breathe()
			OS.delay_msec(2)
		WorkerThreadPool.wait_for_task_completion(id)


func draw() -> void:
	var size := Vector2(DisplayServer.window_get_size())
	if size.x < 1.0 or size.y < 1.0:
		return
	# As the window itself does it: see display/window/stretch.
	var k := minf(size.x / float(ProjectSettings.get_setting("display/window/size/viewport_width")), size.y / float(ProjectSettings.get_setting("display/window/size/viewport_height"))) * _scale
	if _window.is_valid():
		RenderingServer.viewport_set_size(_window, int(size.x), int(size.y))
		RenderingServer.viewport_attach_to_screen(_window, Rect2(Vector2.ZERO, size), DisplayServer.MAIN_WINDOW_ID)
		RenderingServer.viewport_set_canvas_transform(_window, _canvas, Transform2D.IDENTITY.scaled(Vector2(k, k)))
	picture.draw(size / k, k, _light)


func _process(_delta: float) -> void:
	if on:
		_gap(Time.get_ticks_msec())
		_drawn = _begun
		draw()


## The front page is there. It may be that of another map, opened long after the start: then there is nothing to end.
func over() -> void:
	if not on:
		return
	_gap(Time.get_ticks_msec())
	on = false
	picture = null
	_rest = null
	set_process(false)
	if marks:
		print("WAIT longest without a picture %d ms, during: %s" % [longest, during])


func _gap(t: int) -> void:
	var took := t - _begun if _begun > 0 else 0
	_begun = t
	if took > longest:
		longest = took
		during = picture.what
	if marks and took > 200:
		print("SLOW %d ms, up to %d: %s%s" % [took, t, picture.what, step])


func mark(stage: String) -> void:
	if marks:
		print("START %s %d" % [stage, Time.get_ticks_msec()])
