extends Node
## Playing together on the local network. One player's computer is the host and keeps the company: its careers,
## its clock and its weather. Everyone else joins it.
##
## Where players are near each other, one of them runs the traffic, the trains and the signals there and the
## others are shown the same. Whoever works on something is right about it: what they have done goes to all.
## Nothing is ever sent beyond the local network, and only computers on it are let in.

signal changed                       # who is here, or whether we are
signal said(who: String, text: String, kind: String)
signal found                         # a company on the network has answered

const PORT := 24850
const ASK := 24851
const MOST := 8
const NEAR := 330.0
const FAR := 430.0
const FIELDS := ["money", "done_count", "stars_sum"]

var on := false
var host := false
var game: Game:
	set(v):
		game = v
		_dirty.clear()           # a new city, as it was built
		_no_mates()              # they stood in the old one
var name_ := ""
var who := {}                        # id -> {name, trade, since}, everyone, me as well
var mates := {}                      # id -> Mate
var doing := {}                      # id -> [what they are on, where]
var list := {}                       # address -> {name, people, version, map, heard}
var led := 0                         # who runs the streets round me, or nobody
var followers: Array = []            # those I run them for
var trouble := ""                    # why it did not work, for the page
var joined := false                  # the host has let us in
var talk := Talk.new()
var works := Works.new()             # what the trades do to the city
var rates := Rates.new()             # how much each of the others may send
var till := Till.new()               # the careers, on the host's computer
var refused := 0                     # messages that were not as they should be
var turned_away: Array = []            # what the latest of them were, and why: for the tests
var _out := {}                       # those who are being put out: nothing more is heard from them
var _going: Array = []               # connections that are being closed: [the peer, until when]
var earned := Earned.new()             # what I have earned while somebody else keeps the books
var _kept := {}                      # careers a test would have written
var radio_from := ""                 # who is on the radio now
var _radio_t := 0.0
var _mine := {}                      # site or place id -> until when I am right about it
var _dirty := {}                     # site id -> its state differs from a fresh map's
var _sent := {}
var _was_led := 0
var _cars_at := -10.0
var _t := {}
var _order := 0                      # counts who took up a trade before whom: the host does the counting
var _applying := -1                  # the frame in which something of theirs is being put in
var _utility := {}
var _late := {}                      # place id -> state that came before the place was built
var _cars := {}                      # uid -> Traffic.Car, those shown for somebody else
var _round := 0
var _got_round := -1
var _parts := {}
var _walkers := {}
var _hulks := {}
var _wreck_box: Node3D
var _books := {}                     # what the trade's numbers were when last agreed
var _trucks := {}                    # who -> [where their truck is, its kind, whether they drive it], heard also while my city is still being built
var _lent := {}                      # who -> the call off my list that they are on
var _loads := true                   # my own computer builds what is round me
var _loading := {}                   # who -> whether theirs does. Until they say otherwise, it does.
var _day := -1
var _finder: PacketPeerUDP
var _door: PacketPeerUDP
var _radio := AudioStreamPlayer.new()
var _radio_out: AudioStreamGeneratorPlayback
var _radio_held := {}                # who -> what they have said that has not been played


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	name_ = GameState.net_name if GameState.net_name != "" else "Technician"
	add_child(talk)
	add_child(works)
	talk.spoke.connect(_speak)
	var g := AudioStreamGenerator.new()
	g.mix_rate = Talk.RATE
	g.buffer_length = 0.5
	_radio.stream = g
	add_child(_radio)
	multiplayer.peer_connected.connect(_came)
	multiplayer.peer_disconnected.connect(_went)
	multiplayer.connected_to_server.connect(_in)
	multiplayer.connection_failed.connect(func() -> void: leave("Nobody answered at that address. Check it, and that the host's company is open."))
	multiplayer.server_disconnected.connect(func() -> void: leave("The host closed the company."))
	GameState.remake.connect(func(s: SignalSite) -> void:
		if _applying != Engine.get_process_frames():
			touch(s))
	# What has been done there stands, however it was done. The host's copy would put the old part back.
	GameState.deed.connect(func(_what: String, s: SignalSite, _info: Variant) -> void: touch(s))


func now() -> float:
	return Dice.msec() / 1000.0


## Goodbyes are waited for with the game standing still, so they go by the wall.
func _real() -> float:
	return Time.get_ticks_msec() / 1000.0


func me() -> int:
	return multiplayer.get_unique_id() if on else 1


func ready_() -> bool:
	return on and is_instance_valid(game) and game.started


# ---------------------------------------------------------------- opening, finding and joining

static func home_only(address: String) -> bool:
	# An IPv4 address may come wrapped in an IPv6 one.
	var a := address.trim_prefix("::ffff:").trim_prefix("::FFFF:")
	if a in ["127.0.0.1", "::1", "0:0:0:0:0:0:0:1", "localhost"]:
		return true
	# A name could lead anywhere, however it begins.
	if not a.get_slice("%", 0).is_valid_ip_address():
		return false
	if a.begins_with("fe80") or a.begins_with("FE80") or a.begins_with("fd") or a.begins_with("FD"):
		return true
	var p := a.split(".")
	if p.size() != 4 or not p[0].is_valid_int() or not p[1].is_valid_int():
		return false
	var x := int(p[0])
	var y := int(p[1])
	return x == 10 or x == 127 or x == 192 and y == 168 or x == 172 and y >= 16 and y < 32 or x == 169 and y == 254


## This computer's own address on the network, to read out to somebody who has to type it.
static func here() -> String:
	var best := ""
	for a: String in IP.get_local_addresses():
		if a.count(".") == 3 and home_only(a) and not a.begins_with("127.") and not a.begins_with("169."):
			if best == "" or a.begins_with("192.168.") and not best.begins_with("192.168."):
				best = a
	return best


func open(port := PORT) -> bool:
	leave()
	_see_off(0.3)
	var p := ENetMultiplayerPeer.new()
	if p.create_server(port, MOST - 1, 4) != OK:
		trouble = "Couldn't open the network port. Another copy of the game may be using it."
		changed.emit()
		return false
	multiplayer.multiplayer_peer = p
	on = true
	host = true
	joined = true
	who = {1: {"name": name_, "trade": ""}}
	_order = 0
	Saves.ours = _host_saves
	if game and game.started:
		_takes_up(1, game.trade, game.work.practice)
	_door = PacketPeerUDP.new()
	if _door.bind(ASK) != OK:
		_door = null
	changed.emit()
	return true


func join(address: String, port := PORT) -> bool:
	leave()
	address = address.strip_edges()
	if not home_only(address):
		trouble = "That isn't a local network address. It should look like 192.168.1.20."
		changed.emit()
		return false
	var p := ENetMultiplayerPeer.new()
	if p.create_client(address, port, 4) != OK:
		trouble = "That address didn't work. Check it and try again."
		changed.emit()
		return false
	multiplayer.multiplayer_peer = p
	on = true
	changed.emit()
	return true


