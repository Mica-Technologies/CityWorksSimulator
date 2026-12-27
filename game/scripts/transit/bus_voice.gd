class_name BusVoice
extends AudioStreamPlayer3D
## The bus calls out its stops, as buses do for those who cannot see the board: a chime, and the name of the stop from the
## recordings of the map's streets. Where there is none it only chimes, and the words are on the display all the same.

const VOICE := "works"
const LONG := {"St": "Street", "Ave": "Avenue", "Rd": "Road", "Dr": "Drive", "Ln": "Lane", "Ct": "Court", "Pl": "Place", "Blvd": "Boulevard"}

var bank: PhraseBank


func _init() -> void:
	unit_size = 3.0
	max_distance = 25.0
	volume_db = -4.0


## "Elm St" as it is said.
static func whole(street: String) -> String:
	var at := street.rfind(" ")
	return street.left(at + 1) + str(LONG.get(street.substr(at + 1), street.substr(at + 1)))


## The recordings that say a stop: the corner in one piece, or one street and then the other. [] when there are none.
func parts(stop: String, last := false) -> Array[String]:
	var out: Array[String] = []
	if bank == null:
		return out
	var names := Array(stop.split(" at ")).map(whole)
	var both := " at ".join(names) + "."
	if bank.has(VOICE, both):
		out.append(both)
	elif names.all(func(n: String) -> bool: return bank.has(VOICE, n + ",")):
		for n: String in names:
			out.append(n + ",")
	if out.is_empty():
		return out
	if bank.has(VOICE, "Next stop,"):
		out.push_front("Next stop,")
	if last and bank.has(VOICE, "This is the last stop. Thank you for riding."):
		out.append("This is the last stop. Thank you for riding.")
	return out


## Says it, and gives the words for the display.
func call_out(stop: String, last := false) -> String:
	var list: Array[AudioStream] = [CityBus.gong()]
	for p in parts(stop, last):
		list.append(bank.stream(VOICE, p))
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
