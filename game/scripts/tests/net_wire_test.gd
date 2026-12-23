extends Node
## What comes in from other players, with no second game and no screen: every real message passes, and broken or
## spiteful ones do nothing.
##   godot --headless --path game res://scenes/net_wire_test.tscn -- --test

var bad := 0
var n := 0


func ok(c: bool, what: String) -> void:
	n += 1
	if not c:
		bad += 1
		print("FAIL ", what)


func _ready() -> void:
	_shapes()
	_cars()
	_packed()
	_home()
	_first()
	_lines()
	_leave()
	_voice()
	_train()
	print("net wire: %d checks, %d bad" % [n, bad])
	get_tree().quit(1 if bad else 0)


# ---------------------------------------------------------------- messages

func _shapes() -> void:
	var at := Transform3D(Basis(Vector3.UP, 0.4), Vector3(10, 0, 5))
	var who := {1: {"name": "Alma", "trade": "road"}}
	var books := {"open": [{"uid": 5, "title": "Pothole"}], "money": 12.5, "done_count": 2, "stars_sum": 9, "standing": 50.0}
	var good := {
		"hello": {"version": "1", "map": "m", "name": "Bo", "trade": ""}, "no": "Full", "chat": "Hi", "trade": "road", "who": who,
		"welcome": {"who": who, "saves": {}, "sites": Party._pack({}), "clock": [10.0, -1.0, 0, false]},
		"pose": [Vector3.ONE, 0.1, 0.2, false, true, at, "service", 0.0, false, [at, true, 3.0, 0.1, 0.0]],
		"doing": ["", ""], "clock": [10.0, 600.0, 1, false], "folk": [[7, 3, Vector3.ONE, 0.2, false]],
		"wrecks": [[7, "sedan", 4.7, Color.RED, at]], "train": [0, "freight", 40.0, 1, 77], "site": [3, Party._pack({}), null],
		"place": ["p1", Party._pack({})], "books": books, "add": ["road", {"money": 10.0, "done_count": 1}], "took": 5,
		"save": ["road_career.json", "{}"], "task": ["Help", "Elm Street", Vector3.ONE], "desk": ["at", 4, "there"],
		"facts": Party._pack([]), "scene": Party._pack({"all": []}), "want": ["a"], "way": [[Vector3.ONE, 1.2, true]], "engine": ["to", Vector3.ONE]}
	for k: String in good:
		ok(Wire.sane(k, good[k]), "a real %s passes" % k)
		for junk: Variant in [null, 5.5, {}, [], [null], [[]], Vector3.INF]:
			var nobody: bool = k in ["folk", "wrecks", "way"] and junk is Array and junk.is_empty() or k == "who" and junk is Dictionary or k == "want" and junk is Array
			ok(nobody or not Wire.sane(k, junk), "%s made of %s is dropped" % [k, junk])
	ok(Wire.sane("something new", 1), "a kind it does not know is left to its reader")
	var pose: Array = good.pose.duplicate()
	pose[0] = Vector3(NAN, 0, 0)
	ok(not Wire.sane("pose", pose), "nobody stands nowhere")
	pose = good.pose.duplicate()
	pose[5] = Transform3D(Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO), Vector3.ZERO)
	ok(not Wire.sane("pose", pose), "a flat truck")
	ok(not Wire.sane("wrecks", [[7, "sedan", INF, Color.RED, at]]), "a wreck without end")
	ok(not Wire.sane("add", ["road", {"money": NAN}]) and not Wire.sane("add", ["road", {"script": 1}]), "money that is no number, or no money")
	var crowd := []
	crowd.resize(5000)
	crowd.fill([7, 3, Vector3.ONE, 0.2, false])
	ok(Wire.sane("clock", [1.0, -1.0, 0, [], [0.5, 0.0, -3.0, 0.1, 0.0, 0.2]]) and not Wire.sane("clock", [1.0, -1.0, 0, [], [0.5]]) and not Wire.sane("clock", [1.0, -1.0, 0, [], 7]), "snow is told whole or not at all")
	ok(not Wire.sane("folk", crowd), "a crowd larger than a street")
	ok(not Wire.sane("desk", ["do", "send", 1, ["no such call", [], 1]]) and Wire.sane("desk", ["do", "send", 1, ["wires", ["Line 1"], 1]]), "a call of a kind there is none of")


