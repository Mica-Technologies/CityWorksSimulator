extends Node
## The voice of the radio (native/speech/README.md):
##   godot --headless --path game res://scenes/speech_test.tscn -- --test [--map=<id>]
##   ... -- --test --say="Unit 12, 10-4."    says that in all ten voices, into the folder of --out
## Every word of the phrases and every name of the map is in a dictionary, numbers and codes are read as people read them, and
## each voice says a line that is as long and as loud as it should be.

const READ := {
	"10-4, Unit 12.": "ten four, Unit twelve.", "10-50 at Elm St": "ten fifty at Elm St", "10-23": "ten twenty three", "Time 14:35.": "Time fourteen thirty five.", "06:00": "oh six hundred", "00:05": "zero oh five",
	"1240 Maple St": "twelve forty Maple St", "1205 Oak": "twelve oh five Oak", "2000 Main": "two thousand Main", "300 gallons": "three hundred gallons", "410 Mill Rd": "four ten Mill Rd", "21st Ave": "twenty first Ave", "12th": "twelfth", "30th": "thirtieth",
	"2.5 miles": "two point five miles", "$45": "forty five dollars", "1,250 feet": "one thousand two hundred fifty feet", "two-car": "two car", "100 Elm": "one hundred Elm", "Route 9": "Route nine",
}
const SOUNDS := {"Elm St": "ˈɛlm stɹˈit", "the MMU": "ðə ˈɛmˈɛmjˈu", "the engine": "ði ˈɛnʤən", "en route": "ˌɑn ɹˈut", "Engine 4's": "ˈɛnʤən fˈɔɹz", "Calle": "kˈIA"}

var fails := 0
var checks := 0


func check(good: bool, what: String) -> void:
	checks += 1
	if not good:
		fails += 1
		print("FAIL  ", what)


func _ready() -> void:
	await get_tree().process_frame
	if GameState.args.has("say"):
		await _aloud()
	else:
		_reads()
		_words()
		await _voices()
		await _without()
		print("speech: %d checks, %d failed" % [checks, fails])
	Speech.stop()
	get_tree().quit(1 if fails > 0 else 0)


func _reads() -> void:
	for t: String in READ:
		var is_ := " ".join(Pronounce.spelled(t).split(" ", false)).replace(" .", ".")
		check(is_ == READ[t], "%s is read \"%s\", and not \"%s\"" % [t, READ[t], is_])
	for t: String in SOUNDS:
		check(Pronounce.of(t) == SOUNDS[t], "%s sounds %s, and not %s" % [t, SOUNDS[t], Pronounce.of(t)])


## All that may be said: what is in no dictionary has a line of its own in Pronounce.OWN.
func _words() -> void:
	var all := {}
	_gather(PhraseBank.read(), all)
	var phrases := all.size()
	var w: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://maps/%s/world.json" % GameState.map_id))
	for list: Array in [w.get("signals", []), w.get("edges", []), w.get("premises", []), w.get("bus", {}).get("stops", []), w.get("rail", {}).get("crossings", [])]:
		for q: Dictionary in list:
			for k: String in ["name", "street", "address"]:
				if q.get(k) is String and q[k] != "":
					all[q[k]] = true
	var lacks := {}
	var from := Time.get_ticks_usec()
	for t: String in all:
		var l := []
		var p := Pronounce.of(RegEx.create_from_string("\\{\\w+\\}").sub(t, "", true), l)
		for word: String in l:
			lacks[word] = t
		for c in p:
			check(Speech.SIGNS.has(c), "%s: the voice knows no sign %s" % [t, c])
	print("%d phrases and %d names, read in %.0f ms" % [phrases, all.size() - phrases, (Time.get_ticks_usec() - from) / 1000.0])
	for word: String in lacks:
		check(false, "\"%s\" is in no dictionary, in \"%s\". A guess: %s. Pronounce.OWN says how it sounds." % [word, lacks[word], Pronounce.by_rule(word)])


