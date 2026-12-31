class_name Pronounce
## Turns a line of American English into the signs for sounds that the voice reads: "10-23 at Elm St" is "ten twenty three at elm
## street", and each word is looked up. The words come from two free dictionaries, see speech/README.md. What they lack is
## put together from parts, and at the last from its letters, so nothing is ever left out.

const DIR := "res://speech"
const ONES := ["zero", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten", "eleven", "twelve", "thirteen", "fourteen", "fifteen", "sixteen", "seventeen", "eighteen", "nineteen"]
const TENS := ["", "", "twenty", "thirty", "forty", "fifty", "sixty", "seventy", "eighty", "ninety"]
const NTH := {"one": "first", "two": "second", "three": "third", "five": "fifth", "eight": "eighth", "nine": "ninth", "twelve": "twelfth"}
## What is written short, and said in full.
const SHORT := {
	"st": "street", "ave": "avenue", "rd": "road", "blvd": "boulevard", "ln": "lane", "ct": "court", "pl": "place", "hwy": "highway", "pkwy": "parkway", "sq": "square", "ter": "terrace", "cir": "circle",
	"mt": "mount", "ft": "feet", "vs": "versus", "approx": "approximately", "dept": "department", "nw": "northwest", "ne": "northeast", "sw": "southwest", "se": "southeast", "mph": "miles an hour", "psi": "p s i", "gpm": "gallons a minute",
}
## Said another way than the dictionaries have it: weak little words, and names of the Southwest as people there say them.
const OWN := {
	"a": "ɐ", "to": "tə", "the": "ðə", "and": "ənd", "st": "stɹˈit", "vac": "vˈæk", "sinkhole": "sˈɪŋkhˌOl", "ems": "ˌiˌɛmˈɛs",
	"acequia": "əsˈAkiə", "agave": "əɡˈɑvi", "bajada": "bəhˈɑdə", "calle": "kˈIA", "cantera": "kɑntˈɛɹə", "cholla": "ʧˈYə", "cosecha": "kəsˈAʧə", "datura": "dətˈʊɹə", "farol": "fəɹˈOl",
	"herradura": "ˌɛɹədˈʊɹə", "jojoba": "həhˈObə", "lagartija": "lˌɑɡɑɹtˈihə", "nopal": "nOpˈɑl", "nopales": "nOpˈɑləs", "palofuego": "pˌɑlOfwˈAɡO", "paloverde": "pˌælOvˈɜɹdi", "paseo": "pəsˈAO",
	"alondra": "əlˈɑndɹə", "brisa": "bɹˈisə", "chuparosa": "ʧˌupəɹˈOsə", "golondrina": "ɡˌOləndɹˈinə", "olvido": "OlvˈidO", "cohas": "kˈOhˌæs", "brambleby": "bɹˈæmbəlbi",
	"pedernal": "pˌɛdəɹnˈɑl", "quieta": "kiˈAtə", "salina": "səlˈinə", "tejado": "təhˈɑdO", "tinaja": "tɪnˈɑhə", "varney": "vˈɑɹni", "veleta": "vəlˈAtə", "vereda": "vəɹˈAdə", "yunque": "jˈuŋkA",
}
const LETTERS := {
	"a": "ˈA", "b": "bˈi", "c": "sˈi", "d": "dˈi", "e": "ˈi", "f": "ˈɛf", "g": "ʤˈi", "h": "ˈAʧ", "i": "ˈI", "j": "ʤˈA", "k": "kˈA", "l": "ˈɛl", "m": "ˈɛm", "n": "ˈɛn", "o": "ˈO", "p": "pˈi", "q": "kjˈu",
	"r": "ˈɑɹ", "s": "ˈɛs", "t": "tˈi", "u": "jˈu", "v": "vˈi", "w": "dˈʌbᵊljˌu", "x": "ˈɛks", "y": "wˈI", "z": "zˈi",
}
## Letters that make one sound together come first. A guess for a name that is in no dictionary.
const RULES := [
	["tion", "ʃən"], ["sion", "ʒən"], ["ture", "ʧəɹ"], ["ough", "O"], ["augh", "ɔ"], ["eigh", "A"], ["igh", "I"], ["tch", "ʧ"], ["dge", "ʤ"], ["sch", "sk"],
	["ch", "ʧ"], ["sh", "ʃ"], ["th", "θ"], ["ph", "f"], ["wh", "w"], ["ck", "k"], ["ng", "ŋ"], ["qu", "kw"], ["kn", "n"], ["wr", "ɹ"], ["gh", "ɡ"], ["ee", "i"], ["ea", "i"], ["oo", "u"], ["ou", "W"], ["ow", "O"], ["oa", "O"], ["oi", "Y"], ["oy", "Y"],
	["ai", "A"], ["ay", "A"], ["ei", "A"], ["ey", "i"], ["ie", "i"], ["au", "ɔ"], ["aw", "ɔ"], ["ew", "u"], ["ue", "u"], ["ar", "ɑɹ"], ["er", "əɹ"], ["ir", "ɜɹ"], ["or", "ɔɹ"], ["ur", "ɜɹ"],
	["bb", "b"], ["dd", "d"], ["ff", "f"], ["gg", "ɡ"], ["ll", "l"], ["mm", "m"], ["nn", "n"], ["pp", "p"], ["rr", "ɹ"], ["ss", "s"], ["tt", "t"], ["zz", "z"],
	["a", "æ"], ["b", "b"], ["c", "k"], ["d", "d"], ["e", "ɛ"], ["f", "f"], ["g", "ɡ"], ["h", "h"], ["i", "ɪ"], ["j", "ʤ"], ["k", "k"], ["l", "l"], ["m", "m"], ["n", "n"], ["o", "ɑ"], ["p", "p"], ["q", "k"], ["r", "ɹ"],
	["s", "s"], ["t", "t"], ["u", "ʌ"], ["v", "v"], ["w", "w"], ["x", "ks"], ["y", "i"], ["z", "z"],
]
const VOWELS := "AIOWYiuɑæəɛɜɪɔʊʌɐᵊᵻ"
const STOPS := ".,!?;:"

static var _words: PackedByteArray   # "word<tab>sounds<newline>", in the order of their letters
static var _known := {}              # those looked up already
static var _lock := Mutex.new()
static var _find: RegEx


## Reads the dictionary: 30 ms, so not on the thread that draws.
static func ready() -> bool:
	_lock.lock()
	if _words.is_empty():
		_words = FileAccess.get_file_as_bytes(DIR.path_join("words.gz")).decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP)
		_find = RegEx.create_from_string("[A-Za-z']+|[.,!?;:]")
	_lock.unlock()
	return not _words.is_empty()