## The traffic: a count that says more than there is, lanes that do not exist, and places that are no places.
func _cars() -> void:
	var t := Traffic.new()
	t.net = {"lanes": [{"e": 0, "p": [0.0, 0.0, 0.0, 50.0, 0.0, 0.0], "to": 0, "next": []}], "edges": [{"mph": 25.0}]}
	var kinds := ["sedan"]
	var l: Array = []
	for i in 3:
		var c := Traffic.Car.new()
		c.uid = 100 + i
		c.kind = "sedan"
		c.pos = Vector3(i, 0, 0)
		c.dir = Vector3.RIGHT
		c.length = 4.7
		c.lane = [-1, 20000, -1][i]
		c.want = 30000
		if i == 2:
			c.pos.x = NAN
		l.append(c)
	var b := StreamPeerBuffer.new()
	Party._put_cars(b, l)
	ok(b.data_array.size() == 2 + 3 * Wire.CAR, "a car takes %d bytes" % Wire.CAR)
	var data := b.data_array
	data.encode_u16(0, 65535)
	b = StreamPeerBuffer.new()
	b.data_array = data
	var here := {}
	Party._get_cars(b, t, kinds, here)
	ok(t.cars.size() == 2 and here.size() == 2, "only the cars that are there, and that are somewhere: %d" % t.cars.size())
	ok(t.cars.all(func(c: Traffic.Car) -> bool: return c.lane == -1 and c.want == -1), "in no lane that does not exist")
	t.free()


func _packed() -> void:
	ok(Party._unpack(Party._pack({"a": 1})) == {"a": 1}, "packed and unpacked")
	ok(Party._unpack(PackedByteArray([1, 2, 3])) == null, "rubbish unpacks to nothing")
	ok(not Wire.site_state(null) and not Wire.site_state({"site": {}}) and Wire.site_state({"site": {}, "cab": {}, "ctl": {}}), "a signal's state is whole or not at all")
	ok(not Wire.place_state({"sys": {}, "devs": [[1]], "doors": []}), "and a building's")


## Whoever was in a trade first keeps its books, whatever number the network gave to those who came later.
func _first() -> void:
	Party.host = true
	Party.who = {1: {"name": "Host", "trade": ""}, 900: {"name": "Alma", "trade": ""}}
	Party._takes_up(900, "road")
	ok(Party._keeper("road") == 900, "the only one keeps the books")
	Party.who[20] = {"name": "Bo", "trade": ""}
	Party._takes_up(20, "road")
	ok(Party._keeper("road") == 900, "one who comes later does not take them over")
	Party._takes_up(1, "road")
	Party._takes_up(900, "road")
	ok(Party._keeper("road") == 900, "not even the host, and beginning again changes nothing")
	Party._takes_up(900, "water")
	ok(Party._keeper("road") == 20 and Party._keeper("water") == 900, "the next one has them once the first does something else")
	Party._takes_up(900, "road")
	ok(Party._keeper("road") == 20, "and coming back is coming last")
	ok(Party.first("power") == 0, "nobody in a trade is nobody")
	Party.host = false
	Party.who = {}


## Two players walking apart: the one who runs the streets keeps sending for as long as the other listens.
func _lines() -> void:
	var at := {1: Vector3.ZERO, 50: Vector3(380, 0, 0)}
	Party.followers = []
	ok(Party._lines(at)[50] == 0, "too far apart to begin with")
	Party.followers = [50]
	ok(Party._lines(at)[50] == 1, "but not to go on with")
	at[50].x = 440.0
	ok(Party._lines(at)[50] == 0, "until they are farther still")
	var who := Party.who
	Party.who = {1: {"name": "A", "trade": "signal"}, 50: {"name": "B", "trade": "water"}}
	Party.followers = []
	at[50].x = 5000.0
	ok(Party._lines(at)[50] == 1, "the host runs the streets for others however far off they are")
	Party.who[50].trade = "police"
	ok(Party._lines(at)[50] == 0, "but not for those who stop cars themselves")
	Party.who = who
	var one := PackedFloat32Array([7, 3, 1, 1, 2, 3, 0.5, 4])
	var bad_ := [PackedFloat32Array([7, 3, 99, 1, 2, 3, 0.5, 4]), PackedFloat32Array([7, 3, 1, NAN, 2, 3, 0.5, 4]), PackedFloat32Array([7, 3, 1]), [7, 3, 1, 1, 2, 3, 0.5, 4]]
	ok(Wire.sane("riders", one) and not bad_.any(func(l: Variant) -> bool: return Wire.sane("riders", l)), "riders are looked over like the rest")
	Party.followers = []


