extends Node
## What the game does before and while it opens: the opening picture, the threads it leaves to others, and the frames it draws.

var failed := 0
var count := 0


func ok(cond: bool, what: String) -> void:
	count += 1
	if not cond:
		failed += 1
	print("ok   " if cond else "FAIL ", what)


func _ready() -> void:
	_alone()
	_look()
	_threads()
	_ahead()
	_frames()
	print("%d checks, %d failed" % [count, failed])
	get_tree().quit(1 if failed else 0)


## A class of the game's named here would be read before anything is on screen, with all that it names in turn.
func _alone() -> void:
	ok(ProjectSettings.get_setting("autoload/Boot", "") == "*res://scripts/start/boot.gd", "the opening picture is there")
	var first := ""
	for p in ProjectSettings.get_property_list():
		if String(p.name).begins_with("autoload/") and first == "":
			first = p.name
	ok(first == "autoload/Boot", "before anything else of the game's is read: %s" % first)
	var names := ProjectSettings.get_global_class_list().map(func(c: Dictionary) -> String: return c["class"])
	names.append_array(["GameState", "Catalogue", "Party", "Discord"])
	for f: String in ["boot", "opening_picture"]:
		var found := []
		for line in FileAccess.get_file_as_string("res://scripts/start/%s.gd" % f).split("\n"):
			var code := line.get_slice("#", 0)
			for n: String in names:
				if n != "OpeningPicture" and RegEx.create_from_string("\\b%s\\b" % n).search(code):
					found.append(n)
		ok(names.size() > 200 and found.is_empty(), "%s names none of the game's other classes: %s" % [f, found])


func _look() -> void:
	for q: Array in [[OpeningPicture.DARK, UI.DARK], [OpeningPicture.LIGHT, UI.LIGHT]]:
		ok(q[0].back == q[1].BG and q[0].rail == q[1].RAISED and q[0].text == q[1].TEXT and q[0].muted == q[1].MUTED and q[0].accent == q[1].ACCENT, "it wears the colours of the menus")
	ok(ProjectSettings.get_setting("application/boot_splash/bg_color").is_equal_approx(OpeningPicture.DARK.back), "and so does what the engine shows before it")
	ok(not Boot.on and Boot.hands() > 1000, "a test goes without it, and in play all the work is handed out at once")
	Boot.over()
	Boot.over()
	ok(Boot.picture == null, "another map can open later in the same game")
	var l := LoadingScreen.new()
	add_child(l)
	l.say("Filling the streets", 0.5)
	ok(l.picture.what == "Filling the streets" and l.picture.done == 0.5, "a trip across the map has the same picture")
	l.free()


func _threads() -> void:
	for cores: int in [1, 2, 4, 6, 8, 12, 16, 18, 32, 64]:
		var n: int = Boot.threads(cores)
		ok(n >= 2 and n <= 12 and (cores <= 6 and n <= maxi(2, cores / 2) or n + 1 <= cores - 2), "of %d cores the game's threads take %d" % [cores, n])
	# What the opening does, here with work to count. No more than that many are at it at once, and all of it gets done.
	Boot._leave_cores()
	var most: int = Boot.threads(OS.get_processor_count())
	var at := [0, 0]
	var lock := Mutex.new()
	var tasks: Array[int] = []
	for i in most * 4:
		tasks.append(WorkerThreadPool.add_task(func() -> void:
			lock.lock()
			at[0] += 1
			at[1] = maxi(at[1], at[0])
			lock.unlock()
			OS.delay_msec(10)
			lock.lock()
			at[0] -= 1
			lock.unlock(), true))
	for id in tasks:
		WorkerThreadPool.wait_for_task_completion(id)
	ok(at[1] > 1 and at[1] <= most, "%d at work at once, %d at most" % [at[1], most])
	Boot._exit_tree()
	ok(Boot._free.is_empty() and Boot._held_back == 0, "and the threads are let go at the end")


## What the renderer can prepare ahead has to be what the game draws with.
func _ahead() -> void:
	var was := GameState.g_aa
	GameState.g_aa = Graphics.LEVELS.g_aa[1]
	ok(int(Graphics.samples()) == int(ProjectSettings.get_setting("rendering/anti_aliasing/quality/msaa_3d")), "a first start prepares for the preset that it has")
	GameState.g_aa = was
	ok(str(ProjectSettings.get_setting("application/config/project_settings_override")) == Graphics.START, "and the engine reads what the game writes for the next")
	for f in ResourceLoader.list_directory("res://shaders"):
		if f.get_extension() == "gdshader" and f != "person_skin.gdshader":
			ok(not FileAccess.get_file_as_string("res://shaders/" + f).contains("SSS_STRENGTH"), f + " needs no second set of every shader")


func _frames() -> void:
	ok(Graphics.frames(0, true, false) == 60 and Graphics.frames(144, true, false) == 60 and Graphics.frames(30, true, false) == 30, "the front page draws 60 a second at most")
	ok(Graphics.frames(0, true, true) == 15 and Graphics.frames(0, false, true) == 30, "and few while another window is in front")
	ok(Graphics.frames(0, false, false) == 0 and Graphics.frames(144, false, false) == 144, "at work it is as the player chose")