## The sounds of a line. What was in no dictionary goes into `lacks`.
static func of(text: String, lacks: Array = []) -> String:
	if not ready():
		return ""
	var toks: Array = _find.search_all(spelled(text)).map(func(m: RegExMatch) -> String: return m.get_string())
	var out := ""
	for i in toks.size():
		var w: String = toks[i]
		if w in STOPS:
			if out != "" and not out[-1] in STOPS:
				out += w
			continue
		var next: String = toks[i + 1].to_lower() if i + 1 < toks.size() else "."
		var p := _word(w, next, lacks)
		if p != "":
			out += (" " if out != "" else "") + p
	return out


## A line with nothing but words in it.
static func spelled(text: String) -> String:
	var t := text.replace("’", "'").replace("—", ", ").replace("–", ", ").replace("&", " and ").replace("%", " percent ").replace("+", " plus ").replace("#", " number ")
	t = _swap(t, "\\$(\\d+)", func(m: RegExMatch) -> String: return number(m.get_string(1).to_int()) + " dollars")
	# The codes come before the times and the numbers: 10-23 is no sum.
	t = _swap(t, "\\b10-(\\d{1,2})\\b", func(m: RegExMatch) -> String: return "ten " + number(m.get_string(1).to_int()))
	t = _swap(t, "\\b(\\d{1,2}):(\\d\\d)\\b", func(m: RegExMatch) -> String: return time(m.get_string(1).to_int(), m.get_string(2).to_int()))
	t = _swap(t, "\\b(\\d+)(st|nd|rd|th)\\b", func(m: RegExMatch) -> String: return nth(m.get_string(1).to_int()))
	t = _swap(t, "\\b(\\d+)\\.(\\d+)\\b", func(m: RegExMatch) -> String: return number(m.get_string(1).to_int()) + " point " + " ".join(Array(m.get_string(2).split("")).map(func(c: String) -> String: return ONES[c.to_int()])))
	t = _swap(t, "(\\d),(\\d\\d\\d)\\b", func(m: RegExMatch) -> String: return m.get_string(1) + m.get_string(2))
	# The number of a house goes in pairs: 1240 Elm is twelve forty Elm.
	t = _swap(t, "\\b(\\d{3,4})(?= [A-Z])", func(m: RegExMatch) -> String: return house(m.get_string(1).to_int()))
	t = _swap(t, "\\d+", func(m: RegExMatch) -> String: return " " + number(m.get_string().to_int()) + " ")
	return t.replace("-", " ").replace("/", " ").replace(" 's", "'s")


static func _swap(t: String, what: String, by: Callable) -> String:
	var at := 0
	var out := ""
	for m in RegEx.create_from_string(what).search_all(t):
		out += t.substr(at, m.get_start() - at) + str(by.call(m))
		at = m.get_end()
	return out + t.substr(at)


static func number(n: int) -> String:
	if n < 0:
		return "minus " + number(-n)
	if n < 20:
		return ONES[n]
	if n < 100:
		return TENS[n / 10] + (" " + ONES[n % 10] if n % 10 > 0 else "")
	if n < 1000:
		return ONES[n / 100] + " hundred" + (" " + number(n % 100) if n % 100 > 0 else "")
	if n < 1000000:
		return number(n / 1000) + " thousand" + (" " + number(n % 1000) if n % 1000 > 0 else "")
	return " ".join(Array(str(n).split("")).map(func(c: String) -> String: return ONES[c.to_int()]))


