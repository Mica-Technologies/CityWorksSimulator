class_name Speech
## The voice of the radio, made while the game runs: any line, in one of ten voices. A small model does it on a thread of its
## own, about ten times as fast as somebody talks on an ordinary computer. See native/speech/README.md.
##
## Ask for a line with `prepare` as soon as it is certain, and play what `get_line` gives once `has_line` says so. Where the library
## cannot run there is no sound, and the game goes on with the captions.

const DIR := "res://speech"
const RATE := 24000
const VOICES := ["danny", "edith", "eleanor", "grace", "iris", "martha", "max", "otis", "serena", "vincent"]
const LENGTHS := 510                 # a voice has a form for each number of signs
const FORM := 256
const LONGEST := 130                 # signs in one go, some six seconds. A longer line is said sentence by sentence: the memory it takes goes by the longest
const KEPT := 48                     # lines, about 10 MB
const LEVEL := 0.1                   # how loud, the mean over what is said: what docs/sound.md calls speech
const PEAK := 0.89
## As the model knows them. Others are left out.
const SIGNS := {
	";": 1, ":": 2, ",": 3, ".": 4, "!": 5, "?": 6, " ": 16, "A": 24, "I": 25, "O": 31, "Q": 33, "S": 35, "T": 36, "W": 39, "Y": 41, "ᵊ": 42, "b": 44, "d": 46, "f": 48, "h": 50, "i": 51, "j": 52, "k": 53, "l": 54, "m": 55, "n": 56,
	"p": 58, "s": 61, "t": 62, "u": 63, "v": 64, "w": 65, "z": 68, "ɑ": 69, "ɐ": 70, "æ": 72, "ɔ": 76, "ð": 81, "ʤ": 82, "ə": 83, "ɚ": 85, "ɛ": 86, "ɜ": 87, "ɡ": 92, "ɪ": 102, "ŋ": 112, "θ": 119, "ɹ": 123, "ɾ": 125,
	"ʃ": 131, "ʧ": 133, "ʊ": 135, "ʌ": 138, "ʒ": 147, "ʔ": 148, "ˈ": 156, "ˌ": 157, "ː": 158, "ᵻ": 177,
}

static var wanted := true            # GameState turns it off when nobody listens: a test that wants to hear something turns it on
static var trouble := ""             # why there is no sound, for the settings page
static var took := 0.0               # seconds for the last line, for the tests

static var _engine: RefCounted
static var _forms: PackedByteArray
static var _tried := false
static var _lock := Mutex.new()
static var _made := {}               # key: the stream or null, the one used last at the end
static var _asked: Array = []        # [key, text, voice, pace, pitch]
static var _at_work := false
static var _task := -1


## Whether there will be sound at all. The first line finds out, so until then it is a yes.
static func on() -> bool:
	return wanted and ClassDB.class_exists("CitySpeech") and trouble == ""


static func _key(text: String, who: Dictionary) -> String:
	return "%s|%s|%s|%s" % [who.get("voice", ""), who.get("pace", 1.0), who.get("pitch", 1.0), text]


static func prepare(text: String, who: Dictionary) -> void:
	if not on() or text == "":
		return
	var k := _key(text, who)
	_lock.lock()
	if not _made.has(k) and not _asked.any(func(a: Array) -> bool: return a[0] == k):
		_asked.append([k, text, str(who.get("voice", VOICES[0])), float(who.get("pace", 1.0)), float(who.get("pitch", 1.0))])
	var go := not _at_work and not _asked.is_empty()
	if go:
		_at_work = true
	_lock.unlock()
	if go:
		if _task >= 0:
			WorkerThreadPool.wait_for_task_completion(_task)
		_task = Dice.task(_work)


static func has_line(text: String, who: Dictionary) -> bool:
	_lock.lock()
	var yes := _made.has(_key(text, who))
	_lock.unlock()
	return yes


## The sound of a line that is ready, or null.
static func get_line(text: String, who: Dictionary) -> AudioStreamWAV:
	var k := _key(text, who)
	_lock.lock()
	var w: AudioStreamWAV = _made.get(k)
	if _made.has(k):
		_made.erase(k)
		_made[k] = w
	_lock.unlock()
	return w


## Before the game shuts: nothing may be left on a thread.
static func stop() -> void:
	_lock.lock()
	_asked.clear()
	_lock.unlock()
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
	_engine = null
	_tried = false
	_made.clear()


## A guess at how long a line takes, for when nobody hears it: some 14 letters a second, and a breath at each stop.
static func guess(text: String, who: Dictionary) -> float:
	var t := Pronounce.spelled(text)
	return (0.25 + t.replace(" ", "").length() * 0.068 + (t.count(".") + t.count(",")) * 0.16) / float(who.get("pace", 1.0))


