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
	_rates()
	_mix()
	_parcels()
	_till()
	_careers()
	_earnings()
	_board()
	_took()
	_mates()
	await _goodbye()
	print("net wire: %d checks, %d bad" % [n, bad])
	get_tree().quit(1 if bad else 0)


# ---------------------------------------------------------------- messages

func _shapes() -> void:
	var at := Transform3D(Basis(Vector3.UP, 0.4), Vector3(10, 0, 5))
	var who := {1: {"name": "Alma", "trade": "road"}}
	var books := {"open": [{"uid": 5, "title": "Pothole"}], "money": 12.5, "done_count": 2, "stars_sum": 9, "standing": 50.0}
	var good := {
		"hello": {"version": "1", "map": "m", "name": "Bo", "trade": ""}, "no": "Full", "chat": "Hi", "trade": "road", "loading": true, "who": who,
		"welcome": {"who": who, "saves": {}, "sites": Party._pack({}), "clock": [10.0, -1.0, 0, []]},
		"pose": [Vector3.ONE, 0.1, 0.2, false, true, at, "service", 0.0, false, [at, true, 3.0, 0.1, 0.0]],
		"doing": ["", ""], "clock": [10.0, 600.0, 1, [Vector4(10, 20, 300, 1)]], "folk": [[7, 3, Vector3.ONE, 0.2, false]],
		"wrecks": [[7, "sedan", 4.7, Color.RED, at]], "train": [0, "freight", 40.0, 1, 77], "cross": [0, 20.0, 1], "site": [3, Party._pack({}), null],
		"place": ["p1", Party._pack({})], "books": books, "add": ["road", 7, {"money": 10.0, "done_count": 1}], "took": 5,
		"save": ["road_career.json", "{}"], "task": ["Help", "Elm Street", Vector3.ONE], "desk": ["at", 4, "there"],
		"facts": Party._pack([]), "scene": Party._pack({"all": []}), "want": ["a"], "way": [[Vector3.ONE, 1.2, true]], "engine": ["to", Vector3.ONE],
		"ems": ["call", 7, {"at": Vector3.ONE, "nature": "crash", "place": "Elm Street", "scene": true}]}
	for k: String in good:
		ok(Wire.sane(k, good[k]), "a real %s passes" % k)
		for junk: Variant in [null, 5.5, {}, [], [null], [[]], Vector3.INF]:
			var nobody: bool = k in ["folk", "wrecks", "way"] and junk is Array and junk.is_empty() or k == "who" and junk is Dictionary or k == "want" and junk is Array
			ok(nobody or not Wire.sane(k, junk), "%s made of %s is dropped" % [k, junk])
	ok(Wire.sane("ems", ["off", 7]) and Wire.sane("ems", ["say", 7, "there"]) and not Wire.sane("ems", ["say", 7, "maybe"]) and not Wire.sane("ems", ["call", 7]), "what is said about an ambulance is one of the things there are")
	ok(Wire.sane("cross", [0, 20.0, -1]) and not Wire.sane("cross", [0, 20.0]) and not Wire.sane("cross", [0, INF, 0]) and not Wire.sane("cross", [0, 20.0, 9]), "a crossing's lights come with the post where the button was pressed, or none")
	ok(Wire.sane("something new", 1), "a kind it does not know is left to its reader")
	var pose: Array = good.pose.duplicate()
	pose[0] = Vector3(NAN, 0, 0)
	ok(not Wire.sane("pose", pose), "nobody stands nowhere")
	pose = good.pose.duplicate()
	pose[5] = Transform3D(Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO), Vector3.ZERO)
	ok(not Wire.sane("pose", pose), "a flat truck")
	ok(not Wire.sane("wrecks", [[7, "sedan", INF, Color.RED, at]]), "a wreck without end")
	ok(not Wire.sane("add", ["road", 7, {"money": NAN}]) and not Wire.sane("add", ["road", 7, {"script": 1}]) and not Wire.sane("add", ["road", "7", {}]), "money that is no number, or no money")
	var crowd := []
	crowd.resize(5000)
	crowd.fill([7, 3, Vector3.ONE, 0.2, false])
	ok(Wire.sane("clock", [1.0, -1.0, 0, [], [0.5, 0.0, -3.0, 0.1, 0.0, 0.2]]) and not Wire.sane("clock", [1.0, -1.0, 0, [], [0.5]]) and not Wire.sane("clock", [1.0, -1.0, 0, [], 7]), "snow is told whole or not at all")
	ok(Wire.sane("clock", [1.0, -1.0, 1, [], [0.5, 0.0, -3.0, 0.1, 0.0, 0.2], false, 0.8, true]) and not Wire.sane("clock", [1.0, -1.0, 1, [], [0.5, 0.0, -3.0, 0.1, 0.0, 0.2], false, 40.0, true]), "fog comes with the weather, and only as thick as it gets")
	ok(not Wire.sane("clock", [1e30, 600.0, 0, []]) and not Wire.sane("clock", [10.0, 1e30, 0, []]) and not Wire.sane("clock", [1 << 62, 600.0, 0, []]) and not Wire.num(1e30) and not Wire.num(-(1 << 62)), "no time is so late that counting up to it never ends")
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
	Party._radio_held[5] = PackedFloat32Array([0.1])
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