func leave(why := "") -> void:
	var was_in := on and not host and joined
	trouble = why
	if on:
		if host:
			till.write()
		_part()
	on = false
	host = false
	joined = false
	who.clear()
	doing.clear()
	_no_mates()
	talk.open(false)
	talk.on = false
	for d: Dictionary in [_mine, _lent, _loading, _trucks, _sent, _utility, _late, _parts, _t, _out]:
		d.clear()
	rates.clear()
	till = Till.new()
	_books = {}
	_got_round = -1
	_radio_held.clear()
	if _door:
		_door.close()
		_door = null
	_let_go()
	led = 0
	followers = []
	if is_instance_valid(game):
		game.main.foci.keep([])
	Saves.away = null
	Saves.ours = Callable()
	works.left(was_in)
	changed.emit()
	if was_in and is_instance_valid(game):
		if why != "":
			said.emit("", why, "warn")
		get_tree().paused = false
		get_tree().reload_current_scene.call_deferred()


## Says goodbye. The last of what was sent and the goodbye itself are sent again until the others have them, which takes a
## moment: closing at once sends one goodbye, and when that is lost the others wait half a minute for somebody who has
## gone.
func _part(m := multiplayer) -> void:
	var p := m.multiplayer_peer as ENetMultiplayerPeer
	var ids := m.get_peers()
	m.multiplayer_peer = OfflineMultiplayerPeer.new()
	if p == null:
		return
	if p.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED:
		p.close()
		return
	for id in ids:
		var q := p.get_peer(id)
		if q and q.get_state() == ENetPacketPeer.STATE_CONNECTED:
			q.peer_disconnect_later()
	_going.append([p, _real() + 3.0])


## Goes on with the goodbyes, for so many seconds at most before it returns: none of them, while the game runs.
func _see_off(wait := 0.0) -> void:
	var end := _real() + wait
	while not _going.is_empty():
		for q: Array in _going.duplicate():
			var p: ENetMultiplayerPeer = q[0]
			p.poll()
			while p.get_available_packet_count() > 0:
				p.get_packet()
			if p.get_connection_status() == MultiplayerPeer.CONNECTION_DISCONNECTED or _real() > q[1] or p.host.get_peers().all(func(x: ENetPacketPeer) -> bool: return x.get_state() == ENetPacketPeer.STATE_DISCONNECTED):
				p.close()
				_going.erase(q)
		if _real() >= end:
			break
		OS.delay_msec(5)
	if wait > 0.0:
		for q: Array in _going:
			q[0].close()
		_going.clear()


## The game is closed while others are here.
func _exit_tree() -> void:
	if on:
		if host:
			till.write()
			Saves.finish()
		_part()
	_see_off(0.4)


func _no_mates() -> void:
	for m: Variant in mates.values():
		if is_instance_valid(m):
			m.queue_free()
	mates.clear()


## Asks the whole network who is there.
func look() -> void:
	if _finder == null:
		_finder = PacketPeerUDP.new()
		_finder.set_broadcast_enabled(true)
		_finder.bind(0)
	list = list.duplicate()
	for a: String in list.keys():
		if now() - list[a].heard > 5.0:
			list.erase(a)
			found.emit()
	var ask := "ITS who is there".to_utf8_buffer()
	var to := ["255.255.255.255", "127.0.0.1"]
	for a: String in IP.get_local_addresses():
		if a.count(".") == 3 and home_only(a) and not a.begins_with("127."):
			to.append(a.get_slice(".", 0) + "." + a.get_slice(".", 1) + "." + a.get_slice(".", 2) + ".255")
	for a: String in to:
		_finder.set_dest_address(a, ASK)
		_finder.put_packet(ask)


func stop_looking() -> void:
	if _finder:
		_finder.close()
		_finder = null


func _answers() -> void:
	if _door:
		while _door.get_available_packet_count() > 0:
			var b := _door.get_packet()
			var from := _door.get_packet_ip()
			if b.get_string_from_utf8() == "ITS who is there" and home_only(from):
				_door.set_dest_address(from, _door.get_packet_port())
				_door.put_packet(JSON.stringify({"its": 1, "name": name_, "people": who.size(), "most": MOST, "version": _version(), "map": _map_name()}).to_utf8_buffer())
	if _finder:
		while _finder.get_available_packet_count() > 0:
			var d: Variant = JSON.parse_string(_finder.get_packet().get_string_from_utf8())
			var from := _finder.get_packet_ip()
			if d is Dictionary and d.has("its") and home_only(from):
				var mine := from in IP.get_local_addresses() and from != "127.0.0.1"
				var at := "127.0.0.1" if mine else from
				list[at] = {"name": str(d.get("name", "")).left(24), "people": int(d.people) if Fit.num(d.get("people")) else 1, "version": str(d.get("version", "")).left(24), "map": str(d.get("map", "")).left(40), "heard": now()}
				found.emit()


func _version() -> String:
	return str(ProjectSettings.get_setting("application/config/version"))


func _map_name() -> String:
	return game.main.map.name if is_instance_valid(game) else ""


## The same city, stone for stone: numbers that differ when a map was built from other data.
func _map_mark() -> String:
	return "%s %d %d %d" % [game.main.map.id, game.signals.sites.size(), game.main.traffic.net.lanes.size(), game.main.premises.places.size()]


func _came(id: int) -> void:
	if host:
		var p := (multiplayer.multiplayer_peer as ENetMultiplayerPeer).get_peer(id)
		if not home_only(p.get_remote_address()):
			multiplayer.multiplayer_peer.disconnect_peer(id)
			return
		_patient(id)
		_tell(id, "loading", _loads)


## A computer that builds a street can stand still longer than the five seconds after which the network takes it for one
## that has gone. It says so before, and is waited for. Whoever goes silent in the middle of the game is gone as soon as ever.
func _patient(id: int) -> void:
	var net := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	var p := net.get_peer(id) if net and id in multiplayer.get_peers() else null
	if p:
		var more: bool = _loads or _loading.get(id, true)
		p.set_timeout(32, 30000 if more else 5000, 45000 if more else 30000)


## Tells those I am connected to when I begin to build something, and when it stands.
func _say_loading() -> void:
	var now_ := not ready_() or game._moving
	if not joined or now_ == _loads and _t.has("loads"):
		return
	_loads = now_
	_t.loads = 0.0
	_tell(0 if host else 1, "loading", _loads)
	for id: int in (who.keys() if host else [1]):
		if id != me():
			_patient(id)


func _in() -> void:
	_patient(1)
	_tell(1, "hello", {"version": _version(), "map": _map_mark(), "city": _map_name(), "maps": Maps.all().map(func(m: Dictionary) -> String: return m.id), "name": name_, "trade": ""})


func _went(id: int) -> void:
	if who.has(id):
		said.emit("", "%s left." % who[id].name, "info")
	if host and who.has(id):
		till.write()             # what they kept is safe
	_give_back(id)
	who.erase(id)
	doing.erase(id)
	_loading.erase(id)
	_trucks.erase(id)
	_radio_held.erase(id)
	rates.forget(id)
	_out.erase(id)
	if mates.has(id):
		if is_instance_valid(mates[id]):
			mates[id].queue_free()
		mates.erase(id)
	works.went(id)
	if host:
		_tell(0, "who", who)
	changed.emit()


## They were on a call off my list, and have left it.
func _give_back(id: int) -> void:
	var j: Dictionary = _lent.get(id, {})
	_lent.erase(id)
	if not j.is_empty() and ready_() and not helps():
		game.keeper.back_on_list(j)


func turn_out(id: int, why := "The host removed you from the company.") -> void:
	if host and id != 1:
		_out[id] = true
		_tell(id, "no", why)
		get_tree().create_timer(0.5).timeout.connect(func() -> void:
			if on and host and id in multiplayer.get_peers():
				multiplayer.multiplayer_peer.disconnect_peer(id))


