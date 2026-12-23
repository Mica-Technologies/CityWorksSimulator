class_name FireSystem
extends Node
## One building's fire alarm system: the logic behind its control panel.
##
## Initiating devices (pull stations, detectors) call `initiate`; notification appliances
## (horns, strobes, speakers) register and are told when to sound and flash. It behaves like
## a real panel: silence stops the audible appliances but strobes keep flashing, and a reset
## fails while any initiating device is still in alarm.

signal changed
signal event_logged(text: String)

## NFPA 72 strobes: a short flash once a second, every strobe in sync.
const FLASH_PERIOD := 1.0
const FLASH_LENGTH := 0.08

var system_id := "main"
var system_name := "Fire Alarm System"
var in_alarm := false
var acknowledged := false
var silenced := false
var drill := false
var storm := false
var voice_evac_index := 0
var events: Array[String] = []
var alarm_started_ms := 0

## Off-normal conditions that are not fire: key -> text shown on the panel. A trouble is a fault
## in the system itself (a device missing from its circuit); a supervisory is a condition that
## would stop the fire protection working (a sprinkler valve closed).
var troubles := {}
## False while the building's power is off: the panel runs on its standby battery.
var ac_power := true
var supervisories := {}
## Trouble and supervisory signals are acknowledged separately from alarms: the buzzer stops,
## the LED stays lit until the condition clears.
var off_normal_acknowledged := true

## Panel programming. The defaults are a plain general alarm: every appliance sounds for every
## alarm, silence works at once, strobes keep flashing until reset.
var program := {
	"silence_inhibit": 0,          # seconds after an alarm before Alarm Silence is accepted
	"strobes_silence": false,      # strobes stop with the horns on Alarm Silence
	"alarm_verification": false,   # smoke detectors confirm the smoke before they alarm
	"drill_strobes_only": false,   # a drill flashes the strobes without sounding anything
	## zone -> options, all off by default: "disabled", "selective" (sounds only its own
	## appliances), "every_alarm" (its appliances sound for any zone's alarm, as stairwells do
	## in a floor-by-floor evacuation), and the zone's outputs "mute_horns", "mute_strobes",
	## "mute_speakers".
	"zones": {},
}
const ZONE_OPTIONS := ["disabled", "selective", "every_alarm", "mute_horns", "mute_strobes", "mute_speakers"]
const PROGRAM_FLAGS := ["strobes_silence", "alarm_verification", "drill_strobes_only"]
## Zones whose appliances are signalling. "*" means all of them (a general alarm); a selective
## zone adds only itself.
var alarm_zones := {}

const SILENCE_INHIBIT_CHOICES := [0, 60, 180]

var _appliances: Array = []
var _initiators: Array = []
var _panels: Array = []
var _supervised: Array = []


func register(device: Node) -> void:
	if has_device(device):
		return
	var kind: String = Catalogue.get_device(device.device_id).get("kind", "")
	if kind in Catalogue.NOTIFIERS:
		_appliances.append(device)
	if kind in Catalogue.INITIATORS:
		_initiators.append(device)
	if kind in Catalogue.SUPERVISORY:
		_supervised.append(device)
	if kind in Catalogue.PANEL_KINDS:
		_panels.append(device)
	if in_alarm or not troubles.is_empty() or not supervisories.is_empty():
		device.call_deferred("apply_system_state")


func unregister(device: Node) -> void:
	_appliances.erase(device)
	_initiators.erase(device)
	_panels.erase(device)
	_supervised.erase(device)
	clear_supervisory("valve:%d" % device.get_instance_id())
	changed.emit()


func has_device(device: Node) -> bool:
	return device in _appliances or device in _initiators or device in _panels or device in _supervised


## A device was taken off this system's circuits while the system was running (removed in build
## mode): the panel sees an open circuit until the system is reset.
func report_removed(device: Node) -> void:
	if not has_device(device):
		return
	add_trouble("missing:%d" % device.get_instance_id(),
		"OPEN CIRCUIT  %s  %s missing" % [device.zone_label(), device.label()])


func add_trouble(key: String, text: String) -> void:
	if troubles.has(key):
		return
	troubles[key] = text
	off_normal_acknowledged = false
	log_event("TROUBLE  " + text)
	_apply()


