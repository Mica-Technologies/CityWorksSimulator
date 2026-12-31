class_name BusVoice
extends AudioStreamPlayer3D
## The bus calls out its stops, as buses do for those who cannot see the board: a chime, and the name of the stop from the
## stop. The words are under "bus" in phrases.json. Where there is no speech the bus only chimes, and the words are on the display
## all the same.

var bank: PhraseBank
var _after: Array[String] = []      # what comes after the chime
var _chime := 0.0
var _patience := 0.0


func _init() -> void:
	unit_size = 3.0
	max_distance = 25.0


## "Elm St" as it is said.
static func whole(street: String, long: Dictionary) -> String:
	var at := street.rfind(" ")
	return street.left(at + 1) + str(long.get(street.substr(at + 1), street.substr(at + 1)))


## What says a stop, or [] when nothing can.
func parts(stop: String, last := false) -> Array[String]:
	var out: Array[String] = []
	if bank == null or not bank.phrases.has("bus"):
		return out
	var b: Dictionary = bank.phrases.bus
	var name_ := str(b.stop).format({"stop": " at ".join(Array(stop.split(" at ")).map(whole.bind(b.long)))})
	if not bank.has(b.voice, name_):
		return out
	out.assign([b.next, name_] + ([b.last] if last else []))
	return out


## What will be called out soon, so that it is ready by then.
func expect(stop: String, last := false) -> void:
	var said := parts(stop, last)
	if not said.is_empty():
		bank.prepare(bank.phrases.bus.voice, said)


## Says it, and gives the words for the display.
func call_out(stop: String, last := false) -> String:
	expect(stop, last)
	_after = parts(stop, last)
	stream = CityBus.gong()
	_chime = stream.get_length()
	_patience = 5.0
	if is_inside_tree():
		play()
	return ("Last stop: %s. Thank you for riding." if last else "Next stop: %s.") % stop


func _process(delta: float) -> void:
	if _after.is_empty():
		return
	_chime -= delta
	if _chime > 0.0:
		return
	var voice: String = bank.phrases.bus.voice
	_patience -= delta
	if bank.ready(voice, _after) or _patience < 0.0:
		var said := bank.line(voice, _after)
		_after = []
		if not said.is_empty():
			stream = said[0]
			play()