# ---------------------------------------------------------------- sending

func _tell(to: int, kind: String, data: Variant) -> void:
	if not on or to == me():
		return
	if to == 0:
		if _out.is_empty():
			_got.rpc(kind, data)
		for id in _others():
			_got.rpc_id(id, kind, data)
	elif to in multiplayer.get_peers() and (kind == "no" or not _out.has(to)):
		_got.rpc_id(to, kind, data)


func _toss(to: int, kind: String, data: Variant) -> void:
	if to == 0:
		if _out.is_empty():
			_quick.rpc(kind, data)
		for id in _others():
			_quick.rpc_id(id, kind, data)
	elif to in multiplayer.get_peers() and not _out.has(to):
		_quick.rpc_id(to, kind, data)


## Everybody but those who are being put out, while there are any: a connection that is closing takes nothing more.
func _others() -> Array:
	return [] if _out.is_empty() else Array(multiplayer.get_peers()).filter(func(id: int) -> bool: return not _out.has(id))


@rpc("any_peer", "call_remote", "reliable", 1)
func _got(kind: String, data: Variant) -> void:
	_take(multiplayer.get_remote_sender_id(), kind, data)


@rpc("any_peer", "call_remote", "unreliable_ordered", 2)
func _quick(kind: String, data: Variant) -> void:
	_take(multiplayer.get_remote_sender_id(), kind, data)


@rpc("any_peer", "call_remote", "unreliable_ordered", 3)
func _voice(near: bool, b: PackedByteArray) -> void:
	_hear(multiplayer.get_remote_sender_id(), near, b)


func _take(from: int, kind: String, data: Variant) -> void:
	if not is_instance_valid(game) or not on or not _may(from, kind):
		return
	# A stranger may say hello and nothing else.
	if host and not who.has(from) and kind != "hello":
		return
	if not Wire.sane(kind, data):
		_refuse(kind)
		return
	match kind:
		"hello": _hello(from, data)
		"no":
			if from == 1:
				leave(str(data))
		"welcome":
			if from == 1:
				_welcome(data)
		"who":
			if from == 1:
				who = data
				changed.emit()
		"trade":
			var t: String = data if data is String else data[0]
			# The name goes into that of a file: only trades that there are.
			if who.has(from) and (t in ["", "signal"] or game.crews.has(t)):
				if t != who[from].trade:
					_give_back(from)
				_takes_up(from, t, data is Array and data[1])
				works.again(from)
				if host:
					_tell(0, "who", who)
				changed.emit()
		"pose": _pose(from, data)
		"loading":
			if host or from == 1:
				_loading[from] = data
				_patient(from)
		"doing":
			doing[from] = data
			if data[0] == "":
				_lent.erase(from)    # finished, or given up
			changed.emit()
		"chat": said.emit(_name(from), str(data).left(240), "chat")
		"clock":
			if from == 1:
				_clock(data)
		"cars":
			if from == led:
				_see_cars(data)
		"folk":
			if from == led:
				_see_folk(data)
		"riders":
			if from == led:
				game.main.traffic.riders.hear(data)
		"wrecks":
			if from == led:
				_see_wrecks(data)
		"train":
			if from == led and int(data[0]) >= 0 and int(data[0]) < game.main.railway.crossings.size() and game.main.railway.trains.size() < 12:
				game.main.railway.send(int(data[0]), data[1], data[2], int(data[3]), int(data[4]))
		"cross":
			var q: Crossings = game.main.crossings
			if data[0] >= 0 and data[0] < q.list.size() and q.list[data[0]].beacon:
				if from == led:
					q.begin(q.list[data[0]], minf(data[1], q.list[data[0]].d.lasts), data[2])
				elif led == 0 and from in followers:
					var w := q.list[data[0]]
					q.press(w, w.ends[data[2]].at if data[2] >= 0 and data[2] < w.ends.size() else Vector3.INF)
		"site": _see_site(data)
		"place": _see_place(data)
		"books": _see_books(from, data)
		"add":
			if data[0] == game.trade and _keeper(game.trade) == me() and who[from].trade == game.trade and not game.work.practice:
				var add := earned.take(data[1], data[2])
				for f: String in add:
					_holder(f).set(f, _holder(f).get(f) + add[f])
		"took":
			if who.has(from) and who[from].trade == game.trade:
				game.dispatch.link.taken(data)
			for j: Dictionary in game.work.open.duplicate() if who.has(from) and who[from].trade == game.trade else []:
				if j.get("uid", 0) == data:
					game.work.open.erase(j)
					# They say what they are on before they say this. A call that only fell off their list is not on that.
					if doing.get(from, [""])[0] == j.title:
						_lent[from] = j
					game.work.changed.emit()
		"save":
			_see_save(from, data[0], data[1])
		"task": game.sent_task(_name(from), data)
		"desk": game.dispatch.link.heard(from, data)
		"tow": game.tow_service.heard(from, data)
		"ems": game.medic.calls.heard(from, data)
		"crash": game.wreck.heard(from, data)
		"air":
			if from == led:
				game.air.heard(data)
			elif led == 0 and from in followers:
				game.air.told_by(from, data)
		_: works.take(from, kind, data)


## Whether somebody may send one more of these. Whoever will not stop is put out by the host.
func _may(from: int, kind: String) -> bool:
	if _out.has(from):
		return false
	if rates.take(from, kind, now()):
		return true
	if host and rates.far(from):
		if who.has(from):
			said.emit("", "%s was disconnected. Their game was sending far too much." % _name(from), "warn")
		turn_out(from, "You were disconnected because your game was sending too much. You can join again.")
	return false


func _refuse(what: String) -> void:
	refused += 1
	turned_away.append("%s: %s" % [what, Fit.why])
	if turned_away.size() > 8:
		turned_away.pop_front()


func _name(id: int) -> String:
	return str(who.get(id, {"name": "Somebody"}).name)


## Why somebody on another map cannot come in, for them to read.
func _other_map(d: Dictionary) -> String:
	var id: String = game.main.map.id
	var apart := MapPacks.known().any(func(m: Dictionary) -> bool: return m.id == id)
	if str(d.map).get_slice(" ", 0) == id and apart:
		return "You're both in %s, but your copies of it are different. Both of you need the same download of it. Whoever has the older one can add the newer file in the main menu, and then you can join again." % _map_name()
	if str(d.map).get_slice(" ", 0) == id:
		return "You're both in %s, but your copies of it are different. Get the same version of the game, and try again." % _map_name()
	var there := str(d.get("city", "")).strip_edges().left(40)
	var are := "The host is playing in %s, and you're in %s." % [_map_name(), there if there != "" else "another city"]
	var theirs: Variant = d.get("maps")
	if theirs is Array and id in theirs:
		return "%s Choose %s in the main menu, then join again." % [are, _map_name()]
	if apart:
		return "%s You don't have %s yet: it's a separate download. The main menu shows where to get it and how to add it. Then choose it there, and join again." % [are, _map_name()]
	return "%s Choose %s in the main menu, then join again. If it isn't on your list, you don't have that map yet." % [are, _map_name()]


