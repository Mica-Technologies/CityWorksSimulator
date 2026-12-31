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
const SHADERS := "res://shaders/ready"      # every shader of the front page: tests/ready_test.gd keeps the list
const SKIN := "person_skin.tres"
const CHANCE := "res://scripts/core/dice.gd"
const LAST := 300                    # ms: those that are in hand when the last of the line has its turn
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
var _drawn := 0                      # when the last picture was asked for,
var _seen := 0                       # and when the last came into the window
var _rest: Resource                  # held until it is in use
var _files: Array = []               # what is still to be prepared of SHADERS,
var _kept: Array[Material] = []      # what has been: held, or the engine would throw it away and make it again
var _marks: Array[int] = []          # and work that stands in line behind each of them
var _made := 0
var _steps := 8
var _worn := 0
var _names: Array[String] = []
var _last := 0                       # when the last was made, and which kept the others waiting longest
var _slowest := 0
var _which := ""
var _told := false
var _skin := false                   # the settings have skin that lets light in,
var _patch: Array[RID] = []          # and what has the engine know of it: see _both_sets
var _city: Viewport                  # not drawn before its shaders are there
var _gate := Semaphore.new()
var _free: Array[int] = []           # the threads that are kept from work
var _held_back := 0
var _chance: GDScript                # only with --dice


func _init() -> void:
	var said := Array(OS.get_cmdline_user_args())
	# Before anything rolls.
	if said.any(func(a: String) -> bool: return a.begins_with("--dice")):
		_chance = load(CHANCE)
		_chance.begin()
	marks = said.has("--marks")
	var bare := DisplayServer.get_name() == "headless"
	# Tests and picture runs go the straight way. The check of a finished build goes this one, as it is what players get.
	if said.any(func(a: String) -> bool: return a.begins_with("--test") or a.begins_with("--shot") or a.begins_with("--gear") or a.begins_with("--auto")) or bare and not (marks or said.has("--smoke")) or Engine.is_editor_hint():
		return
	mark("first line")
	on = true
	RenderingServer.frame_post_draw.connect(_shown)
	_leave_cores()
	_taste()
	# After a long piece of work the engine would make up for eight steps of physics before the next picture.
	_steps = Engine.max_physics_steps_per_frame
	Engine.max_physics_steps_per_frame = 1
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
	_files = Array(ResourceLoader.list_directory(SHADERS)).filter(func(f: String) -> bool: return f.get_extension() in ["tres", "res"])
	# The engine waits for the sky's and the sparks' at once, so they come while nothing else stands in line.
	_files.sort_custom(func(a: String, b: String) -> bool: return _first(a) and not _first(b))
	if not _skin:
		_files.erase(SKIN)
	if ResourceLoader.load_threaded_request(REST) != OK:
		return
	var began := Time.get_ticks_msec()
	# The first material that the game makes waits for its shader, so all of them come before that.
	while ResourceLoader.load_threaded_get_status(REST) == ResourceLoader.THREAD_LOAD_IN_PROGRESS or not _settled():
		# The engine cannot say how far it is within a script, so the bar slows down the longer it takes.
		picture.done = READ * (1.0 - exp((began - Time.get_ticks_msec()) / 3000.0))
		if Time.get_ticks_msec() - began > 1200 and shaders_left() > 0:
			picture.what = count_shaders()
		elif shaders_left() == 0:
			picture.what = "Getting the game ready"
		_shaders()
		breathe()
		OS.delay_msec(5)
	_rest = ResourceLoader.load_threaded_get(REST)
	mark("scripts read")


## What the player has chosen that shows here. The settings themselves are read later, with everything else.
func _taste() -> void:
	var c := ConfigFile.new()
	c.load("user://settings.cfg")
	_scale = clampf(float(c.get_value("settings", "ui_scale", 1.0)), 0.6, 2.0)
	_skin = int(c.get_value("settings", "g_detail", 1)) > 1
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--quality="):
			_skin = int(a.get_slice("=", 1)) > 1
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
	_shaders()
	DisplayServer.force_process_and_drop_events()
	if not on:
		return
	draw()
	RenderingServer.force_draw(true, EVERY / 1000.0)
	_drawn = Time.get_ticks_msec()