func clear_trouble(key: String) -> void:
	if troubles.has(key):
		log_event("TROUBLE CLEAR  " + str(troubles[key]))
		troubles.erase(key)
		_apply()


func add_supervisory(key: String, text: String) -> void:
	if supervisories.has(key):
		return
	supervisories[key] = text
	off_normal_acknowledged = false
	log_event("SUPERVISORY  " + text)
	_apply()


func clear_supervisory(key: String) -> void:
	if supervisories.has(key):
		var text: String = supervisories[key]
		supervisories.erase(key)
		log_event("SUPERVISORY CLEAR  " + text)
		_apply()


func set_ac_power(on: bool) -> void:
	if ac_power == on:
		return
	ac_power = on
	if on:
		clear_trouble("ac_power")
		log_event("RESTORE  AC power")
	else:
		add_trouble("ac_power", "AC POWER FAILURE  On standby battery")


func has_off_normal() -> bool:
	return not troubles.is_empty() or not supervisories.is_empty()


## True while any riser in this system reports water flowing (an open sprinkler or the
## inspector's test valve). Water motor gongs ring on the water itself, not on the panel.
func waterflow_active() -> bool:
	for d in _initiators:
		if d.kind() == "riser" and d.latched:
			return true
	return false


func device_count() -> int:
	return _appliances.size() + _initiators.size() + _supervised.size() + _panels.size()


func appliance_count() -> int:
	return _appliances.size()


func initiator_count() -> int:
	return _initiators.size()


func panels() -> Array:
	return _panels


## Every zone with a device on this system, sorted.
func zones() -> Array:
	var out := []
	for d in _appliances + _initiators + _supervised + _panels:
		if is_instance_valid(d) and d.zone_label() not in out:
			out.append(d.zone_label())
	for z in program.zones:
		if z not in out:
			out.append(z)
	out.sort()
	return out


func zone_option(zone: String, key: String) -> bool:
	return bool(program.zones.get(zone, {}).get(key, false))


func set_zone_option(zone: String, key: String, on: bool) -> void:
	if zone_option(zone, key) == on:
		return
	if not program.zones.has(zone):
		program.zones[zone] = {}
	program.zones[zone][key] = on
	match key:
		"disabled":
			if on:
				add_trouble("disabled:" + zone, "ZONE DISABLED  " + zone)
			else:
				clear_trouble("disabled:" + zone)
		"selective":
			log_event("PROGRAM  Zone %s %s" % [zone, "sounds its own appliances only" if on else "sounds a general alarm"])
		"every_alarm":
			log_event("PROGRAM  Zone %s %s" % [zone, "sounds for every alarm" if on else "sounds for general alarms and its own"])
		_:
			log_event("PROGRAM  Zone %s %s %s" % [zone, key.trim_prefix("mute_"), "off" if on else "on"])
	_apply()


func set_program(key: String, value) -> void:
	if program.get(key) == value:
		return
	program[key] = value
	log_event("PROGRAM  %s = %s" % [key, str(value)])
	_apply()


## Whether appliances in this zone signal in the current alarm.
func zone_signals(zone: String) -> bool:
	return alarm_zones.has("*") or alarm_zones.has(zone) or (not alarm_zones.is_empty() and zone_option(zone, "every_alarm"))


func audible_for(device: Node) -> bool:
	var z: String = device.zone_label()
	if not audible_active() or not zone_signals(z):
		return false
	if drill and program.drill_strobes_only:
		return false
	var speaker: bool = device.kind() in ["speaker", "speakerstrobe"]
	return not zone_option(z, "mute_speakers" if speaker else "mute_horns")


## Strobe state for one device right now.
func strobe_on(device: Node, slow: bool) -> bool:
	if not strobes_active(device):
		return false
	return flash_slow() if slow else flash_on()


## Whether this strobe is flashing at all (strobe_on is each flash).
func strobes_active(device: Node) -> bool:
	var z: String = device.zone_label()
	if not in_alarm or not zone_signals(z) or zone_option(z, "mute_strobes"):
		return false
	return not (silenced and program.strobes_silence and not storm)


## Saved with a layout.
func to_dict() -> Dictionary:
	return {"id": system_id, "name": system_name, "program": program.duplicate(true)}


