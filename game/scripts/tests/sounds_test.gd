extends Node
## How loud the sounds are that the game makes in code, and whether their loops go round without a click or a swell:
##   godot --headless --path game res://scenes/sounds_test.tscn -- --test
## The level is that of the loudest tenth of a second, as an ear weighs it (low notes count for less), for a player who
## stands as close as one does. Speech on the radio is what to compare with. For the sirens see siren_test.gd.

const RATE := 22050.0

var fails := 0
var checks := 0


func ok(good: bool, what: String) -> void:
	checks += 1
	if not good:
		fails += 1
		print("FAIL  ", what)


## The sound as an ear weighs it: two soft filters that take out what is low.
static func heard(x: PackedFloat32Array) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(x.size())
	var a := 0.0
	var b := 0.0
	var ka := 1.0 - exp(-TAU * 108.0 / RATE)
	var kb := 1.0 - exp(-TAU * 738.0 / RATE)
	for i in x.size():
		a += (x[i] - a) * ka
		var v := x[i] - a
		b += (v - b) * kb
		out[i] = (v - b) * 1.25
	return out


## The level of every stretch of so many seconds, in dB.
static func levels(x: PackedFloat32Array, secs: float) -> Array:
	var n := mini(int(secs * RATE), x.size())
	var out := []
	for at in range(0, x.size() - n + 1, maxi(1, n / 2)):
		var sum := 0.0
		for i in n:
			sum += x[at + i] * x[at + i]
		out.append(10.0 * log(sum / n + 1e-12) / log(10.0))
	return out


static func loud(s: AudioStreamWAV) -> float:
	return levels(heard(RadioVoice.samples(s)), 0.1).max()


func _ready() -> void:
	# What is played, how loud, from how near, the size it is given, the most it may be turned up, and the loudest it may be.
	var hands := -19.0                    # what the hands do: well under speech
	var truck := -13.0                    # what a truck does to those beside it
	var list := [
		["motor, standing", Sounds.motor(), -9.0, 1.5, 5.0, 3.0, truck],
		["motor, at speed", Sounds.motor(), -4.0, 1.5, 5.0, 3.0, truck],
		["cabinet keypad", Sounds.small("beep"), 0.0, 0.5, 2.0, 3.0, -24.0],
		["parking gate or scale", Sounds.small("beep"), 0.0, 4.0, 6.0, 3.0, -22.0],
		["fire panel, trouble", Tones.get_tone("panel_trouble"), -6.0, 0.7, 2.5, 3.0, -22.0],
		["fire panel, alarm", Tones.get_tone("panel_alarm"), -6.0, 0.7, 2.5, 3.0, -20.0],
		["fire panel, reset", Tones.get_tone("panel_reset", false), -6.0, 0.7, 2.5, 3.0, -22.0],
		["pull station", Tones.get_tone("pull", false), -6.0, 0.7, 3.0, 3.0, hands],
		["low battery chirp", Sounds.chirp(), -6.0, 2.0, 6.0, 6.0, hands],
		["reverse, beside", TrashSounds.reverse(), -2.0, 3.0, 7.0, 3.0, truck],
		["warning buzzer in a cab", TrashSounds.buzzer(), -8.0, 0.8, 2.0, 3.0, truck],
		["pump", TrashSounds.pump(), -9.0, 2.0, 4.0, 3.0, truck],
		["sweeper fan", TrashSounds.pump(), -14.0, 1.5, 5.0, 3.0, truck],
		["brooms", TrashSounds.roll(), -14.0, 1.5, 4.0, 3.0, truck],
		["plow on the road", TrashSounds.roll(), -8.0, 3.0, 6.0, 3.0, truck],
		["air brake", TrashSounds.air(), 0.0, 1.5, 5.0, 3.0, truck],
		["steel on steel", TrashSounds.clang(), 0.0, 3.0, 5.0, 3.0, -9.0],
		["walk tick", Sounds.crossing("walk"), -9.0, 1.0, 1.6, 3.0, hands],
		["telephone", Tones.get_tone("telephone"), 0.0, 1.0, 1.0, 0.0, hands],
		["phone", Sounds.ring(), 0.0, 1.0, 1.0, 0.0, -13.0],
		["steps", Sounds.step(), -17.0, 1.0, 1.0, 0.0, hands],
		["cabinet hum", Sounds.hum(), -14.0, 0.7, 0.7, 3.0, hands],
		["rain", Sounds.rain(), -16.0, 1.0, 1.0, 0.0, hands],
		["bicycle bell", Sounds.bike_bell(), 0.0, 1.0, 3.0, 3.0, truck],
		["bicycle wheel", Sounds.freewheel(), -26.0, 1.0, 3.0, 3.0, hands],
	]
	for k: String in ["click", "clunk", "relay", "door", "rattle", "unplug", "wrench", "zap", "tick", "crash", "fall", "skid"]:
		var far := k in ["crash", "fall", "skid"]
		list.append([k + (", in the street" if far else ", at hand"), Sounds.small(k), 0.0, 5.0 if far else 1.0, 14.0 if k == "crash" else 4.0, 3.0, -4.0 if far else -13.0 if k == "zap" else hands])
	list.append(["ringing ears", Sounds.small("ring"), -14.0, 1.0, 1.0, 0.0, hands])
	for k: String in ["spray", "blower", "saw", "plate", "pour"]:
		list.append(["road tool, " + k, RoadSounds.loop(k), -3.0, 1.0, 4.0, 3.0, truck + 3.0])
	var talk := PhraseBank.new()
	ok(talk.open("merrimack"), "the recordings are there")
	print("  heard, dB   what (the most it may be)")
	for q: Array in list:
		var gain := minf(q[5], q[2] + (linear_to_db(q[4] / q[3])))
		var at: float = loud(q[1]) + gain
		print("  %6.1f      %s (%.0f)" % [at, q[0], q[6]])
		ok(at <= q[6], "%s: it's %.1f dB, and %.0f is enough" % [q[0], at, q[6]])
	_round()
	print("sounds: %d checks, %d failed" % [checks, fails])
	get_tree().quit(1 if fails > 0 else 0)