## The engine takes a thread for every core, and with shaders to make it keeps all of them busy. This leaves two cores to
## others besides the one the game itself runs on, and half of them on a small computer. The engine cannot be told once it
## runs, so some of its threads are given something to do that never ends: they stand at a gate and take no time. As many
## tasks as there are threads are handed out, and as many are let through as are to work: the others hold one thread each.
static func threads(cores: int) -> int:
	return clampi(cores - 3, 4, 12) if cores > 6 else maxi(2, cores / 2)


func _leave_cores() -> void:
	var cores := OS.get_processor_count()
	var most := threads(cores)
	if most >= cores:
		return
	for i in cores:
		_free.append(WorkerThreadPool.add_task(_stand, true))
	# It doesn't matter when they come: the ones that find the gate shut are always the same number.
	_held_back = cores - most
	for i in most:
		_gate.post()
	if marks:
		print("THREADS %d of %d stand still" % [_held_back, cores])


func _stand() -> void:
	_gate.wait()


## The engine waits for its threads when the game ends.
func _exit_tree() -> void:
	if _chance:
		_chance.end()
	for i in _held_back:
		_gate.post()
	_held_back = 0
	_forget()
	for id in _free:
		WorkerThreadPool.wait_for_task_completion(id)
	_free.clear()


## Has the next shaders made, on other threads. A shader is made the first time its code is set. If it is not finished when something
## that wears it comes into the city, the game stands still until it is, so all of them are asked for here, before there is a city.
func _shaders() -> void:
	var began := Time.get_ticks_msec()
	while not _files.is_empty() and Time.get_ticks_msec() - began < 12:
		if _patch.is_empty() and not _first(_files[0]):
			if _skin:
				_both_sets()
			_patch.append(RID())
			return
		var f: String = _files.pop_front()
		var m: Material = load(SHADERS.path_join(f))
		if m:
			# Without its shader again, which goes on being made: with it, the next picture would wait until that is finished.
			RenderingServer.material_set_shader(m.get_rid(), RID())
			_kept.append(m)
			_mark_line(f)
	while not _marks.is_empty() and WorkerThreadPool.is_task_completed(_marks[0]):
		WorkerThreadPool.wait_for_task_completion(_marks.pop_front())
		var of: String = _names.pop_front()
		if _made > 0 and began - _last > _slowest:
			_slowest = began - _last
			_which = of
		_last = began
		_made += 1
	if marks and shaders_left() == 0 and not _told and _made > 0:
		_told = true
		print("SHADERS %d ready at %d ms, longest from one to the next %d ms: %s" % [_made, _last, _slowest, _which])
	# The engine writes a shader down for the next start when something wants to wear it, which some of these never see here. So
	# they are put on once they are finished, a few to a picture.
	if _worn < _kept.size() and _settled():
		for i in 3:
			if _worn < _kept.size():
				var m := _kept[_worn]
				if m is ShaderMaterial:
					RenderingServer.material_set_shader(m.get_rid(), m.shader.get_rid())
				else:
					_kept[_worn] = m.duplicate()
					_kept[_worn].get_rid()
				_worn += 1
	if _city and _settled():
		_city.disable_3d = false
		_city = null
		if marks:
			print("START shaders %d" % Time.get_ticks_msec())


static func _first(file: String) -> bool:
	return file == "sky.tres" or file.begins_with("particles")