# ---------------------------------------------------------------- on the other thread

static func _work() -> void:
	while true:
		_lock.lock()
		if _asked.is_empty():
			_at_work = false
			_lock.unlock()
			return
		var a: Array = _asked.pop_front()
		_lock.unlock()
		var w := _make(a[1], a[2], a[3], a[4])
		_lock.lock()
		_made[a[0]] = w                # null as well, so that nobody waits for what has no sound
		while _made.size() > KEPT:
			_made.erase(_made.keys()[0])
		_lock.unlock()


static func _open() -> bool:
	if _tried:
		return _engine != null
	_tried = true
	var e: RefCounted = ClassDB.instantiate("CitySpeech")
	var why: String = "There is no speech library for this computer" if e == null else e.open(FileAccess.get_file_as_bytes(DIR.path_join("speech.ort")), 2 if OS.get_processor_count() >= 6 else 1)
	_forms = FileAccess.get_file_as_bytes(DIR.path_join("voices.bin"))
	if why == "" and (_forms.size() != VOICES.size() * LENGTHS * FORM * 2 or not Pronounce.ready()):
		why = "The voices are not there"
	if why != "":
		trouble = why
		push_warning("No voices on the radio: " + why)
		return false
	_engine = e
	return true


static func _make(text: String, voice: String, pace: float, pitch: float) -> AudioStreamWAV:
	if not _open():
		return null
	var from := Time.get_ticks_usec()
	var all := PackedFloat32Array()
	for piece in _pieces(Pronounce.of(text)):
		all.append_array(_piece(piece, voice, pace / pitch))
	took = (Time.get_ticks_usec() - from) / 1e6
	if all.is_empty():
		return null
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = int(RATE * pitch)
	w.data = _levelled(all)
	return w


static func _pieces(sounds: String) -> PackedStringArray:
	var out := PackedStringArray()
	while sounds.length() > LONGEST:
		var at := sounds.rfind(".", LONGEST)
		for other: String in [",", " "]:
			if at < 25:
				at = sounds.rfind(other, LONGEST)
		out.append(sounds.left(at + 1))
		sounds = sounds.substr(at + 1).strip_edges()
	out.append(sounds)
	return out


static func _piece(sounds: String, voice: String, speed: float) -> PackedFloat32Array:
	var ids := PackedInt32Array([0])
	for c in sounds:
		if SIGNS.has(c):
			ids.append(SIGNS[c])
	if ids.size() < 2:
		return PackedFloat32Array()
	ids.append_array([10, 0])
	# Half as many bytes on the disk as the model wants, and no difference one can hear.
	var form := PackedFloat32Array()
	form.resize(FORM)
	var at := (maxi(0, VOICES.find(voice)) * LENGTHS + mini(ids.size() - 1, LENGTHS - 1)) * FORM * 2
	for i in FORM:
		form[i] = _forms.decode_half(at + i * 2)
	return _engine.speak(ids, form, speed)


## As loud as every other line, without the silence at both ends.
static func _levelled(y: PackedFloat32Array) -> PackedByteArray:
	const STEP := 240                # a hundredth of a second
	var loud := PackedFloat32Array()
	var top := 0.0
	for i in range(0, y.size() - STEP + 1, STEP):
		var sum := 0.0
		# Every fourth sample tells as much.
		for k in range(i, i + STEP, 4):
			sum += y[k] * y[k]
			top = maxf(top, absf(y[k]))
		loud.append(sqrt(sum * 4.0 / STEP))
	var heard := Array(loud).filter(func(v: float) -> bool: return v > 0.01)
	if heard.is_empty():
		return PackedByteArray()
	var first := 0
	while loud[first] <= 0.01:
		first += 1
	var last := loud.size() - 1
	while loud[last] <= 0.01:
		last -= 1
	var mean := 0.0
	for v: float in heard:
		mean += v * v
	var gain := minf(LEVEL / sqrt(mean / heard.size()), PEAK * 1.6 / top)
	var a := maxi(0, (first - 3) * STEP)
	var b := mini(y.size(), (last + 8) * STEP)
	var out := PackedByteArray()
	out.resize((b - a) * 2)
	for i in range(a, b):
		var v := y[i] * gain
		# Over the knee it bends, where cutting it off would crackle.
		if absf(v) > 0.62:
			v = signf(v) * (0.62 + (PEAK - 0.62) * tanh((absf(v) - 0.62) / (PEAK - 0.62)))
		out.encode_s16((i - a) * 2, int(v * 32767.0))
	return out
