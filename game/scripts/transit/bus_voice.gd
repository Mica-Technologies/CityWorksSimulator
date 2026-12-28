class_name BusVoice
extends AudioStreamPlayer3D
## The bus calls out its stops, as buses do for those who cannot see the board: a chime, and the name of the stop from the
## recordings of the map. The words are under "bus" in phrases.json. Where a stop has no recording the bus only chimes, and the
## words are on the display all the same.

var bank: PhraseBank


func _init() -> void:
	unit_size = 3.0
	max_distance = 25.0
	volume_db = -4.0


## "Elm St" as it is said. tools/voice/build.mjs does the same.
static func whole(street: String, long: Dictionary) -> String:
	var at := street.rfind(" ")
	return street.left(at + 1) + str(long.get(street.substr(at + 1), street.substr(at + 1)))


## The recordings that say a stop, or [] when it has none.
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


## Says it, and gives the words for the display.
func call_out(stop: String, last := false) -> String:
	var list: Array[AudioStream] = [CityBus.gong()]
	var said := parts(stop, last)
	if not said.is_empty():
		list.append_array(bank.line(bank.phrases.bus.voice, said))
	var all := AudioStreamPlaylist.new()
	all.loop = false
	all.shuffle = false
	all.fade_time = 0.0
	all.stream_count = list.size()
	for i in list.size():
		all.set_list_stream(i, list[i])
	stream = all
	if is_inside_tree():
		play()
	return ("Last stop: %s. Thank you for riding." if last else "Next stop: %s.") % stop