## No loop has a jump where it starts again, and what should be even is even.
func _round() -> void:
	var loops := {"motor": Sounds.motor(), "hum": Sounds.hum(), "rain": Sounds.rain(), "tires": Sounds.tires(), "discharge": Sounds.hose(), "siren": Sounds.siren(),
		"train horn": Sounds.train_horn(), "horn": Sounds.horn(0.7), "pump": TrashSounds.pump(), "groan": TrashSounds.groan(), "strain": TrashSounds.strain(), "roll": TrashSounds.roll(), "reverse": TrashSounds.reverse(), "buzzer": TrashSounds.buzzer(),
		"fire": TrashSounds.fire(), "yelp": EngineSounds.yelp(), "air horn": EngineSounds.air_horn(), "metro rumble": MetroCars._rumble(), "metro whine": MetroCars._hum()}
	for k: String in ["spray", "blower", "saw", "plate", "pour"]:
		loops["road " + k] = RoadSounds.loop(k)
	for k: String in loops:
		var x := RadioVoice.samples(loops[k])
		var most := 0.0
		for i in x.size() - 1:
			most = maxf(most, absf(x[i + 1] - x[i]))
		var seam := absf(x[0] - x[-1])
		var l := levels(heard(x), 0.05)
		print("  loop %s: %.1f s, step at the seam %.4f, largest inside %.4f, %.0f to %.0f dB" % [k, x.size() / RATE, seam, most, l.min(), l.max()])
		ok(seam <= most * 1.05, "%s: no click where it starts again: %.3f, %.3f inside" % [k, seam, most])
		if k in ["motor", "hum", "tires", "rain", "metro rumble", "metro whine"]:
			ok(l.max() - l.min() < 6.0, "%s: it's even, with no bursts: %.0f to %.0f dB" % [k, l.min(), l.max()])
	# A motor's hum is what is heard of it, and not the noise in it: above 500 Hz there is next to nothing.
	var x := RadioVoice.samples(Sounds.motor())
	var parts := []
	var n := int(RATE / 2.0)
	for at in range(0, x.size() - n + 1, n):
		parts.append(x.slice(at, at + n))
	if parts.size() > 1:
		var rest := PackedFloat32Array()
		rest.resize(n)
		for i in n:
			rest[i] = (parts[0][i] - parts[1][i]) / sqrt(2.0)
		var hum: float = levels(heard(parts[0]), 0.5).max()
		var noise: float = levels(heard(rest), 0.5).max()
		print("  motor: the hum %.1f dB, the noise in it %.1f" % [hum, noise])
		ok(noise < hum - 12.0, "the noise in a motor is well under its hum: %.1f, %.1f" % [noise, hum])
	else:
		ok(false, "a motor's noise doesn't repeat with every turn of a short loop")
