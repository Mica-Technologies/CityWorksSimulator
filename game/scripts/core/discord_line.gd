class_name DiscordLine
extends RefCounted
## The line to the Discord program on the same computer: a named pipe on Windows, a socket in a temporary folder on
## macOS and Linux. Everything that can wait is done on a thread of its own, which sleeps until there is something to
## say, so no frame ever waits for Discord. With no Discord there it says nothing about it.
##
## A message is four bytes for what it is, four for how long (both little-endian), and JSON. Discord answers each one.

enum {HELLO, FRAME, CLOSE, PING, PONG}

const PIPES := 10                    # Discord takes the first of discord-ipc-0 to 9 that is free
const LONGEST := 1 << 20             # a longer answer is not one of Discord's
const PATIENCE := 3000               # milliseconds for an answer
const WRONG_ID := 4000               # Discord knows no application by this id

var id := ""
var at := ""                         # where to look instead, for the tests: a folder, or on Windows how the pipe's name begins
var up := false                      # there is a Discord, and it has let us in
var loud := false                    # prints what Discord answers, for a try by hand
var refused := false                 # it does not know the id: asking again would not help
var _want := {}                      # the activity, {} for none
var _turn := 0                       # counts them
var _stop := false
var _thread: Thread
var _lock := Mutex.new()
var _wake := Semaphore.new()
# Used by the thread only.
var _end: End
var _told := -1
var _dead := {}                      # sockets that nobody listens to any more -> when they were made


## Shows this from now on, also to a Discord that is started later.
func say(activity: Dictionary) -> void:
	_lock.lock()
	_want = activity.duplicate(true)
	_turn += 1
	_lock.unlock()
	knock()


## Looks for Discord if it was not there, and otherwise makes sure that it still is.
func knock() -> void:
	if refused or _stop:
		return
	if _thread == null:
		_thread = Thread.new()
		_thread.start(_run, Thread.PRIORITY_LOW)
	_wake.post()


## Takes the activity away and hangs up. A Discord that has stopped answering does not hold up the player who leaves.
func stop(wait := 500) -> void:
	_lock.lock()
	_stop = true
	_lock.unlock()
	if _thread == null:
		return
	_wake.post()
	var t := Time.get_ticks_msec()
	while _thread.is_alive() and Time.get_ticks_msec() - t < wait:
		OS.delay_msec(2)
	if not _thread.is_alive():
		_thread.wait_to_finish()
		_thread = null


# ---------------------------------------------------------------- messages

static func frame(op: int, what: Dictionary) -> PackedByteArray:
	var body := JSON.stringify(what).to_utf8_buffer()
	var out := PackedByteArray()
	out.resize(8)
	out.encode_u32(0, op)
	out.encode_u32(4, body.size())
	return out + body


static func hello(id_: String) -> PackedByteArray:
	return frame(HELLO, {"v": 1, "client_id": id_})


## {} takes the activity away.
static func activity(what: Dictionary, nonce: int, pid: int) -> PackedByteArray:
	return frame(FRAME, {"cmd": "SET_ACTIVITY", "args": {"pid": pid, "activity": null if what.is_empty() else what}, "nonce": str(nonce)})


## Where Discord may listen, the likeliest first.
static func places(at_ := "") -> PackedStringArray:
	var out := PackedStringArray()
	if OS.get_name() == "Windows":
		# Godot takes the dot out of \\.\pipe, and leaves this other name of the same place alone.
		for i in PIPES:
			out.append("//?/pipe/%sdiscord-ipc-%d" % [at_, i])
		return out
	var dirs: Array[String] = []
	if at_ != "":
		dirs.append(at_)
	else:
		for v in ["XDG_RUNTIME_DIR", "TMPDIR", "TMP", "TEMP"]:
			if OS.get_environment(v) != "":
				dirs.append(OS.get_environment(v))
		dirs.append("/tmp")
	var seen := {}
	for d in dirs:
		# As a Snap and as a Flatpak it has a folder of its own there.
		for sub: String in ["", "snap.discord", "app/com.discordapp.Discord", ".flatpak/com.discordapp.Discord/xdg-run"]:
			var dir := d.path_join(sub).trim_suffix("/")
			if seen.has(dir) or not DirAccess.dir_exists_absolute(dir):
				continue
			seen[dir] = true
			# To knock where there is nothing would leave an error in the log each time.
			var there := DirAccess.get_files_at(dir)
			for i in PIPES:
				if "discord-ipc-%d" % i in there:
					out.append(dir.path_join("discord-ipc-%d" % i))
	return out


