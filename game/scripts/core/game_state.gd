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
## A laptop or a small monitor is plugged into a detector card.
signal detector(site: SignalSite, card: int)
signal open_bins
signal open_bag                      # the supply bag on the bicycle
## A portable stop sign is wanted, or wanted back, at an approach; and the generator at a cabinet.
signal stop_sign(site: SignalSite, approach: int, at: Vector3)
signal plug_in(cab: Cabinet3D)
## The bucket truck is wanted where its boom gets to a place.
signal bucket_wanted(name_: String, to: Vector3)
## A site has changed shape and has to be drawn again.
signal remake(site: SignalSite)
## The menus have other colours now.
signal dressed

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
var g_halos := 0
var g_grass := 1
var g_ground := 0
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
var colours := 0              # the menus: as the computer, dark, light
var ui_scale := 1.0
var rough_ground := true      # off the pavement it is slower and shakes
var sliding := true           # the handbrake lets the back end step out
var press_once := 0           # long work goes on by itself after one press
var toast_time := 1.0
var dot := 0                  # the mark in the middle of the view
var city_db := 0.0
var music_db := 0.0           # the menus have some
var title_scene := 0          # behind the front page: 0 by the time of day, 1 morning, 2 day, 3 night
var street := 0.0             # how much quieter the street is behind the front page
var hush_behind := false
var first_told := false         # the first steps have been gone through, or skipped
var pad_look := 1.0           # how fast the sticks of a controller turn the view
var pad_dead := 0.18          # how far a stick moves before it counts
var pad_names := 0            # which names its buttons go by
var pad_binds := {}           # its buttons the player has changed: button to action
var binds := {}               # keys the player has changed: action to key
var trade := "signal"         # the work last chosen: "signal" or "fire"
var gfx := 0                  # the settings are of this kind; older files knew only a quality
var view_chunks := 3          # detailed squares out from the player
var overlay := 0
var fov := 75.0
var brightness := 1.0
var mouse_sensitivity := 1.0
var invert_y := false
var reduce_flashing := false
var steady_view := false      # no shaking and swaying
var master_db := 0.0
var alarm_db := -6.0
var traffic_density := 1.0
var crashes := 2              # how often traffic crashes: off, rare, normal, often
## Help: 0 none, 1 names on parts, 2 names, hints and worked-out values.
var help := 2
var map_id := Maps.FIRST:
	set(v):
		map_id = v
		Maps.playing = v
var walk := false             # the walk-through is on for every call
var learned: Array = []       # lessons finished

var automated := false        # a test or screenshot run: no saves, no mouse capture
var args := {}
var player: Player
var truck: Truck
var outages: Array = []       # feeders that are down: Vector4(x, z, radius, 1)
var _away := false            # another window is in front
var at_title := false:        # on the front page, with nobody at work
	set(v):
		at_title = v
		pace()
var radio := 2               # 0 off, 1 the trade's own channel, 2 every channel
var radio_db := 0.0
var captions := 1
var minimap := true            # the small map on the way to a job,
var minimap_large := false
var minimap_north := false     # with north up, not the way they face
var whistle := true            # hand signals go with a police whistle
var hopper_cam := true         # the garbage truck's hopper camera in a corner of the view while it packs
var needs := 1               # food, drink and rest: 0 off, 1 relaxed, 2 realistic
var fuel := 1                # fuel in the vehicles: 0 off, 1 relaxed, 2 realistic
var net_name := ""            # what the others call this player
var discord := 2             # what Discord shows: 0 nothing, 1 the game, 2 the trade and the job too
var voice := 1               # voices of other players, and one's own while a key is held
var voice_db := 0.0
var held_devices := true      # the phone, tablet and desk computer are held up, not drawn over the view
var night := 0.0              # 0 by day to 1 after dark, kept by the sky
var mist := 0.0               # how thick the fog is, 0 to 1, kept by the sky

## Every setting as it is before anybody changes one.
var fresh := {}