## So many of each kind and no more; a computer that was busy finds many at once and thinks no worse of anybody.
func _rates() -> void:
	var q := Rates.new()
	var t := 100.0
	# Everything a player really sends in a minute, and more, with the host standing still for five seconds in it.
	var each := {"pose": 15.0, "cars": 60.0, "facts": 4.0, "voice": 25.0, "folk": 5.0, "riders": 5.0, "site": 45.0, "doing": 1.0, "books": 1.0, "scene": 10.0, "moves": 30.0, "place": 25.0, "desk": 5.0}
	var lost := {}
	for kind: String in each:
		var n_ := int(each[kind] * 60.0)
		for i in n_:
			var at := t + i / float(each[kind])
			if at > t + 20.0 and at < t + 25.0:
				at = t + 25.0
			if not q.take(7, kind, at):
				lost[kind] = int(lost.get(kind, 0)) + 1
	for kind: String in ["facts", "scene", "site", "place", "books", "desk", "doing"]:
		ok(not lost.has(kind), "no %s of somebody who plays is dropped, though the host stood still: %s" % [kind, lost.get(kind, 0)])
	ok(not q.far(7), "and they stay")
	q.clear()
	var let := 0
	for i in 20000:
		let += int(q.take(7, "chat", t + i * 0.001))
	ok(let < 60, "of twenty thousand messages in twenty seconds %d are read" % let)
	ok(q.far(7) and q.dropped[7].chat == 20000 - let, "and whoever goes on like that is put out")
	ok(not q.far(8) and q.take(8, "chat", t + 20.0), "nobody else is")
	q.clear()
	for i in 5000:
		q.take(7, "pose", t)
	ok(not q.far(7), "five thousand at one moment are one bad moment")
	for i in 500:
		q.take(7, "kind %d" % i, t)
	ok(q._left[7].size() < 5, "kinds that there are none of are counted together")
	var us := Time.get_ticks_usec()
	for i in 10000:
		q.take(9, "pose", t + i * 0.1)
	print("  counting a message takes %.2f us" % ((Time.get_ticks_usec() - us) / 10000.0))
	var pose := [Vector3.ONE, 0.1, 0.2, false, true, Transform3D.IDENTITY, "service", 0.0, false, [Transform3D.IDENTITY, true, 3.0, 0.1, 0.0]]
	us = Time.get_ticks_usec()
	for i in 10000:
		Wire.sane("pose", pose)
	print("  looking over where somebody stands takes %.2f us" % ((Time.get_ticks_usec() - us) / 10000.0))


## One byte too many, or too few, or a length that is a lie: nothing comes of it, and at once.
func _parcels() -> void:
	var v := [[5, Vector3.ONE, "Elm Street"]]
	var b := Party._pack(v)
	ok(Party._unpack(b) == v, "what is packed comes out again")
	var more := b.duplicate()
	more.append(0)
	var us := Time.get_ticks_usec()
	ok(Party._unpack(more) in [v, null], "a byte too many does not stop the game")
	ok(Party._unpack(b.slice(0, b.size() - 3)) == null and Party._unpack(PackedByteArray([1, 2])) == null, "nor a few too few")
	more = b.duplicate()
	more.encode_u32(0, 0xFFFFFFFF)
	ok(Party._unpack(more) == null, "nor a length that there cannot be")
	more.encode_u32(0, 3)
	ok(Party._unpack(more) == null, "nor one that is too short")
	var zeros := PackedByteArray()
	zeros.resize(3 << 20)
	ok(Party._unpack(Party._pack(zeros)) == null, "nor a small parcel with a great deal in it")
	ok(Time.get_ticks_usec() - us < 500000, "and all of that takes no time")