func _hello(from: int, d: Dictionary) -> void:
	# Once is enough: every welcome reads and sends all the careers.
	if not host or who.has(from):
		return
	if d.version != _version():
		_tell(from, "no", "The host is on version %s and you have %s. You both need the same one." % [_version(), d.version])
		return
	if d.map != _map_mark():
		_tell(from, "no", _other_map(d))
		return
	var n := str(d.name).strip_edges().left(20)
	var taken := who.values().map(func(w: Dictionary) -> String: return w.name)
	var k := 2
	var plain := n if n != "" else "Technician"
	n = plain
	while n in taken:
		n = "%s %d" % [plain, k]
		k += 1
	who[from] = {"name": n, "trade": ""}
	var saves := {}
	till.write()
	Saves.finish()
	for f: String in Array(DirAccess.get_files_at(Saves.folder)) + _kept.keys():
		# What was cut short while it was written is known by its other copies.
		f = f.trim_suffix(".old").trim_suffix(".new")
		if Wire.is_save(f) and not saves.has(f):
			var text := kept(f)
			if text != "":
				saves[f] = text
	var sites := {}
	for id: Variant in _dirty:
		sites[id] = Share.site(_site(id))
	_tell(from, "welcome", {"who": who, "saves": saves, "sites": _pack(sites), "places": _pack(_places_now()), "clock": _clock_now(), "facts": works.snapshot()})
	_tell(0, "who", who)
	said.emit("", "%s joined." % n, "good")
	changed.emit()


## The buildings that stand here and those that did, for somebody who comes: what was done in them before is known to
## nobody else.
func _places_now() -> Dictionary:
	var out := _late.duplicate()
	for p in game.main.premises.places:
		if p.ready:
			out[p.id] = Share.building(p)
		elif not p.kept.is_empty() and not out.has(p.id):
			out[p.id] = Share.taken_down(p)
	return out


func _welcome(d: Dictionary) -> void:
	joined = true
	who = d.who
	name_ = who[me()].name if who.has(me()) else name_
	Saves.away = {}
	for f: Variant in d.saves:
		if f is String and Wire.is_save(f) and d.saves[f] is String and Fit.career(f, d.saves[f]):
			Saves.away[f] = d.saves[f]
	Saves.sent = func(f: String, text: String) -> void:
		if _keeper(game.trade) == me():
			# A new career is written before anybody has heard that I am in the trade, and the host takes it from no one else.
			if who.has(me()) and who[me()].trade != game.trade:
				_say_trade()
			_tell(1, "save", [f, text])
		else:
			_say_books()
	var sites: Variant = _unpack(d.sites, 1 << 25)
	if sites is Dictionary:
		for id: Variant in sites:
			if id is int:
				_see_site([id, sites[id], null])
	var places: Variant = _unpack(d.places, 1 << 25) if d.has("places") else null
	if places is Dictionary:
		for id: Variant in places:
			if id is String:
				_see_place([id, places[id]])
	_clock(d.clock)
	works.welcome(d.get("facts"))
	changed.emit()


static func _pack(v: Variant) -> PackedByteArray:
	var raw := var_to_bytes(v)
	var b := PackedByteArray()
	b.resize(4)
	b.encode_u32(0, raw.size())
	b.append_array(raw.compress(FileAccess.COMPRESSION_DEFLATE))
	return b


## What was packed, or nothing when it is no more than rubbish or would come to more than `most` bytes.
## How long it is stands before it: decompress_dynamic, which needs no length, never returns when there is a single byte
## too many at the end.
static func _unpack(b: PackedByteArray, most := 1 << 20) -> Variant:
	if b.size() < 5 or b.decode_u32(0) > most:
		return null
	var raw := b.slice(4).decompress(b.decode_u32(0), FileAccess.COMPRESSION_DEFLATE)
	return bytes_to_var(raw) if not raw.is_empty() else null


# ---------------------------------------------------------------- every frame

func _every(what: String, secs: float) -> bool:
	if now() < _t.get(what, 0.0):
		return false
	_t[what] = now() + secs
	return true


func _process(delta: float) -> void:
	_answers()
	_radio_feed(delta)
	if on:
		_say_loading()
	if not _going.is_empty():
		_see_off()
	if not ready_():
		# Alone, too: whoever joins later has to be told what was done here.
		if is_instance_valid(game) and game.started:
			_authored()
		return
	if host:
		till.write(now())
	if (Input.is_action_just_pressed("talk") or Input.is_action_just_pressed("talk_radio")) and not game.typing():
		talk.open(GameState.voice > 0 and not GameState.automated)
		_t.mic = now() + 20.0
	talk.on = (Input.is_action_pressed("talk") or Input.is_action_pressed("talk_radio")) and not game.typing()
	if talk.on:
		_t.mic = now() + 20.0
	elif now() > _t.get("mic", 0.0):
		talk.open(false)
	_leaders()
	if _every("pose", 1.0 / 15.0):
		_say_pose()
	if _every("doing", 1.0):
		_say_doing()
		_say_books()
	if host and _every("clock", 1.0):
		_toss(0, "clock", _clock_now())
	if host and _every("power", 2.0):
		for s in game.signals.sites:
			if _utility.get(s.id, true) != s.cab.utility:
				_utility[s.id] = s.cab.utility
				touch(s)
	_authored()
	_streets()
	_buildings()
	works.tick(delta)


## Who runs the streets where: the first in line of those near each other.
func _leaders() -> void:
	if not _every("lead", 0.5):
		return
	var at := {me(): game.where()}
	for id: int in mates:
		at[id] = mates[id].place()
	var of := _lines(at)
	var ids := of.keys()
	var was := followers
	followers = ids.filter(func(id: int) -> bool: return of[id] == me())
	game.main.foci.keep(followers)
	for id: int in followers:
		if id not in was:
			for t: Dictionary in game.main.railway.trains:
				_train_to(id, t)
	if of[me()] != led:
		_let_go()
		led = of[me()]
		_cars_at = now()
		if led:
			var needed := game.fire.address()
			game.seen.clear()
			game.crashes.clear()
			game.main.railway.clear()
			game.fire.clear()
			game.main.dress.turnout.drop()
			if needed != Vector3.INF:
				game.fire.to_address(needed)
	if led and now() - _cars_at > 3.0:
		# Nothing comes from them: the streets are ours until something does.
		_let_go()
	game.main.traffic.led = led != 0
	game.main.crossings.led = led != 0
	var peds: Pedestrians = game.peds
	if led and not peds.list.is_empty():
		peds.clear()
	peds.set_process(led == 0)
	game.crashes.set_process(led == 0)


## These trades stop cars, direct them or drive among them on their own computer, as far as nobody else is near.
const APART := ["police", "medic", "bus"]

## Who runs the streets for each, or 0, from where everybody is. The host does it for everybody, however far off, but
## for the trades above: those only when somebody is near. Whoever is led already stays led a little
## farther than it takes to begin with. Both sides hold to that, or the one who leads stops sending while the
## other still waits, and the traffic there stands still.
func _lines(at: Dictionary) -> Dictionary:
	var ids := at.keys()
	ids.sort()
	var of := {}
	for id: int in ids:
		of[id] = 0
		for q: int in ids:
			if q >= id:
				break
			if q == 1 and who.get(q, {}).get("trade", "") != "" and who.get(id, {}).get("trade", "") not in [""] + APART:
				of[id] = q
				break
			var held := id == me() and led == q or q == me() and id in followers
			if of[q] == 0 and at[q].distance_to(at[id]) < (FAR if held else NEAR):
				of[id] = q
				break
	return of