static func house(n: int) -> String:
	if n % 1000 == 0 or n < 100:
		return number(n)
	var low := n % 100
	return number(n / 100) + (" hundred" if low == 0 else (" oh " if low < 10 else " ") + number(low))


static func nth(n: int) -> String:
	var l := number(n).split(" ")
	var w := l[-1]
	l[-1] = NTH[w] if NTH.has(w) else (w.trim_suffix("y") + "ieth" if w.ends_with("y") else w + "th")
	return " ".join(l)


## The time of day as it is given on the air: fourteen thirty five, oh six hundred.
static func time(h: int, m: int) -> String:
	return ("oh " if h < 10 and h > 0 else "") + number(h) + " " + ("hundred" if m == 0 else ("oh " if m < 10 else "") + number(m))


static func _word(word: String, next: String, lacks: Array) -> String:
	var w := word.to_lower().trim_prefix("'").trim_suffix("'")
	if w == "":
		return ""
	var vowel := next.left(1) in ["a", "e", "i", "o", "u"]
	match w:
		"the": return "ði" if vowel else OWN.the
		"to": return "tu" if vowel else OWN.to
		"en" when next == "route": return "ˌɑn"
		"use" when word != "Use" and next in ["of", "."]: return "jˈus"
	if SHORT.has(w):
		return " ".join(Array(SHORT[w].split(" ")).map(func(q: String) -> String: return LETTERS[q] if q.length() == 1 and q != "a" else _word(q, "", lacks)))
	if OWN.has(w):
		return OWN[w]
	# MMU and EMS are read letter by letter; all in capitals is nothing else here.
	var bare := word.trim_suffix("'s")
	if bare.length() > 1 and bare.length() < 6 and bare == bare.to_upper() and bare != "OK" and not "'" in bare:
		var all := "".join(Array(bare.to_lower().split("")).map(func(c: String) -> String: return LETTERS[c]))
		return all if bare == word else all + _s(all)
	if word.length() == 1:
		return LETTERS.get(w, "")
	var p := look_up(w)
	return p if p != "" else _made_up(w, lacks)


static func _made_up(w: String, lacks: Array) -> String:
	if w.ends_with("'s") or w.ends_with("s'"):
		var one := _word(w.left(-2), "", lacks)
		return one + _s(one)
	for end: String in ["s", "ed", "ing", "er", "ly"]:
		if w.length() > end.length() + 2 and w.ends_with(end):
			var stem := w.left(-end.length())
			for s: String in [stem, stem + "e", stem.left(-1) if stem.length() > 3 and stem[-1] == stem[-2] else ""]:
				var p: String = OWN.get(s, look_up(s) if s != "" else "")
				if p != "":
					match end:
						"s": return p + _s(p)
						"ed": return p + ("ᵻd" if p[-1] in "td" else ("t" if p[-1] in "pkfθsʃʧ" else "d"))
						"ing": return p + "ɪŋ"
						"er": return p + "əɹ"
						_: return p + "li"
	# Two words in one, such as "gatehouse": the longest first one that leaves another.
	for i in range(w.length() - 3, 2, -1):
		var a := look_up(w.left(i))
		var b := look_up(w.substr(i)) if a != "" else ""
		if b != "":
			return a + b.replace("ˈ", "ˌ")
	lacks.append(w)
	return by_rule(w)


static func _s(p: String) -> String:
	return "" if p == "" else ("s" if p[-1] in "ptkfθ" else ("ᵻz" if p[-1] in "szʃʒʧʤ" else "z"))


## A word from its letters alone, with the weight on the last but one syllable, as in most names here.
static func by_rule(w: String) -> String:
	var l: Array[String] = []
	var at := 0
	var short := w.trim_suffix("e") if w.length() > 3 and not w[-2] in "aeiou" else w
	while at < short.length():
		var took := 1
		for r: Array in RULES:
			if short.substr(at, r[0].length()) == r[0]:
				l.append(r[1])
				took = r[0].length()
				break
		at += took
	var sung := range(l.size()).filter(func(i: int) -> bool: return l[i][0] in VOWELS)
	if not sung.is_empty():
		var i: int = sung[maxi(0, sung.size() - 2)]
		l[i] = "ˈ" + l[i]
	return "".join(l)


static func look_up(w: String) -> String:
	_lock.lock()
	var had: Variant = _known.get(w)
	_lock.unlock()
	if had != null:
		return had
	var key := w.to_utf8_buffer()
	var lo := 0
	var hi := _words.size()
	var out := ""
	while lo < hi:
		var from := (lo + hi) / 2
		while from > lo and _words[from - 1] != 10:
			from -= 1
		var tab := _words.find(9, from)
		var c := _order(key, from, tab)
		if c == 0:
			out = _words.slice(tab + 1, _words.find(10, tab)).get_string_from_utf8()
			break
		elif c < 0:
			hi = from
		else:
			lo = _words.find(10, tab) + 1
	_lock.lock()
	_known[w] = out
	_lock.unlock()
	return out


static func _order(key: PackedByteArray, from: int, to: int) -> int:
	for i in mini(key.size(), to - from):
		if key[i] != _words[from + i]:
			return key[i] - _words[from + i]
	return key.size() - (to - from)