## Two who talk at once are both heard, at their own speed.
func _mix() -> void:
	var a := PackedFloat32Array()
	var b := PackedFloat32Array()
	a.resize(1000)
	a.fill(0.25)
	b.resize(600)
	b.fill(0.5)
	var held := {5: a, 6: b}
	var one := Talk.mix(held, 400)
	ok(one.size() == 400 and is_equal_approx(one[0], 0.75) and is_equal_approx(one[399], 0.75), "one over the other, not one after the other")
	var two := Talk.mix(held, 5000)
	ok(two.size() == 600 and is_equal_approx(two[100], 0.75) and is_equal_approx(two[599], 0.25) and held.is_empty(), "as long as the one who talks longest, and nothing is left")
	b.fill(1.0)
	a.fill(1.0)
	held = {5: a, 6: b, 7: b}
	ok(Array(Talk.mix(held, 1000)).max() <= 1.0, "and never louder than the radio can be")
	ok(Talk.mix({}, 100).is_empty(), "nobody is silence")


## The keeper of a trade's books goes without saving: the host has what everybody earned.
func _till() -> void:
	Party.host = true
	Party.on = true
	Party.who = {1: {"name": "Host", "trade": ""}, 900: {"name": "Alma", "trade": ""}, 20: {"name": "Bo", "trade": ""}}
	Party._kept = {"road_career.json": JSON.stringify({"money": 10.0, "done": 1, "stars": 3, "stock": {"cone": 4}, "shop": {"now": 700.0, "standing": 50.0}})}
	Party._takes_up(900, "road")
	Party._takes_up(20, "road")
	var books := {"open": [], "money": 250.0, "done_count": 3, "stars_sum": 12, "standing": 55.0}
	var was := Party.game
	Party.game = Game.new()
	Party.game.started = false
	Party._see_books(20, books)
	Party.till.write()
	ok(JSON.parse_string(Party.kept("road_career.json")).money == 10.0, "only whoever keeps the books is asked for them")
	Party._see_books(900, books)
	Party._went(900)
	var d: Dictionary = JSON.parse_string(Party.kept("road_career.json"))
	ok(d.money == 250.0 and int(d.done) == 3 and int(d.stars) == 12 and d.shop.standing == 55.0, "the pay is in the host's file though the keeper never saved: %s" % d)
	ok(d.stock.cone == 4 and d.shop.now == 700.0, "and the rest of the career is as it was")
	var text := JSON.stringify({"money": 300.0, "done": 4, "stars": 15, "shop": {"standing": 56.0}})
	Party._takes_up(1, "road")
	Party._see_save(1, "road_career.json", text)
	ok(JSON.parse_string(Party.kept("road_career.json")).money == 250.0, "one who does not keep them cannot write them")
	ok(not Party._host_saves("road_career.json", text) and Party._host_saves("water_career.json", text), "not even the host, but trades that nobody else has are the host's")
	Party._see_save(20, "water_career.json", text)
	ok(JSON.parse_string(Party.kept("road_career.json")).money == 250.0, "nor somebody else's trade")
	Party._see_save(20, "road_career.json", text)
	ok(JSON.parse_string(Party.kept("road_career.json")).money == 300.0, "the keeper does")
	# Practice keeps no books.
	Party._takes_up(20, "road", true)
	ok(Party._keeper("road") == 1 and Party.first("road") == 1, "whoever begins to practice hands them on")
	Party._takes_up(20, "road", false)
	ok(Party._keeper("road") == 1, "and does not get them back")
	Party.game.free()
	Party.game = was
	Party.on = false
	Party.host = false
	Party.who = {}
	Party._kept = {}
	Party.till = Till.new()
	ok(Till.trade_of("career.json") == "signal" and Till.trade_of("studies.json") == "signal" and Till.trade_of(Till.file_of("water")) == "water" and Till.file_of("signal") == "career.json", "each file has its trade")