func _let_go() -> void:
	if led and is_instance_valid(game):
		game.main.traffic.led = false
		game.main.crossings.led = false
		game.main.traffic.settle_in()
		game.peds.set_process(true)
		game.crashes.set_process(true)
		game.main.dress.turnout.follow([])
	led = 0
	_cars.clear()
	for h: Variant in _walkers.values():
		if is_instance_valid(h[0]):
			h[0].queue_free()
	_walkers.clear()
	for h: Variant in _hulks.values():
		if is_instance_valid(h):
			h.queue_free()
	_hulks.clear()


# ---------------------------------------------------------------- the others

func _say_pose() -> void:
	var p := game.player
	var t := game.truck
	_toss(0, "pose", [p.global_position, p.rotation.y, p.cam.rotation.x, p.low, p.truck != null, t.global_transform, t.shown() if not t.whole else "parts", t.steer, not p.perch.is_empty(), game.bikes.pose(), game.main.metro.seat_of(), p.power.told() if p.power else []])


func _pose(from: int, d: Array) -> void:
	if not who.has(from):
		return
	_trucks[from] = [d[5], str(d[6]), d[4]]
	if not game.started:
		return
	if not mates.has(from) or not is_instance_valid(mates[from]):
		var m := Mate.new()
		m.game = game
		m.id = from
		m.name_ = _name(from)
		m.trade = who[from].trade
		game.add_child(m)
		mates[from] = m
	mates[from].pose(d)


## Whether a truck that is put there, facing `dir`, would stand in that of somebody else, or in its way.
func taken(at: Vector3, dir: Vector3) -> bool:
	return _trucks.values().any(func(t: Array) -> bool: return Mate.wants_room(t[0], t[1], t[2], at, dir))


func _say_doing() -> void:
	# A lesson can begin in the middle of a career: the books are somebody else's then.
	if who.has(me()) and bool(who[me()].get("practice", false)) != game.work.practice:
		_say_trade()
	var j: Dictionary = game.work.active
	var d := [j.title, game.spot(j).name] if not j.is_empty() else ["", ""]
	if _sent.get("doing") != d or _every("doing2", 8.0):
		_sent.doing = d
		_tell(0, "doing", d)


func began() -> void:
	_lent.clear()
	if on:
		_say_trade()
		_books = {}
		earned.start()
		_day = game.desk.day() if game.trade != "dispatch" or game.desk.has_method("day") else -1
		changed.emit()


func _say_trade() -> void:
	if who.has(me()):
		_takes_up(me(), game.trade, game.work.practice)
	_tell(0, "trade", [game.trade, game.work.practice])
	if host:
		_tell(0, "who", who)


func say(text: String) -> void:
	text = text.strip_edges().left(240)
	if text == "":
		return
	_tell(0, "chat", text)
	said.emit(name_, text, "chat")


# ---------------------------------------------------------------- the clock, the weather and the days

func _clock_now() -> Array:
	var days: float = game.desk.now if game.started and not game.work.practice else -1.0
	return [game.signals.clock, days, game.main.sky.weather, GameState.outages, game.winter.wire(), game.main.sky.drizzle, game.main.sky.fog, game.main.sky.fog_stays]


func _clock(d: Array) -> void:
	game.main.sky.weather = int(d[2])
	if d.size() > 4:
		game.winter.hear(d[4])
	if d.size() > 5:
		game.main.sky.drizzle = d[5]
	if d.size() > 7:
		game.main.sky.fog = d[6]
		game.main.sky.fog_stays = d[7]
	if GameState.outages != d[3]:
		GameState.outages = d[3]
		game.storms.dark()
	var s := game.signals
	if absf(s.clock - float(d[0])) > 1.5:
		s.clock = d[0]
		for x in s.awake:
			if led == 0:
				x.ctl.clock = s.clock
	if not game.started or float(d[1]) < 0.0 or game.work.practice:
		return
	var day := int(float(d[1]) / 1440.0)
	if _day >= 0 and day > _day and fposmod(d[1], 1440.0) < 600.0:
		_day = day
		game.desk.now = d[1]
		said.emit("", "The night went by. It's %s morning." % Career.DAYS[day % 7], "info")
		game.new_day_with_all()
	_day = day
	if absf(game.desk.now - float(d[1])) > 0.05:
		game.desk.now = d[1]


# ---------------------------------------------------------------- signals and buildings

## I have changed something at this signal: for a moment I am right about it, and everybody is told.
func touch(s: SignalSite) -> void:
	if s == null or s.id < 0:
		return
	# Kept while alone as well: whoever joins later has to be told.
	_dirty[s.id] = true
	if on:
		_mine[s.id] = now() + 1.6


func _site(id: Variant) -> SignalSite:
	for s in game.signals.sites:
		if s.id == id:
			return s
	return null


## Hands on something: the signal or the building it belongs to is mine for a moment.
func _authored() -> void:
	var p := game.player
	var hands := Input.is_action_just_pressed("use") or Input.is_action_pressed("work") or game.windows.open_ in ["panel", "detector", "paper", "tablet"] or p.close_up != null and (Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or Input.is_anything_pressed()) or p.pushed
	p.pushed = false
	if not hands:
		return
	var at := p.global_position
	for s in game.signals.awake:
		var c := Vector3(s.d.cabinet.p[0], at.y, s.d.cabinet.p[2])
		if c.distance_to(at) < 4.5 or s.at.distance_to(at) < 32.0 and p.target != null:
			touch(s)
			break
	for q in game.main.premises.places:
		if on and q.ready and q.gap(at) < 2.0:
			_mine[q.id] = now() + 2.0


func _streets() -> void:
	if _every("mine", 0.25):
		for id: Variant in _mine.keys():
			if _mine[id] < now():
				_mine.erase(id)
			var s := _site(id) if id is int else null
			if s:
				_say_site(0, s)
	if followers.is_empty():
		return
	for id: int in followers:
		if mates.has(id):
			game.main.foci.put(id, mates[id].place(), mates[id].facing())
	if _every("cars", 0.1):
		_round = (_round + 1) % 60000
		for id: int in followers:
			if mates.has(id):
				for b: PackedByteArray in _cars_now(mates[id].place()):
					_toss(id, "cars", b)
	if _every("folk", 0.2):
		var l := []
		for w in game.peds.list:
			l.append([w.node.get_instance_id(), w.seed_, w.node.position, w.node.rotation.y, w.node.umbrella])
		var r := []
		for e in game.crashes.events:
			for w: Variant in e.wrecks:
				if is_instance_valid(w):
					r.append([w.get_instance_id(), w.kind, w.length, w.paint, w.global_transform])
		for id: int in followers:
			if not mates.has(id):
				continue
			var at: Vector3 = mates[id].place()
			_toss(id, "folk", l.filter(func(w: Array) -> bool: return w[2].distance_to(at) < 300.0))
			_toss(id, "riders", game.main.traffic.riders.say(at, 300.0))
			if not r.is_empty() or _sent.get("wrecks", 0) > 0:
				_toss(id, "wrecks", r.filter(func(w: Array) -> bool: return w[4].origin.distance_to(at) < 500.0))
		_sent.wrecks = r.size()
	if _every("near", 0.3):
		_sent.round = int(_sent.get("round", 0)) + 1
		for id: int in followers:
			if not mates.has(id):
				continue
			var at: Vector3 = mates[id].place()
			var l := game.signals.awake.filter(func(s: SignalSite) -> bool: return s.at.distance_to(at) < 260.0 and s.catch_up <= 0)
			l.sort_custom(func(a: SignalSite, b: SignalSite) -> bool: return a.at.distance_squared_to(at) < b.at.distance_squared_to(at))
			if not l.is_empty():
				_say_site(id, l[0])
				if l.size() > 1:
					_say_site(id, l[1 + int(_sent.round) % (l.size() - 1)])