func load_program(p: Dictionary) -> void:
	if p.has("silence_inhibit"):
		program.silence_inhibit = int(p.silence_inhibit)
	for key in PROGRAM_FLAGS:
		if p.has(key):
			program[key] = bool(p[key])
	var zs: Dictionary = p.get("zones", {})
	for z in zs:
		program.zones[z] = {}
		for key in ZONE_OPTIONS:
			if bool(zs[z].get(key, false)):
				program.zones[z][key] = true
		if program.zones[z].get("disabled", false):
			troubles["disabled:" + z] = "ZONE DISABLED  " + z
			off_normal_acknowledged = false


var _flash_frame := -1
var _flash_beat := -1
var _flash := false


## Strobe state for this frame; the same for every strobe so they flash together. The first frame of each
## period always has the flash in it: at ten frames a second most flashes would fall between two of them.
func flash_on() -> bool:
	if not in_alarm or storm:
		return false
	if _flash_frame != Engine.get_process_frames():
		_flash_frame = Engine.get_process_frames()
		var t := float(Time.get_ticks_msec() - alarm_started_ms) / 1000.0
		var beat := int(t / FLASH_PERIOD)
		_flash = beat != _flash_beat or fmod(t, FLASH_PERIOD) < FLASH_LENGTH
		_flash_beat = beat
	return _flash


func flash_slow() -> bool:
	if not in_alarm:
		return false
	var t := float(Time.get_ticks_msec() - alarm_started_ms) / 1000.0
	return fmod(t, 1.0) < 0.5


func log_event(text: String) -> void:
	var t := int(LifeState.town_clock)
	var stamp := "%02d:%02d:%02d" % [t / 3600, t / 60 % 60, t % 60]
	events.push_front("%s  %s" % [stamp, text])
	if events.size() > 60:
		events.pop_back()
	event_logged.emit(text)


func initiate(device: Node, description: String) -> void:
	var zone: String = device.zone_label() if device else ""
	if zone_option(zone, "disabled"):
		# A disabled zone still shows on the panel, but sounds nothing.
		log_event("DISABLED ZONE  " + description)
		_apply()     # the water still rings its gong
		return
	log_event("ALARM  " + description)
	drill = false    # whatever began as a drill, this is an alarm like any other
	alarm_zones[zone if zone_option(zone, "selective") else "*"] = true
	if in_alarm and not silenced:
		# A new alarm still un-acknowledges the panel, as a real one does, and may bring in
		# another zone's appliances.
		acknowledged = false
		_apply()
		return
	_start_alarm()


func _start_alarm() -> void:
	if not in_alarm:
		alarm_started_ms = Time.get_ticks_msec()
	in_alarm = true
	acknowledged = false
	silenced = false
	storm = false
	_apply()


func start_drill() -> void:
	drill = true
	alarm_zones["*"] = true
	log_event("DRILL  Manual evacuation started at panel")
	_start_alarm()


func start_storm() -> void:
	storm = true
	in_alarm = true
	alarm_zones["*"] = true
	silenced = false
	alarm_started_ms = Time.get_ticks_msec()
	log_event("MASS NOTIFICATION  Severe weather message")
	_apply()


func acknowledge() -> void:
	if in_alarm and not acknowledged:
		acknowledged = true
		log_event("ACK  Alarm acknowledged")
	elif has_off_normal() and not off_normal_acknowledged:
		off_normal_acknowledged = true
		log_event("ACK  Trouble/supervisory acknowledged")
	else:
		return
	_apply()


## Returns an empty string on success, or why the panel refused.
func silence() -> String:
	if not in_alarm or silenced:
		return ""
	var since := float(Time.get_ticks_msec() - alarm_started_ms) / 1000.0
	var inhibit := float(program.silence_inhibit)
	if since < inhibit and not storm:
		return "Silence inhibited: wait %d more second(s)." % ceili(inhibit - since)
	silenced = true
	acknowledged = true
	log_event("SILENCE  Audible appliances silenced" + ("" if program.strobes_silence else "; strobes continue"))
	_apply()
	return ""


func resound() -> void:
	if not in_alarm or not silenced:
		return
	silenced = false
	log_event("RESOUND  Audible appliances restarted")
	_apply()


