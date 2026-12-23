extends Node
## Settings and what is kept between sessions. Settings apply at once; `changed` tells the rest.

signal changed
## A message for the player: text, and "info", "good", "warn" or "danger".
signal toast(text: String, kind: String)
## Something the player did at a signal, for the job's record.
signal touched(what: Node)           # a door or a device of a building
signal deed(what: String, site: SignalSite, info: Variant)
signal look_closer(u: Usable)
signal paper(site: SignalSite)
signal open_bins
## A portable stop sign is wanted, or wanted back, at an approach; and the generator at a cabinet.
signal stop_sign(site: SignalSite, approach: int, at: Vector3)
signal plug_in(cab: Cabinet3D)
## A site has changed shape and has to be drawn again.
signal remake(site: SignalSite)

const FILE := "user://settings.cfg"
const CRASHES := ["Off", "Rare", "Normal", "Often"]
const HELP := ["Off", "Labels", "Full"]

# --- settings
var quality := 1              # a preset, or Graphics.CUSTOM
var g_shadows := 1
var g_lamp_shadows := 0
var g_ao := 1
var g_bounce := 0             # light thrown back by what it falls on: off, on, fine
var g_reflections := 0
var g_haze := 0
var g_grass := 1
var g_clouds := 1
var g_detail := 1
var g_eye := 1                # the view adapts to bright and dark
var g_bloom := 1
var g_aa := 2
var upscaler := 0
var render_scale := 1.0
var sharpness := 0.6
var window_mode := 0
var monitor := -1
var vsync_mode := 1
var fps_cap := 0              # which of Graphics.CAPS
var rest_behind := true       # fewer frames while another window is in front
var gfx := 0                  # the settings are of this kind; older files knew only a quality
var view_chunks := 3          # detailed squares out from the player
var overlay := 0
var fov := 75.0
var brightness := 1.0
var mouse_sensitivity := 1.0
var invert_y := false
var reduce_flashing := false
var master_db := 0.0
var alarm_db := -6.0
var traffic_density := 1.0
var crashes := 2              # how often traffic crashes: off, rare, normal, often
## Help: 0 none, 1 names on parts, 2 names, hints and worked-out values.
var help := 2
var map_id := "merrimack"
var walk := false             # the walk-through is on for every call
var learned: Array = []       # lessons finished

var automated := false        # a test or screenshot run: no saves, no mouse capture
var args := {}
var player: Player
var truck: Truck
var outages: Array = []       # feeders that are down: Vector4(x, z, radius, 1)
var night := 0.0              # 0 by day to 1 after dark, kept by the sky

const KEPT := ["gfx", "quality", "g_shadows", "g_lamp_shadows", "g_ao", "g_bounce", "g_reflections", "g_haze", "g_grass", "g_clouds", "g_detail", "g_eye", "g_bloom", "g_aa", "upscaler", "render_scale", "sharpness", "window_mode", "monitor", "vsync_mode", "fps_cap", "rest_behind", "view_chunks", "overlay", "fov", "brightness", "mouse_sensitivity", "invert_y", "reduce_flashing", "master_db", "alarm_db", "traffic_density", "crashes", "help", "map_id", "walk", "learned"]


func _ready() -> void:
	_keys()
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	automated = args.has("shot") or args.has("gear") or args.has("smoke") or args.has("test") or args.has("auto")
	if not automated:
		_bring_saves()
		load_settings()
	if args.has("map"):
		map_id = args.map
	if args.has("quality"):
		Graphics.choose(int(args.quality))
	for k: String in args:
		if k.begins_with("set-") and typeof(get(k.substr(4))) != TYPE_NIL:
			set(k.substr(4), type_convert(args[k], typeof(get(k.substr(4)))))
	apply()


func _keys() -> void:
	for a: Array in [["forward", KEY_W, KEY_UP], ["back", KEY_S, KEY_DOWN], ["left", KEY_A, KEY_LEFT], ["right", KEY_D, KEY_RIGHT], ["run", KEY_SHIFT, 0], ["jump", KEY_SPACE, 0], ["crouch", KEY_CTRL, 0], ["mop", KEY_R, 0]]:
		InputMap.add_action(a[0])
		for k: int in [a[1], a[2]]:
			if k:
				var e := InputEventKey.new()
				e.physical_keycode = k as Key
				InputMap.action_add_event(a[0], e)


## The game had another name once, and its saves are in a folder of that name: they come along the first
## time. The old folder stays as it is.
func _bring_saves() -> void:
	var here := OS.get_user_data_dir()
	var old := here.get_base_dir().path_join("Signal Engineer Simulator")
	if not DirAccess.dir_exists_absolute(old):
		return
	for f: String in ["settings.cfg", "career.json", "studies.json"]:
		if FileAccess.file_exists(old.path_join(f)) and not FileAccess.file_exists(here.path_join(f)):
			DirAccess.copy_absolute(old.path_join(f), here.path_join(f))


func load_settings() -> void:
	var c := ConfigFile.new()
	if c.load(FILE) == OK:
		for k in KEPT:
			set(k, c.get_value("settings", k, get(k)))
		if gfx == 0:
			Graphics.choose(1)
			window_mode = 1 if c.get_value("settings", "fullscreen", false) else 0
	gfx = 1


func save_settings() -> void:
	apply()
	changed.emit()
	if automated:
		return
	var c := ConfigFile.new()
	for k in KEPT:
		c.set_value("settings", k, get(k))
	c.save(FILE)


func apply() -> void:
	AudioServer.set_bus_volume_db(0, master_db)
	if AudioServer.get_bus_index("Alarms") >= 0:
		AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Alarms"), alarm_db)
	AudioServer.set_bus_mute(0, automated or master_db <= -39.0)
	if DisplayServer.get_name() == "headless":
		return
	if not automated:
		Graphics.window()
		Graphics.limit()
	Graphics.apply(get_tree().root)


func _notification(what: int) -> void:
	if not automated and what in [NOTIFICATION_APPLICATION_FOCUS_IN, NOTIFICATION_APPLICATION_FOCUS_OUT]:
		Graphics.limit(what == NOTIFICATION_APPLICATION_FOCUS_IN)