func _say_site(to: int, s: SignalSite) -> void:
	var doors: Variant = null
	if game.signals.cabs.has(s.id):
		var c: Cabinet3D = game.signals.cabs[s.id]
		doors = [c.open, c.police_open]
	_tell(to, "site", [s.id, _pack(Share.site(s)), doors])


func _see_site(d: Array) -> void:
	if _mine.has(d[0]):
		return
	var s := _site(d[0])
	if s == null:
		return
	var st: Variant = _unpack(d[1]) if d[1] is PackedByteArray else d[1]
	Fit.why = ""
	if not Fit.site(s, st):
		_refuse("site")
		return
	_applying = Engine.get_process_frames()
	s.visited = true
	_dirty[s.id] = true
	var other := Share.into_site(s, st)
	if other:
		GameState.remake.emit(s)
	if game.signals.cabs.has(s.id):
		game.signals.cabs[s.id].follow(d[2])
	_applying = -1


func _buildings() -> void:
	if not _every("places", 0.4):
		return
	for p in game.main.premises.places:
		if not p.ready:
			continue
		if _late.has(p.id):
			if Fit.building(p, _late[p.id]):
				Share.into_building(p, _late[p.id])
			_late.erase(p.id)
		var mine: bool = _mine.has(p.id)
		if mine and _mine[p.id] < now():
			_mine.erase(p.id)
		if not mine and p.gap(game.player.global_position) > 130.0:
			continue
		# The first in line of those near it keeps it, when nobody has a hand on it.
		if not mine and mates.keys().any(func(id: int) -> bool: return id < me() and p.gap(mates[id].place()) < 130.0):
			continue
		var st := Share.building(p)
		var h := hash(st)
		if _sent.get(p.id) != h or _every("again " + p.id, 6.0):
			_sent[p.id] = h
			_tell(0, "place", [p.id, _pack(st)])


func _see_place(d: Array) -> void:
	if _mine.has(d[0]):
		return
	var p: Premises.Place = game.main.premises.find(d[0])
	if p == null:
		return
	var st: Variant = _unpack(d[1]) if d[1] is PackedByteArray else d[1]
	Fit.why = ""
	if not Fit.building(p if p.ready else null, st):
		_refuse("place")
		return
	if not p.ready:
		_late[p.id] = st
		return
	Share.into_building(p, st)
	_sent[p.id] = hash(st)


# ---------------------------------------------------------------- the traffic of whoever leads

## In parts small enough for one packet each: which round, which part of how many, then the cars.
func _cars_now(at: Vector3) -> Array:
	var out := []
	var all: Array = game.main.traffic.cars.filter(func(c: Traffic.Car) -> bool: return c.pos.distance_squared_to(at) < 250000.0)
	var parts := maxi(1, ceili(all.size() / 30.0))
	for i in parts:
		var b := StreamPeerBuffer.new()
		b.put_u16(_round)
		b.put_u8(i)
		b.put_u8(parts)
		_put_cars(b, all.slice(i * 30, i * 30 + 30))
		out.append(b.data_array)
	return out


func _put_cars(b: StreamPeerBuffer, l: Array) -> void:
	var kinds := Traffic.MIX.map(func(k: Array) -> String: return k[0])
	b.put_u16(l.size())
	for c: Traffic.Car in l:
		b.put_u32(c.uid)
		b.put_u8(kinds.find(c.kind))
		b.put_u32(c.paint.to_rgba32())
		b.put_float(c.pos.x)
		b.put_float(c.pos.y)
		b.put_float(c.pos.z)
		b.put_float(atan2(c.dir.x, c.dir.z))
		b.put_half(c.dir.y)
		b.put_half(c.v)
		b.put_half(c.acc)
		b.put_half(c.length)
		b.put_16(c.lane)
		b.put_half(c.s)
		var turn := ""
		if not c.link.is_empty():
			turn = c.link.mv
		b.put_u8((1 if not c.link.is_empty() else 0) | (2 if c.trouble > 0.0 else 0) | (4 if c.beacon else 0) | (8 if turn == "L" else 0) | (16 if turn == "R" else 0))
		b.put_16(c.want)


func _see_cars(data: PackedByteArray) -> void:
	if data.decode_u16(0) != _got_round:
		_got_round = data.decode_u16(0)
		_parts.clear()
	_parts[data[2]] = data
	if _parts.size() < data[3]:
		return
	_cars_at = now()
	var t: Traffic = game.main.traffic
	var kinds := Traffic.MIX.map(func(k: Array) -> String: return k[0])
	var here_ := {}
	t.empty_lanes()
	t.cars.clear()
	t.beacons.clear()
	for part: PackedByteArray in _parts.values():
		var b := StreamPeerBuffer.new()
		b.data_array = part
		b.seek(4)
		_get_cars(b, t, kinds, here_)
	_cars = here_
	t.shown()


func _get_cars(b: StreamPeerBuffer, t: Traffic, kinds: Array, here_: Dictionary) -> void:
	for i in mini(b.get_u16(), (b.get_size() - b.get_position()) / Wire.CAR):
		var id := b.get_u32()
		var kind: String = kinds[clampi(b.get_u8(), 0, kinds.size() - 1)]
		var c: Traffic.Car = _cars.get(id)
		var fresh := c == null
		if fresh:
			c = Traffic.Car.new()
			c.uid = id
			c.kind = kind
		here_[id] = c
		c.paint = Color.hex(b.get_u32())
		var at := Vector3(b.get_float(), b.get_float(), b.get_float())
		var a := b.get_float()
		var dir := Vector3(sin(a), 0, cos(a))
		dir.y = b.get_half()
		c.v = b.get_half()
		c.acc = b.get_half()
		c.length = b.get_half()
		c.lane = b.get_16()
		c.s = b.get_half()
		var f := b.get_u8()
		c.want = b.get_16()
		if not (at.is_finite() and dir.is_finite() and is_finite(c.v + c.acc + c.length + c.s)):
			here_.erase(id)
			continue
		if c.lane >= t.net.lanes.size():
			c.lane = -1
		if c.want >= t.net.lanes.size():
			c.want = -1
		c.trouble = 1.0 if f & 2 else 0.0
		c.beacon = f & 4 != 0
		c.link = {} if not f & 1 else {"mv": "L" if f & 8 else ("R" if f & 16 else "T"), "node": -1, "cars": []}
		c.old_pos = at if fresh or c.pos.distance_to(at) > 15.0 else c.pos
		c.old_dir = dir if fresh else c.dir
		c.pos = at
		c.dir = dir.normalized()
		t.cars.append(c)
		if c.link.is_empty() and c.lane >= 0:
			t._enter(t.lane(c.lane), c)
		if c.beacon:
			t.beacons.append(c)
			if kind == "engine" and game.fire.engine == null:
				game.fire.engine = c


