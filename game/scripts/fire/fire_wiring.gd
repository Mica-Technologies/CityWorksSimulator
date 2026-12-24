class_name FireWiring
extends RefCounted
## What is behind one building's fire alarm panel: its breaker, its standby batteries, and the five
## circuits its devices hang on. A circuit can be lifted off its terminals to find where a fault is.

const CIRCUITS := {
	"IDC 1": "Smoke and heat detectors", "IDC 2": "Pull stations", "IDC 3": "Waterflow and valve switches",
	"NAC 1": "Horns and strobes, west", "NAC 2": "Horns and strobes, east",
}

var place: Premises.Place
var sys: FireSystem
var breaker := true
var worn := false                   # the standby batteries hold a voltage but no charge
var ground: Device = null           # behind this one a wire touches the box
var open := {}                      # devices with a wire off: the panel sees it
var dead := {}                      # devices that have failed: the panel does not
var lifted := {}                    # circuit: its devices, while it is off its terminals
var load_t := -1.0                  # seconds into a battery load test
var loaded := ""                    # how the last one went: "", "good" or "worn"


func _init(p: Premises.Place) -> void:
	place = p
	sys = p.system


func of(d: Device) -> String:
	match d.kind():
		"detector", "detectorstrobe": return "IDC 1"
		"pull": return "IDC 2"
		"riser", "valve": return "IDC 3"
	if Catalogue.is_notifier(d.device_id) and d.device_id != "water_motor_gong":
		return "NAC 1" if d.global_position.x - place.d.origin[0] < place.d.size[0] / 2.0 else "NAC 2"
	return ""


func on(circuit: String) -> Array:
	return place.builder.devices().filter(func(d: Device) -> bool: return of(d) == circuit)


func lift(circuit: String) -> void:
	if lifted.has(circuit):
		return
	var list := on(circuit).filter(func(d: Device) -> bool: return d.system != null)
	lifted[circuit] = list
	for d: Device in list:
		d.link_to(null)
	sys.add_trouble("lifted:" + circuit, "OPEN CIRCUIT  %s" % circuit)
	step()


func land(circuit: String) -> void:
	if not lifted.has(circuit):
		return
	for d: Variant in lifted[circuit]:
		if is_instance_valid(d) and not open.has(d) and not dead.has(d):
			(d as Device).link_to(sys)
	lifted.erase(circuit)
	sys.clear_trouble("lifted:" + circuit)
	step()


## A wire comes off behind a device: the panel sees its circuit open.
func break_wire(d: Device) -> void:
	open[d] = true
	d.link_to(null)
	step()


## A device fails without a sign.
func kill(d: Device) -> void:
	dead[d] = true
	d.link_to(null)


func mend(d: Device) -> void:
	open.erase(d)
	dead.erase(d)
	if not lifted.has(of(d)):
		d.link_to(sys)
	step()


## Several times a second: what the panel knows of all this.
func step(delta := 0.0) -> void:
	if not breaker and sys.ac_power:
		sys.set_ac_power(false)
	elif breaker and place.fire and place.fire.power_on and not sys.ac_power:
		sys.set_ac_power(true)
	_say("battery", worn, "BATTERY LOW  Standby batteries")
	_say("ground", is_instance_valid(ground) and not lifted.has(of(ground)), "GROUND FAULT  Field wiring")
	for d: Variant in open.keys():
		if not is_instance_valid(d):
			open.erase(d)
	for c: String in CIRCUITS:
		_say("open:" + c, not lifted.has(c) and open.keys().any(func(d: Device) -> bool: return of(d) == c), "OPEN CIRCUIT  %s  %s" % [c, CIRCUITS[c]])
	if load_t >= 0.0:
		load_t += delta
		if load_t >= 5.0:
			load_t = -1.0
			loaded = "worn" if worn else "good"


func _say(key: String, yes: bool, text: String) -> void:
	if yes and not sys.troubles.has(key):
		sys.add_trouble(key, text)
	elif not yes and sys.troubles.has(key):
		sys.clear_trouble(key)


func ac_volts() -> float:
	return 120.4 if breaker and place.fire and place.fire.power_on else 0.0


## At rest a worn pair looks nearly as good as a new one. Under load it does not.
func battery_volts() -> float:
	if load_t >= 0.0:
		return lerpf(26.6, 25.1, load_t / 5.0) if not worn else lerpf(25.7, 18.9, minf(1.0, load_t / 2.5))
	return (26.9 if not worn else 26.1) if sys.ac_power else (25.6 if not worn else 23.4)


## What the meter shows at a device's terminals.
func reading(d: Device) -> String:
	var c := of(d)
	if c == "":
		return ""
	if lifted.has(c):
		# A dead circuit: ohms to ground. Every point of it reads low, and the lowest is the nearest.
		if is_instance_valid(ground) and of(ground) == c:
			return "%d Ω to ground" % roundi(3.0 + ground.global_position.distance_to(d.global_position) * 4.0)
		return "OL to ground"
	if open.has(d):
		return "0.0 V DC"
	if c.begins_with("NAC"):
		# Silencing stops the horns by a signal on the same wires: the strobes still want their 24 volts.
		return "24.2 V DC" if sys.in_alarm and not (sys.silenced and sys.program.strobes_silence) else "-9.6 V DC"
	return "6.1 V DC" if d.latched else "21.8 V DC"