## The engine has a second set of kinds for every shader, which it makes from the first time that it draws a place with skin that light
## goes into. In the city that would be when somebody comes along, and all of it would be waited for there. An effect that says that
## it wants the shine of things apart has the same outcome, and needs nothing to be drawn. With an empty place that has one, every shader is made
## in both sets from here on.
func _both_sets() -> void:
	var rs := RenderingServer
	var effect := rs.compositor_effect_create()
	rs.compositor_effect_set_flag(effect, RenderingServer.COMPOSITOR_EFFECT_FLAG_NEEDS_SEPARATE_SPECULAR, true)
	rs.compositor_effect_set_enabled(effect, true)
	var wants := rs.compositor_create()
	rs.compositor_set_compositor_effects(wants, [effect])
	var place := rs.scenario_create()
	rs.scenario_set_compositor(place, wants)
	var cam := rs.camera_create()
	var v := rs.viewport_create()
	rs.viewport_set_size(v, 16, 16)
	rs.viewport_set_scenario(v, place)
	rs.viewport_attach_camera(v, cam)
	rs.viewport_set_update_mode(v, RenderingServer.VIEWPORT_UPDATE_ONCE)
	rs.viewport_set_active(v, true)
	_patch = [v, cam, place, wants, effect]


## After a start that had to make them: the engine writes the second set of a shader down only when a thing in a place wears it. So each is worn
## for a moment in the empty place, one after another, while the front page is there or somebody plays.
func _keep_both() -> void:
	var rs := RenderingServer
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3.ZERO, Vector3.RIGHT, Vector3.UP])
	a[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.BACK, Vector3.BACK, Vector3.BACK])
	for m in _kept:
		if m is ParticleProcessMaterial or m is ShaderMaterial and m.shader.get_mode() != Shader.MODE_SPATIAL:
			continue
		await get_tree().create_timer(0.4).timeout
		var mesh := rs.mesh_create()
		rs.mesh_add_surface_from_arrays(mesh, RenderingServer.PRIMITIVE_TRIANGLES, a)
		rs.mesh_surface_set_material(mesh, 0, m.get_rid())
		var thing := rs.instance_create2(mesh, _patch[2])
		rs.instance_set_transform(thing, Transform3D(Basis.IDENTITY, Vector3(0, 0, 50)))      # behind the camera
		rs.viewport_set_update_mode(_patch[0], RenderingServer.VIEWPORT_UPDATE_ONCE)
		await rs.frame_post_draw
		rs.free_rid(thing)
		rs.free_rid(mesh)
	_forget()


func _forget() -> void:
	for r in _patch:
		if r.is_valid():
			RenderingServer.free_rid(r)
	_patch.clear()


## Work is taken up in the order it was handed out, so once this has had its turn, all before it is done or in hand.
func _mark_line(of: String) -> void:
	_names.append(of)
	_marks.append(WorkerThreadPool.add_task(func() -> void: pass, true))


func _settled() -> bool:
	return shaders_left() == 0 and Time.get_ticks_msec() - _last >= (LAST if _slowest > 100 else 0)


func shaders_left() -> int:
	return _files.size() + _marks.size()


func holds() -> bool:
	return _city != null


func count_shaders() -> String:
	return "Preparing the graphics, %d of %d" % [mini(_made + 1, _made + shaders_left()), _made + shaders_left()]


## `city` has been drawn once with nothing in it, which tells the engine what kinds of each shader this preset needs. It is drawn
## again when those are there too.
func hold(city: Viewport) -> void:
	city.disable_3d = true
	_city = city
	_mark_line("the kinds for this preset")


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
	if _chance:
		_chance.tick()
	if on:
		_shaders()
		_drawn = Time.get_ticks_msec()
		draw()


## The front page is there. It may be that of another map, opened long after the start: then there is nothing to end.
func over() -> void:
	if not on:
		return
	on = false
	Engine.max_physics_steps_per_frame = _steps
	RenderingServer.frame_post_draw.disconnect(_shown)
	if _skin and _slowest > 100:
		_keep_both()
	else:
		_forget()
	picture = null
	_rest = null
	set_process(_chance != null)
	if marks:
		print("WAIT longest without a picture %d ms, during: %s" % [longest, during])


## Another picture is in the window.
func _shown() -> void:
	var t := Time.get_ticks_msec()
	var took := t - _seen if _seen > 0 else 0
	_seen = t
	if took > longest:
		longest = took
		during = picture.what + step
	if marks and took > 200:
		print("SLOW %d ms, up to %d: %s%s" % [took, t, picture.what, step])


func mark(stage: String) -> void:
	if marks:
		print("START %s %d" % [stage, Time.get_ticks_msec()])