func _see_folk(l: Array) -> void:
	var seen := {}
	for w: Array in l:
		seen[w[0]] = true
		if not _walkers.has(w[0]):
			var h := Human.make(int(w[1]))
			h.umbrella = w[4]
			h.position = w[2]
			game.add_child(h)
			_walkers[w[0]] = [h, w[2], w[3], 0.0]
		_walkers[w[0]][1] = w[2]
		_walkers[w[0]][2] = w[3]
	for id: Variant in _walkers.keys():
		if not seen.has(id):
			_walkers[id][0].queue_free()
			_walkers.erase(id)


func _see_wrecks(l: Array) -> void:
	var seen := {}
	for w: Array in l:
		seen[w[0]] = true
		if not _hulks.has(w[0]):
			var b := AnimatableBody3D.new()
			b.sync_to_physics = false
			b.collision_layer = 2
			b.collision_mask = 0
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_colors = true
			mm.use_custom_data = true
			mm.mesh = Vehicles.mesh(w[1])
			mm.instance_count = 1
			mm.set_instance_transform(0, Transform3D.IDENTITY)
			mm.set_instance_color(0, w[3])
			mm.set_instance_custom_data(0, Color(0, 0, 1, 1))
			var mi := MultiMeshInstance3D.new()
			mi.multimesh = mm
			b.add_child(mi)
			var cs := CollisionShape3D.new()
			var bx := BoxShape3D.new()
			bx.size = Vector3(1.9, 1.4, w[2])
			cs.shape = bx
			cs.position.y = 0.8
			b.add_child(cs)
			game.add_child(b)
			b.global_transform = w[4]
			_hulks[w[0]] = b
		_hulks[w[0]].global_transform = w[4]
	for id: Variant in _hulks.keys():
		if not seen.has(id):
			_hulks[id].queue_free()
			_hulks.erase(id)


func _physics_process(delta: float) -> void:
	if led == 0:
		return
	var k := 1.0 - exp(-delta * 7.0)
	for w: Array in _walkers.values():
		var h: Human = w[0]
		var was := h.position
		h.position = h.position.lerp(w[1], k)
		h.rotation.y = lerp_angle(h.rotation.y, w[2], k)
		w[3] = lerpf(w[3], Vector2(h.position.x - was.x, h.position.z - was.z).length() / delta, 0.12)
		h.walk(w[3] if w[3] > 0.15 else 0.0, delta)


## A train has been sent past, here: the others see the same one.
func train(t: Dictionary) -> void:
	for id: int in followers:
		_train_to(id, t)


func _train_to(id: int, t: Dictionary) -> void:
	var c: Array = t.call
	_tell(id, "train", [c[0], c[1], (game.main.railway.crossings[c[0]].s - t.s) * t.way / t.v, t.way, c[4]])


## The lights of a crossing in the middle of a block have begun to flash here, or a button has been pressed where somebody else
## runs the streets.
func crossing(id: int, seconds: float, which: int) -> void:
	if led:
		_tell(led, "cross", [id, seconds, which])
	for to: int in followers:
		_tell(to, "cross", [id, seconds, which])


## Where the others are who are on foot.
func on_foot() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for m: Mate in mates.values():
		if is_instance_valid(m) and not m.driving and not m.wheels.riding:
			out.append(m.global_position)
	return out


## What cars should keep clear of: the others and their trucks.
func obstacles(delta := 0.0) -> Array:
	var out := []
	for m: Mate in mates.values():
		if not m.driving and not m.wheels.riding:
			out.append([m.global_position, 0.5])
		if not m.driving:
			game.main.traffic.moved(m.id)
		# Asked while they drive too, or where they stood last would count for the next place.
		var waits: bool = m.driving and game.main.traffic.in_line(m.id, m.ride.global_position, -m.ride.global_basis.z.normalized() * m.half(), m.speed, delta)
		var stands: bool = not m.driving or (m.speed < 0.3 or game.main.traffic.pinned(m.id)) and not waits
		for z: float in Traffic.spread(m.half()):
			out.append([m.ride.global_transform * Vector3(0, 0, z), 1.25, stands])
	out.append_array(works.obstacles())
	return out


# ---------------------------------------------------------------- one company's books

## Somebody works in a trade from now on. The host numbers them, so that everybody agrees who was first.
## Somebody who only practices keeps no books, and comes last when they stop.
func _takes_up(id: int, trade: String, practice := false) -> void:
	if who[id].trade == trade and who[id].has("since") and bool(who[id].get("practice", false)) == practice:
		return
	who[id].trade = trade
	who[id].practice = practice
	who[id].erase("since")
	if host:
		_order += 1
		who[id].since = _order


## Who has been in a trade the longest, or 0 when nobody is in it. Not the lowest number: those are drawn at
## random, and somebody who comes in later must not take the calls and the money over from an older save.
func first(trade: String, books := false) -> int:
	var best := 0
	for id: int in who:
		if who[id].trade == trade and not (books and who[id].get("practice", false)) and (best == 0 or _before(id, best)):
			best = id
	return best


func _before(a: int, b: int) -> bool:
	var x := int(who[a].get("since", 1 << 40))
	var y := int(who[b].get("since", 1 << 40))
	return x < y if x != y else a < b


## Who keeps the calls and the money of a trade.
func _keeper(trade: String) -> int:
	var id := first(trade, true)
	return id if id != 0 else me()


## Somebody else keeps the call list of my trade.
func helps() -> bool:
	return ready_() and _keeper(game.trade) != me()


func _holder(f: String) -> Object:
	return game.desk if f == "standing" else game.work


static func _wrap(v: Variant) -> Variant:
	if typeof(v) == TYPE_OBJECT and not is_instance_valid(v):
		return null                  # a job may still hold a car or a model that has gone
	if v is SignalSite or v is Object and Roadside.of(v) != null:
		return ["@s", v.id]
	if v is Premises.Place:
		return ["@p", v.id]
	if v is Dictionary:
		var out := {}
		for k: Variant in v:
			out[k] = _wrap(v[k])
		return out
	if v is Array:
		var out := []
		for x: Variant in v:
			out.append(_wrap(x))
		return out
	return v


func _unwrap(v: Variant) -> Variant:
	if v is Array:
		if v.size() == 2 and v[0] is String and v[0] == "@s":
			if not v[1] is int:
				return null
			return Roadside.find(v[1]) if v[1] >= Beacon.FIRST else _site(v[1])
		if v.size() == 2 and v[0] is String and v[0] == "@p":
			return game.main.premises.find(v[1]) if v[1] is String else null
		return v.map(_unwrap)
	if v is Dictionary:
		var out := {}
		for k: Variant in v:
			out[k] = _unwrap(v[k])
		return out
	return v


