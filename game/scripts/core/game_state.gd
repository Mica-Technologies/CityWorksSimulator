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
const QUALITY := ["Low", "Medium", "High", "Ultra"]
const CRASHES := ["Off", "Rare", "Normal", "Often"]
const HELP := ["Off", "Labels", "Full"]

# --- settings
var quality := 2
var view_chunks := 3          # detailed squares out from the player
var overlay := 0
var fullscreen := false
var vsync := true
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

const KEPT := ["quality", "view_chunks", "overlay", "fullscreen", "vsync", "fov", "brightness", "mouse_sensitivity", "invert_y", "reduce_flashing", "master_db", "alarm_db", "traffic_density", "crashes", "help", "map_id", "walk", "learned"]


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
		quality = int(args.quality)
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
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED)
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)
	var vp := get_tree().root
	vp.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X, Viewport.MSAA_4X][quality]
	vp.scaling_3d_scale = [0.77, 1.0, 1.0, 1.0][quality]
	RenderingServer.directional_shadow_atlas_set_size([2048, 4096, 4096, 8192][quality], true)
	RenderingServer.directional_soft_shadow_filter_set_quality([RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW, RenderingServer.SHADOW_QUALITY_SOFT_LOW, RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM, RenderingServer.SHADOW_QUALITY_SOFT_HIGH][quality])