# ---------------------------------------------------------------- the thread

func _run() -> void:
	while true:
		_wake.wait()
		_lock.lock()
		var over := _stop
		var want := _want
		var turn := _turn
		_lock.unlock()
		if over:
			if _end:
				_end.write(activity({}, turn + 1, OS.get_process_id()))
			_hang_up()
			return
		if refused or (_end == null and not _call()):
			continue
		var fine := _ask(activity(want, turn, OS.get_process_id())) if _told != turn else _ask(frame(PING, {}))
		if fine:
			_told = turn
		else:
			_hang_up()


func _call() -> bool:
	for p in places(at):
		var end: End = PipeEnd.new() if OS.get_name() == "Windows" else SocketEnd.new()
		end.owner = self
		if OS.get_name() != "Windows":
			var made := FileAccess.get_modified_time(p)
			if p.to_utf8_buffer().size() > 100 or _dead.get(p) == made:
				continue
			_dead[p] = made
		if not end.open(p):
			continue
		_dead.erase(p)
		_end = end
		_told = -1
		if _ask(hello(id)):
			up = true
			return true
		_hang_up()
		if refused:
			return false
	return false


func _hang_up() -> void:
	up = false
	if _end:
		_end.close()
	_end = null


## Sends one message and hears the answer. False: there is nobody there any more.
func _ask(message: PackedByteArray) -> bool:
	if not _end.write(message):
		return false
	while true:
		var head := _end.read(8)
		if head.size() < 8:
			return false
		var op := head.decode_u32(0)
		var long := head.decode_u32(4)
		if op > PONG or long > LONGEST:
			return false
		var body := _end.read(long) if long > 0 else PackedByteArray()
		if body.size() < long:
			return false
		if loud:
			# Its first answer says whose Discord this is, which is nobody's business.
			var heard := body.get_string_from_utf8()
			print("Discord answers %d: %s" % [op, "READY" if heard.contains('"READY"') else heard])
		if op == CLOSE:
			var why: Variant = JSON.parse_string(body.get_string_from_utf8())
			refused = why is Dictionary and int(why.get("code", 0)) == WRONG_ID
			return false
		if op != PING:
			return true
		var back := PackedByteArray([PONG, 0, 0, 0])
		if not _end.write(back + head.slice(4) + body):
			return false
	return false


## Our end of the line.
@abstract class End:
	var owner: DiscordLine

	@abstract func open(path: String) -> bool
	@abstract func write(b: PackedByteArray) -> bool
	## So many bytes, or fewer when the line is dead.
	@abstract func read(n: int) -> PackedByteArray
	@abstract func close() -> void


class SocketEnd extends End:
	var _s := StreamPeerUDS.new()

	func open(path: String) -> bool:
		if _s.connect_to_host(path) != OK:
			return false
		var t := Time.get_ticks_msec()
		while _s.get_status() == StreamPeerSocket.STATUS_CONNECTING and Time.get_ticks_msec() - t < PATIENCE and not owner._stop:
			OS.delay_msec(5)
			_s.poll()
		return _s.get_status() == StreamPeerSocket.STATUS_CONNECTED

	func write(b: PackedByteArray) -> bool:
		_s.poll()
		return _s.get_status() == StreamPeerSocket.STATUS_CONNECTED and _s.put_data(b) == OK

	func read(n: int) -> PackedByteArray:
		var out := PackedByteArray()
		var t := Time.get_ticks_msec()
		# An answer that is on its way is still heard when the player leaves, so that the goodbye can follow it.
		while out.size() < n and Time.get_ticks_msec() - t < (300 if owner._stop else PATIENCE):
			_s.poll()
			if _s.get_status() != StreamPeerSocket.STATUS_CONNECTED:
				break
			var got := _s.get_partial_data(n - out.size())
			if got[0] != OK:
				break
			if got[1].is_empty():
				OS.delay_msec(5)
			out.append_array(got[1])
		return out

	func close() -> void:
		_s.disconnect_from_host()


## A pipe is read and written like a file. A read waits for as long as it takes, which only this thread notices.
class PipeEnd extends End:
	var _f: FileAccess

	func open(path: String) -> bool:
		_f = FileAccess.open(path, FileAccess.READ_WRITE)
		return _f != null

	func write(b: PackedByteArray) -> bool:
		var fine := _f.store_buffer(b)
		_f.flush()
		return fine

	func read(n: int) -> PackedByteArray:
		return _f.get_buffer(n)

	func close() -> void:
		_f.close()