func _say_books() -> void:
	if game.work.practice:
		return
	if not helps():
		if not _books.is_empty():
			# The keeper has gone, and it is me now: what I earned is in the numbers I have.
			_books = {}
			earned.start()
			game.keeper.take_over()
		var open := []
		for j: Dictionary in game.work.open:
			if j.has("desk"):
				continue        # dispatch gave it to me alone
			if not j.has("uid"):
				j.uid = Dice.city.randi()
			var w: Variant = _wrap(j)
			if Share.plain(w):
				open.append(w)
		var b := {"open": open, "standing": game.desk.standing, "taken": earned.taken}
		for f: String in FIELDS:
			b[f] = game.work.get(f)
		var h := hash(b)
		if _sent.get("books") != h or _every("books again", 5.0):
			_sent.books = h
			# The host has them whatever their own trade: theirs is the only computer that keeps them.
			if host:
				till.numbers(game.trade, b, now())
			elif who.get(1, {}).get("trade", "") != game.trade:
				_tell(1, "books", b)
			for id: int in who:
				if id != me() and who[id].trade == game.trade:
					_tell(id, "books", b)
		return
	if _books.is_empty():
		return
	var add := {}
	for f: String in FIELDS + ["standing"]:
		var d: float = float(_holder(f).get(f)) - float(_books[f])
		if absf(d) > 0.001:
			add[f] = int(d) if f in ["done_count", "stars_sum"] else d
			_books[f] = _holder(f).get(f)
	earned.earn(add)
	# Whoever kept the books may have gone, and have told nobody of the last of it. The next one may not know yet that
	# it is them, so it is said until it is in the books.
	var next: bool = _books.get("keeper", 0) != _keeper(game.trade)
	_books.keeper = _keeper(game.trade)
	if not add.is_empty() or (next or _every("add again", 2.0)) and not earned.owed().is_empty():
		_tell(_keeper(game.trade), "add", [game.trade, earned.mark, earned.mine])
	for id: int in _books.calls:
		if not game.work.open.any(func(j: Dictionary) -> bool: return j.get("uid", 0) == id):
			_tell(_keeper(game.trade), "took", id)
	_books.calls = _shared_calls()


## The calls on the list that everybody in the trade has. What dispatch gave to me alone is not one of them.
func _shared_calls() -> Array:
	return game.work.open.filter(func(j: Dictionary) -> bool: return j.has("uid") and not j.has("desk")).map(func(j: Dictionary) -> int: return j.uid)


func _see_books(from: int, b: Dictionary) -> void:
	if host and who.has(from) and who[from].trade != "" and from == _keeper(who[from].trade) and not who[from].get("practice", false):
		till.numbers(who[from].trade, b, now())
	if not game.started or from != _keeper(game.trade) or game.work.practice:
		return
	if not _books.is_empty():
		_say_books()
	# They may have been sent before my last has arrived there: that comes on top.
	earned.hear(b.get("taken", {}))
	var owed := earned.owed()
	for f: String in FIELDS + ["standing"]:
		_holder(f).set(f, b[f] + owed.get(f, 0))
	var had := {}
	for j: Dictionary in game.work.open:
		had[j.get("uid", 0)] = j
	var open: Array[Dictionary] = []
	var news: Array = []
	# What dispatch has given to me alone is in nobody else's list.
	for j: Dictionary in game.work.open:
		if j.has("desk"):
			open.append(j)
	for w: Dictionary in b.open:
		if had.has(w.uid):
			open.append(had[w.uid])
		elif game.work.active.get("uid", 0) != w.uid:
			var j: Dictionary = _unwrap(w)
			if not Fit.job(j, game.trade, game):
				_refuse("call %s" % w.get("kind", ""))
				continue
			open.append(j)
			news.append(j)
	var ring: bool = not _books.is_empty() and news.size() == 1
	game.work.open = open
	_books = {"calls": _shared_calls(), "keeper": from}
	for f: String in FIELDS + ["standing"]:
		_books[f] = _holder(f).get(f)
	if had.size() != open.size() or not news.is_empty():
		game.work.changed.emit()
	if ring:
		GameState.toast.emit("New call: %s at %s." % [news[0].title.to_lower(), game.spot(news[0]).name], "info")


# ---------------------------------------------------------------- the files, which only the host writes

## The best copy there is of it, or {}. One from a newer game is none of ours to read.
func kept_open(file: String) -> Dictionary:
	if _kept.has(file):
		return Saves.migrate(Saves._parse(_kept[file]))
	return Saves.open(Saves.HOME + file)


func kept(file: String) -> String:
	if _kept.has(file):
		return _kept[file]
	var d := kept_open(file)
	return JSON.stringify(d) if not d.is_empty() else ""


## Writes a career, on the host's computer, and tells the others: they may be about to take up that trade. A test writes
## nothing where a player's careers are.
func keep(file: String, text: String, written := false) -> void:
	if not Saves._disk():
		_kept[file] = text
	elif not written:
		var was := Saves.ours
		Saves.ours = Callable()
		Saves.write(Saves.HOME + file, text)
		Saves.ours = was
	for id: int in who:
		if id != me():
			_tell(id, "save", [file, text])


## The host's own game saves. When somebody else keeps the books of that trade the file is theirs to send.
func _host_saves(file: String, text: String) -> bool:
	var trade := Till.trade_of(file)
	if _keeper(trade) != me():
		_say_books()
		till.numbers(trade, {"money": game.work.money, "done_count": game.work.done_count, "stars_sum": game.work.stars_sum, "standing": game.desk.standing}, now())
		return false
	till.saved(file, text)
	keep(file, text, true)
	return true


## A career has come: to the host from whoever keeps the books, or from the host to everybody.
func _see_save(from: int, file: String, text: String) -> void:
	var trade: String = who[from].trade if who.has(from) else ""
	Fit.why = ""
	if host and (trade == "" or who[from].get("practice", false) or trade != Till.trade_of(file) or file not in [Till.file_of(trade), "studies.json"] or _keeper(trade) != from) or not host and from != 1 or not Fit.career(file, text):
		_refuse("career %s of \"%s\", which %d keeps" % [file, trade, _keeper(trade)])
		return
	if host:
		till.saved(file, text)
		keep(file, text)
	elif Saves.away is Dictionary:
		Saves.away[file] = text


# ---------------------------------------------------------------- voices

func _speak(b: PackedByteArray) -> void:
	if not ready_():
		return
	var near := Input.is_action_pressed("talk")
	for id: int in mates:
		if not near or mates[id].global_position.distance_to(game.player.global_position) < 50.0:
			_voice.rpc_id(id, near, b)


func _hear(from: int, near: bool, b: PackedByteArray) -> void:
	if GameState.voice == 0 or not mates.has(from) or b.size() > 2000 or not is_instance_valid(game) or not is_instance_valid(mates[from]) or not _may(from, "voice"):
		return
	var s := Talk.open_up(b)
	if near:
		mates[from].hear(s)
		return
	# By radio: as well as the worse of the two radios is in reach of the city's system.
	var r := 1.0
	var reach: Callable = game.air.reach
	if reach.is_valid():
		r = minf(reach.call(game.player.global_position, "City works"), reach.call(mates[from].global_position, "City works"))
	radio_from = _name(from)
	_radio_t = 0.4
	if r < 0.15 or r < 0.7 and Dice.heard.randf() > r + 0.25:
		s.fill(0.0)
	# Rather a gap than words that come later and later.
	var held: PackedFloat32Array = _radio_held.get(from, PackedFloat32Array())
	held.append_array(s)
	_radio_held[from] = held if held.size() <= Talk.RATE else held.slice(held.size() - Talk.RATE / 4)
	if not _radio.playing:
		RadioSound.make_bus()
		_radio.bus = &"Radio"
		_radio.play()
		_radio_out = _radio.get_stream_playback()


func _radio_feed(delta: float) -> void:
	if _radio_out == null:
		return
	_radio_t -= delta
	_radio.volume_db = GameState.voice_db
	for x in Talk.mix(_radio_held, _radio_out.get_frames_available()):
		_radio_out.push_frame(Vector2(x, x))
	if _radio_t < 0.0 and _radio_held.is_empty():
		_radio.stop()
		_radio_out = null
		radio_from = ""