## The keeper of the books goes at any moment, and messages are still under way: nothing that a helper earned is lost or
## counted twice.
func _earnings() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 11
	var wrong := 0
	for run in 300:
		var all: Array = [Earned.new(), Earned.new(), Earned.new(), Earned.new()]
		var money := [0.0, 0.0, 0.0, 0.0]     # as each has it
		var here := [0, 1, 2, 3]              # the first of them keeps the books
		var due := 0.0
		var post := []                        # [to, what]: in order, and lost with whoever goes
		for i in 60:
			var k: int = here[0]
			var w: int = here[r.randi() % here.size()]
			match r.randi() % 5:
				0, 1:
					var n := float(r.randi_range(-20, 60))
					if w != k:
						due += n
						money[w] += n
						(all[w] as Earned).earn({"money": n})
						post.append([k, "add", (all[w] as Earned).mark, (all[w] as Earned).mine.duplicate()])
				2:
					for o: int in here.slice(1):
						post.append([o, "books", money[k], (all[k] as Earned).taken.duplicate(true)])
				3:
					for n in r.randi_range(0, 4):
						if not post.is_empty():
							_deliver(post.pop_front(), all, money)
				4:
					if here.size() > 1 and r.randf() < 0.3:
						# Some of what they sent arrives before they are gone, and the rest never does.
						here.pop_front()
						var next: int = here[0]
						post = post.filter(func(q: Array) -> bool: return q[0] != k and (q[1] != "books" or r.randf() < 0.5))
						for q: Array in post.duplicate():
							_deliver(q, all, money)
						post.clear()
						(all[next] as Earned).start()
						for o: int in here.slice(1):
							# What the next one earned is with them alone until their books have come.
							_deliver([o, "books", money[next], (all[next] as Earned).taken.duplicate(true)], all, money)
							post.append([next, "add", (all[o] as Earned).mark, (all[o] as Earned).mine.duplicate()])
		for q: Array in post:
			_deliver(q, all, money)
		var last: int = here[0]
		for o: int in here.slice(1):
			_deliver([last, "add", (all[o] as Earned).mark, (all[o] as Earned).mine], all, money)
		if absf(money[last] - due) > 0.01:
			wrong += 1
	ok(wrong == 0, "the money is right whenever the keeper goes: wrong in %d of 300" % wrong)
	var t := Earned.new()
	for i in 200:
		t.take(i, {"money": 1.0})
	ok(t.taken.size() == Earned.MOST and t.take(199, {"money": 1.0}).is_empty() and Earned.sound(t.taken), "counts that are long over are forgotten")
	ok(not Earned.sound({"a": {}}) and not Earned.sound({1: {"script": 1}}) and not Earned.sound({1: 5}), "and one that is none is not let in")


func _deliver(q: Array, all: Array, money: Array) -> void:
	var t: Earned = all[q[0]]
	if q[1] == "add":
		money[q[0]] += t.take(q[2], q[3]).get("money", 0.0)
	else:
		t.hear(q[3])
		money[q[0]] = q[2] + t.owed().get("money", 0.0)


func _careers() -> void:
	var good := {"money": 5, "done": 1, "stars": 2, "stock": {"a": 1}, "map": "m", "shop": {"now": 5.0, "standing": 50.0, "orders": [{"type": "a", "n": 1, "due": 5.0}], "today": {}, "week": {}, "record": []}}
	ok(Fit.career("career.json", JSON.stringify(good)) and Fit.career("career.json", "{}"), "a career is one, a new one too")
	for q: Array in [["money", "much"], ["stock", [1]], ["shop", 5], ["shop", {"orders": [5]}], ["shop", {"orders": [{"type": "a"}]}], ["shop", {"now": "noon"}], ["shop", {"today": 1}]]:
		var d := good.duplicate(true)
		d[q[0]] = q[1]
		ok(not Fit.career("career.json", JSON.stringify(d)), "%s: %s is none" % q)
	ok(not Fit.career("career.json", "[]") and not Fit.career("career.json", "{"), "and neither is anything else")


## The board of the first dispatcher, all the way in.
func _board() -> void:
	var b := DispatchBoard.new()
	b.add_unit("Line 1", "Line", "", Vector3.ONE)
	b.open("wires", Vector3(5, 0, 5), "Elm Street", {"Line": {"kind": "wire_down"}})
	b.request("Alma", "Signal", Vector3.ZERO, "Elm Street", 5)
	b.answer(b.calls[0])
	b.ask(b.calls[0], Incidents.ASKS.keys()[0])
	var good: Dictionary = Party._unpack(Party._pack(b.pack(Party._wrap)))
	ok(Fit.board(good), "a real board passes")
	var r := RandomNumberGenerator.new()
	r.seed = 3
	var watch := Spite.watch()
	var let := 0
	for i in 4000:
		var bad_: Variant = Spite.twist(good, r)
		if Fit.board(bad_):
			let += 1
			DispatchBoard.new().unpack(bad_, func(v: Variant) -> Variant: return v)
	ok(watch.since().is_empty(), "four thousand spoiled ones do no harm (%d were still sound)" % let)
	OS.remove_logger(watch)
	ok(Fit.summary({"calls": [[1, "Pothole", "Elm Street", "Routine", ["Road 1"]]], "log": []}) and not Fit.summary({"calls": [[1, "Pothole", 5, "", []]], "log": []}) and not Fit.summary({"calls": [], "log": [5]}), "and so is what everybody may see")