const KEPT := ["net_name", "discord", "voice", "voice_db", "held_devices", "radio", "radio_db", "captions", "minimap", "minimap_large", "minimap_north", "hopper_cam", "needs", "fuel", "colours", "ui_scale", "press_once", "sliding", "rough_ground", "toast_time", "dot", "city_db", "music_db", "title_scene", "hush_behind", "binds", "first_told", "pad_look", "pad_dead", "pad_names", "pad_binds", "trade", "gfx", "quality", "g_shadows", "g_lamp_shadows", "g_ao", "g_bounce", "g_reflections", "g_haze", "g_halos", "g_grass", "g_ground", "g_clouds", "g_detail", "g_eye", "g_bloom", "g_aa", "upscaler", "render_scale", "sharpness", "window_mode", "monitor", "vsync_mode", "fps_cap", "rest_behind", "view_chunks", "overlay", "fov", "brightness", "mouse_sensitivity", "invert_y", "reduce_flashing", "steady_view", "master_db", "alarm_db", "whistle", "traffic_density", "crashes", "help", "map_id", "walk", "learned"]


func _ready() -> void:
	for k in KEPT:
		fresh[k] = get(k)
	fresh.binds = {}
	fresh.pad_binds = {}
	_buses()
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	DisplayServer.set_system_theme_change_callback(apply)
	automated = args.has("shot") or args.has("gear") or args.has("smoke") or args.has("test") or args.has("auto") or args.has("marks")
	Speech.wanted = not automated
	if not automated:
		_bring_saves()
		load_settings()
	if args.has("map"):
		map_id = args.map
	if args.has("quality"):
		var want := Graphics.named(args.quality)
		if want < 0:
			var names := Graphics.PRESETS.map(func(p: String) -> String: return p.to_lower())
			printerr("There is no quality \"%s\". Use --quality= with %s, or a number from 0 to %d." % [args.quality, ", ".join(names), names.size() - 1])
			OS.kill(OS.get_process_id())     # quitting waits for a frame, and by then the game has begun
			return
		Graphics.choose(want)
	for k: String in args:
		if k.begins_with("set-") and typeof(get(k.substr(4))) != TYPE_NIL:
			set(k.substr(4), type_convert(args[k], typeof(get(k.substr(4)))))
	Graphics.rooms(get_tree().root)
	apply()


## Everything that is not an alarm is heard through the city's own bus. Music has another.
func _buses() -> void:
	AudioServer.add_bus()
	AudioServer.set_bus_name(AudioServer.bus_count - 1, "City")
	AudioServer.set_bus_send(AudioServer.bus_count - 1, "Master")
	Loudness.table()                 # before anything makes a sound on a thread of its own
	limit("City", -8.0)
	# The low hum of an engine takes a lot of room and is not loud. By itself it doesn't make the limit push all else down.
	AudioServer.add_bus()
	AudioServer.set_bus_name(AudioServer.bus_count - 1, "Engines")
	AudioServer.set_bus_send(AudioServer.bus_count - 1, "Master")
	limit("Engines", -4.0)
	AudioServer.add_bus()
	AudioServer.set_bus_name(AudioServer.bus_count - 1, "Music")
	AudioServer.set_bus_send(AudioServer.bus_count - 1, "Master")
	limit("Master", -2.0)
	get_tree().node_added.connect(func(n: Node) -> void:
		if not (n is AudioStreamPlayer or n is AudioStreamPlayer3D):
			return
		if n.bus == &"Master":
			n.bus = &"Engines" if n.stream != null and Motor.is_one(n.stream) else &"City"
		# Nothing is turned up because an ear is close to it: a sound is as loud as its tier says, and no louder.
		if n is AudioStreamPlayer3D and not n.stream is AudioStreamGenerator:
			n.max_db = minf(n.max_db, 0.0))


## Where the slider for alarms puts their bus. All the way down is off, and there is no turning them up past what they are.
static func alarms_at() -> float:
	return minf(GameState.alarm_db, 0.0) if GameState.alarm_db > -39.0 else -80.0