## Nothing of one company is left when the next one opens, but what was changed in the city before it opened is known.
func _leave() -> void:
	Party._late["p1"] = {}
	Party._books = {"money": 3.0}
	Party._sent["books"] = 5
	Party._mine[4] = 1.0
	Party.talk.on = true
	Party._radio_held.resize(100)
	Party.leave()
	ok(Party._late.is_empty() and Party._books.is_empty() and Party._sent.is_empty() and Party._mine.is_empty() and Party._radio_held.is_empty(), "nothing is left over")
	ok(not Party.talk.on, "and nobody is still talking")
	var world: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Maps.find(GameState.map_id).dir.path_join("world.json")))
	var s := SignalSite.new(world.signals[0], 36000.0)
	Party.touch(s)
	Party.leave()
	ok(Party._dirty.has(s.id) and Party._mine.is_empty(), "a signal changed before anybody joined is not forgotten")
	Party.game = null
	ok(Party._dirty.is_empty(), "until the city is built again")


## Speech keeps its length whatever the frame rate, and a held tone has no gaps in it.
func _voice() -> void:
	for rate: float in [44100.0, 48000.0]:
		for piece: int in [331, 735, 1470]:
			var t := Talk.new()
			var got := PackedByteArray()
			t.spoke.connect(func(b: PackedByteArray) -> void: got.append_array(b))
			var i := 0
			while i < int(rate) * 2:
				var f := PackedVector2Array()
				for k in piece:
					f.append(Vector2.ONE * 0.5 * sin(TAU * 200.0 * (i + k) / rate))
				t.take(f, rate)
				i += piece
			ok(absi(got.size() - Talk.RATE * 2) <= Talk.PACKET + 40, "two seconds stay two seconds at %d in pieces of %d: %d" % [int(rate), piece, got.size()])
			var s := Talk.open_up(got)
			var jump := 0.0
			for k in range(1, s.size()):
				jump = maxf(jump, absf(s[k] - s[k - 1]))
			ok(jump < 0.075, "with no click in them: %.3f" % jump)
			t.free()


## The train another player sees is the same one, car for car.
func _train() -> void:
	var r := Railway.new()
	add_child(r)
	r.pts = [Vector3.ZERO, Vector3(2000, 0, 0)]
	r.cum = [0.0, 2000.0]
	r.crossings = [{"s": 1000.0}]
	r.set_process(false)
	for k in 4:
		var a := r.send(0)
		var c: Array = a.call
		var b := r.send(c[0], c[1], c[2], c[3], c[4])
		ok(a.cars.size() == b.cars.size() and range(a.cars.size()).all(func(i: int) -> bool: return a.cars[i][2] == b.cars[i][2] and a.cars[i][0].get_child(0).mesh == b.cars[i][0].get_child(0).mesh), "a %s of %d cars is the same on both sides" % [a.kind, a.cars.size()])
	r.free()


## Only computers on this network, and only the files that hold a career.
func _home() -> void:
	for a: String in ["192.168.1.20", "10.0.0.7", "172.16.4.1", "127.0.0.1", "localhost", "fe80::1", "fd12:3456::1", "::ffff:192.168.1.20", "169.254.3.4"]:
		ok(Party.home_only(a), "%s is on the local network" % a)
	for a: String in ["8.8.8.8", "172.32.0.1", "2001:db8::1", "fdic.example", "fe80.example.com", "10.1.example.com", "10.1.2.example", "", "192.168.1"]:
		ok(not Party.home_only(a), "%s is not" % a)
	for f: String in ["career.json", "road_career.json", "studies.json"]:
		ok(Wire.is_save(f), "%s is a career" % f)
	for f: String in ["other.json", "settings.cfg", "../career.json", "maps/career.json", "..\\career.json"]:
		ok(not Wire.is_save(f) and not Wire.sane("save", [f, "{}"]), "%s is not written for anybody" % f)