## A call that another player has taken is not put back on the list.
func _took() -> void:
	var g := Game.new()
	g.dispatch = DispatchTrade.new()
	var link := DispatchLink.new(g.dispatch)
	link.given[4] = {"job": {"uid": 77}, "title": "A", "place": "B", "at": Vector3.ZERO, "state": "told", "active": false, "near": 0.0}
	link.given[5] = {"job": {"uid": 78}, "title": "A", "place": "B", "at": Vector3.ZERO, "state": "going", "active": true, "near": 0.0}
	link.taken(77)
	link.taken(78)
	ok(not link.given.has(4) and link.given.has(5), "a call somebody else took is theirs, and one in hand is mine")
	link.free()
	g.dispatch.free()
	g.free()


## The city is built again under those who stand in it.
func _mates() -> void:
	var m := Mate.new()
	Party.mates[5] = m
	var gone := Mate.new()
	Party.mates[6] = gone
	gone.free()
	var watch := Spite.watch()
	Party.game = null
	ok(Party.mates.is_empty() and m.is_queued_for_deletion() and watch.since().is_empty(), "nobody is left standing in a city that is gone")
	OS.remove_logger(watch)
	var made: int = Vehicles._meshes.size()
	m = Mate.new()
	add_child(m)
	m.set_process(false)
	var pose := [Vector3.ONE, 0.1, 0.2, false, true, Transform3D.IDENTITY, "flying saucer", 0.0, false]
	m.pose(pose)
	pose[6] = "sedan;1"
	m.pose(pose)
	ok(Vehicles._meshes.size() == made and m.ride.multimesh.mesh == null, "a vehicle there is none of is not made up")
	m.free()


## A relay between two computers that loses what it is told to.
class Relay:
	var door := PacketPeerUDP.new()
	var on_ := PacketPeerUDP.new()
	var deaf := false

	func _init(from: int, to: int) -> void:
		door.bind(from, "127.0.0.1")
		on_.connect_to_host("127.0.0.1", to)

	func go() -> void:
		while door.get_available_packet_count() > 0:
			var b := door.get_packet()
			door.set_dest_address(door.get_packet_ip(), door.get_packet_port())
			if not deaf:
				on_.put_packet(b)
		while on_.get_available_packet_count() > 0:
			var b := on_.get_packet()
			if not deaf:
				door.put_packet(b)


## Whoever leaves is gone at once, even when the first goodbye is lost on the way.
func _goodbye() -> void:
	var port := 30000 + OS.get_process_id() % 5000
	var h := ENetMultiplayerPeer.new()
	ok(h.create_server(port, 7, 4) == OK, "a host")
	var seen := [0, false]
	h.peer_connected.connect(func(_i: int) -> void: seen[0] += 1)
	h.peer_disconnected.connect(func(_i: int) -> void: seen[1] = true)
	var way := Relay.new(port + 5000, port)
	var c := ENetMultiplayerPeer.new()
	c.create_client("127.0.0.1", port + 5000, 4)
	multiplayer.connected_to_server.disconnect(Party._in)
	multiplayer.multiplayer_peer = c
	var pump := func(secs: float, until: Callable) -> bool:
		# The messages take real time to get there and back.
		var end := Time.get_ticks_msec() + int(secs * 1000.0)
		while Time.get_ticks_msec() < end:
			h.poll()
			way.go()
			if until.call():
				return true
			await get_tree().process_frame
		return false
	await pump.call(5.0, func() -> bool: return seen[0] == 1 and c.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED)
	ok(seen[0] == 1, "somebody comes")
	way.deaf = true
	Party.on = true
	Party.leave()
	await pump.call(0.25, func() -> bool: return false)
	ok(not seen[1], "their first goodbye is lost")
	way.deaf = false
	var since := Time.get_ticks_msec()
	ok(await pump.call(3.0, func() -> bool: return seen[1]), "and the next one is heard, after %d ms" % (Time.get_ticks_msec() - since))
	await pump.call(3.5, func() -> bool: return Party._going.is_empty())
	ok(Party._going.is_empty(), "and nothing is left of the connection")
	h.close()
	multiplayer.connected_to_server.connect(Party._in)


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