func _gather(v: Variant, into: Dictionary) -> void:
	if v is String:
		into[v] = true
	elif v is Array:
		for q: Variant in v:
			_gather(q, into)
	elif v is Dictionary:
		for k: String in v:
			if k != "about":
				_gather(v[k], into)


func _say(text: String, who: Dictionary) -> AudioStreamWAV:
	Speech.prepare(text, who)
	var until := Time.get_ticks_msec() + 20000
	while Speech.on() and not Speech.has_line(text, who) and Time.get_ticks_msec() < until:
		await get_tree().process_frame
	return Speech.get_line(text, who)


func _voices() -> void:
	Speech.wanted = true
	check(Speech.on(), "the speech library is there for this computer")
	var whos := {}
	for v: String in Speech.VOICES:
		whos[v] = {"voice": v}
	var of: Dictionary = PhraseBank.read().voices
	for k: String in of:
		check(of[k] is Dictionary and of[k].get("voice", "") in Speech.VOICES, "%s speaks with a voice there is" % k)
		if of[k] is Dictionary:
			whos[k] = of[k]
	var line := "Unit 12, 10-50 at Elm Street and 3rd Avenue. Time 14:05."
	var spent := 0.0
	var long := 0.0
	for k: String in whos:
		var s := await _say(line, whos[k])
		if s == null:
			check(false, "%s says something: %s" % [k, Speech.trouble])
			return
		var x := PackedFloat32Array()
		for i in s.data.size() / 2:
			x.append(s.data.decode_s16(i * 2) / 32768.0)
		var secs := s.get_length()
		var due := Speech.guess(line, whos[k])
		check(secs > due * 0.6 and secs < due * 1.6, "%s takes %.1f s, about %.1f" % [k, secs, due])
		var top := 0.0
		for y in x:
			top = maxf(top, absf(y))
		check(top > 0.2 and top < 0.95, "%s: neither faint nor cut off at the top: %.2f" % [k, top])
		spent += Speech.took
		long += secs
	print("%d voices, %.0f s of speech in %.1f s: %.0f times as fast as people talk" % [whos.size(), long, spent, long / spent])
	check(spent < long * 0.5, "it is made at least twice as fast as it is said")
	# The same again is there at once, and an empty line or an odd one is no trouble.
	Speech.prepare(line, whos.max)
	check(Speech.has_line(line, whos.max), "a line that was said is kept")
	check(await _say("...", whos.max) == null and Speech.has_line("...", whos.max), "nobody waits for a line of nothing but stops")
	var far := " ".join(range(30).map(func(i: int) -> String: return "Unit %d, 10-4 at 1240 Maple Street." % i))
	var w := await _say(far, whos.max)
	check(w != null and w.get_length() > 40.0, "a very long line is said to its end")


## A computer that has no library: no sound, no waiting, and the lines still last as long.
func _without() -> void:
	var bank := PhraseBank.new()
	check(bank.open(), "the phrases are there")
	var v: String = bank.phrases.voices.keys()[0]
	Speech.trouble = "a test"
	bank.prepare(v, ["Something new."])
	check(bank.ready(v, ["Something new."]) and bank.line(v, ["Something new."]).is_empty() and bank.lasts(v, ["Something new."]) > 0.5, "without speech nobody waits, and the caption stays as long")
	Speech.trouble = ""
	bank.quiet[v] = true
	bank.prepare(v, ["Something else."])
	check(bank.ready(v, ["Something else."]), "nor for a voice that nobody listens to")
	await get_tree().process_frame


func _aloud() -> void:
	Speech.wanted = true
	for v: String in Speech.VOICES:
		var s := await _say(str(GameState.args.say), {"voice": v})
		if s != null:
			s.save_to_wav(str(GameState.args.get("out", OS.get_user_data_dir())).path_join(v + ".wav"))
			print("%s: %.1f s, %s" % [v, s.get_length(), Pronounce.of(str(GameState.args.say))])