## No matter what plays on a bus, or how many at once, it gets no louder than this. A net under Loudness, that hardly ever acts.
static func limit(bus: String, db: float) -> void:
	var l := AudioEffectHardLimiter.new()
	l.ceiling_db = db
	AudioServer.add_bus_effect(AudioServer.get_bus_index(bus), l)


## The game has had other names, and its saves are in folders of those names: they come along the first
## time, from the newest folder that has any. The old folders stay as they are.
func _bring_saves() -> void:
	bring(OS.get_user_data_dir(), ["Infrastructure Technician Simulator", "Signal Engineer Simulator"])


## Copies the settings and every trade's career, and never over a file that is there. One folder only: a career
## and its studies belong together.
static func bring(here: String, names: Array) -> void:
	for name_: String in names:
		var old := here.get_base_dir().path_join(name_)
		if not DirAccess.dir_exists_absolute(old):
			continue
		var found := false
		for f in DirAccess.get_files_at(old):
			if f != "settings.cfg" and f.get_extension() != "json":
				continue
			found = true
			if not Saves.there(here.path_join(f)):
				DirAccess.copy_absolute(old.path_join(f), here.path_join(f))
		if found:
			return


func load_settings() -> void:
	var c := ConfigFile.new()
	if c.load(FILE) == OK or c.load(FILE + ".new") == OK:
		for k in KEPT:
			set(k, c.get_value("settings", k, get(k)))
		if gfx == 0:
			Graphics.choose(1)
			window_mode = 1 if c.get_value("settings", "fullscreen", false) else 0
	gfx = 1


func save_settings() -> void:
	apply()
	changed.emit()
	if not automated:
		write_settings(FILE)


func write_settings(path: String) -> void:
	var c := ConfigFile.new()
	for k in KEPT:
		c.set_value("settings", k, get(k))
	# Beside the old one first: a game that dies while it writes leaves the settings as they were.
	if c.save(path + ".new") == OK:
		DirAccess.rename_absolute(path + ".new", path)


func apply() -> void:
	Keys.set_up(binds)
	AudioServer.set_bus_volume_db(0, master_db)
	apply_street()
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Music"), music_db if music_db > -39.0 else -80.0)
	if AudioServer.get_bus_index("Alarms") >= 0:
		AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Alarms"), alarms_at())
	AudioServer.set_bus_mute(0, automated or master_db <= -39.0 or (_away and hush_behind))
	var in_light := colours == 2 or (colours == 0 and not automated and DisplayServer.is_dark_mode_supported() and not DisplayServer.is_dark_mode())
	if in_light != UI.light:
		UI.dress(in_light)
		dressed.emit()
	get_tree().root.content_scale_factor = clampf(ui_scale, 0.6, 2.0)
	pace()
	if DisplayServer.get_name() == "headless":
		return
	if not automated or args.has("marks"):
		Graphics.window()
		Graphics.share()
	Graphics.apply(get_tree().root)


## An automated run is never slowed down.
func pace() -> void:
	if not automated or args.has("marks"):
		Graphics.limit(not _away)


## The city and its engines, by the slider and by what the front page shows.
func apply_street() -> void:
	for b in ["City", "Engines"]:
		AudioServer.set_bus_volume_db(AudioServer.get_bus_index(b), city_db + street if city_db > -39.0 else -80.0)


func _exit_tree() -> void:
	Speech.stop()
	Saves.finish()


func _notification(what: int) -> void:
	# Before it is ready it does not know yet whether this is an automated run.
	if is_node_ready() and (not automated or args.has("marks")) and what in [NOTIFICATION_APPLICATION_FOCUS_IN, NOTIFICATION_APPLICATION_FOCUS_OUT]:
		_away = what == NOTIFICATION_APPLICATION_FOCUS_OUT
		pace()
		AudioServer.set_bus_mute(0, master_db <= -39.0 or (_away and hush_behind))