## Returns an empty string on success, or why the reset failed.
func reset() -> String:
	# Addressable detectors restore themselves at a reset once the smoke or heat has gone; pull
	# stations and the waterflow switch must be put back by hand (or by the water stopping).
	for d in _initiators:
		if d.latched and d.kind() in ["detector", "detectorstrobe"] and not d.in_smoke and not d._verifying:
			d.latched = false
	# A device still in alarm blocks the reset, unless its zone is disabled.
	var active := _initiators.filter(func(d): return d.latched and not zone_option(d.zone_label(), "disabled"))
	if not active.is_empty():
		var names := active.map(func(d): return d.label())
		log_event("RESET FAILED  %d device(s) still in alarm" % active.size())
		changed.emit()
		return "Reset failed: %s still in alarm. Reset the device first." % ", ".join(names.slice(0, 3))
	in_alarm = false
	acknowledged = false
	silenced = false
	drill = false
	storm = false
	alarm_zones.clear()
	# A reset re-learns the circuits: devices that were removed are no longer expected.
	for key in troubles.keys():
		if String(key).begins_with("missing:"):
			troubles.erase(key)
	log_event("RESET  " + ("System normal" if not has_off_normal() else "Alarms cleared; trouble/supervisory remain"))
	_apply()
	for p in _panels:
		p.play_panel_sound("reset")
	return ""


func set_voice_evac(index: int) -> void:
	var count: int = Catalogue.panel_info.voiceEvac.size()
	voice_evac_index = posmod(index, count)
	_apply()


func voice_evac_sound() -> String:
	if storm:
		return Catalogue.panel_info.storm
	return Catalogue.panel_info.voiceEvac[voice_evac_index]


func voice_evac_name() -> String:
	if storm:
		return "Severe Weather"
	var names: Array = Catalogue.panel_info.voiceEvacNames
	return names[voice_evac_index] if voice_evac_index < names.size() else "Message %d" % (voice_evac_index + 1)


func audible_active() -> bool:
	return in_alarm and not silenced


func _apply() -> void:
	for a in _appliances:
		a.apply_system_state()
	for p in _panels:
		p.apply_system_state()
	changed.emit()


## One-line state for HUD status lines.
## What the panel's screen says, four lines of twenty.
func screen_lines() -> Array:
	var h := int(LifeState.town_clock / 3600.0) % 24
	var time := "%d:%02d%s" % [(h + 11) % 12 + 1, int(LifeState.town_clock / 60.0) % 60, "A" if h < 12 else "P"]
	var list: Array = []
	for z: String in alarm_zones:
		list.append("FIRE  " + z)
	for t: String in supervisories.values() + troubles.values():
		list.append(t)
	var out := [(state_text() + " ".repeat(20)).left(20 - time.length()) + time]
	if list.is_empty():
		out.append_array([system_name.to_upper().left(20), "", "%d POINTS ON LINE" % device_count()])
	else:
		# One at a time, turning over every three seconds.
		var i := int(Time.get_ticks_msec() / 3000) % list.size()
		var words := (list[i] as String).to_upper().split(" ", false)
		var line := ""
		for w in words:
			if line.length() + w.length() + 1 > 20 and line != "":
				out.append(line)
				line = ""
			line = (line + " " + w).strip_edges().left(20)
		out.append(line)
		out = out.slice(0, 3)
		while out.size() < 3:
			out.append("")
		out.append("%d OF %d" % [i + 1, list.size()])
	return out


func state_text() -> String:
	if storm:
		return "MASS NOTIFICATION ACTIVE"
	if in_alarm:
		return ("DRILL IN PROGRESS" if drill else "FIRE ALARM") + ("  -  SIGNALS SILENCED" if silenced else "")
	if not supervisories.is_empty():
		return "SUPERVISORY"
	if not troubles.is_empty():
		return "TROUBLE"
	return "SYSTEM NORMAL"


## 0 normal, 1 trouble, 2 supervisory, 3 alarm or mass notification: for picking the worst system.
func severity() -> int:
	if in_alarm or storm:
		return 3
	if not supervisories.is_empty():
		return 2
	return 1 if not troubles.is_empty() else 0
