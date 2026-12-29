extends Node
## What Discord shows of a player: the game, the trade, the job in hand and since when. See docs/discord.md.
##
## Nothing that names a person goes out: no player's name, no career's, no address, nothing that anybody typed. Whatever
## is sent is put together in `words`, from the few facts that `look` takes from the game.

## The application in Discord's developer portal that has the art. It is public. Empty: none of this runs.
const APPLICATION := "1586798040784576555"
const GAME := "City Works Simulator"
const LOGO := "logo"
const GAP := 15000                   # milliseconds between two changes: Discord takes no more than that
const KNOCK := 30000                 # between two looks whether Discord is there
const EVERY := 3.0                   # seconds between two looks at what the player does
const NEAR := 120.0                  # metres from the job at which they are there

## Each trade: the name its picture has in the portal (docs/discord/art has the files), what the player is, where they
## wait for work, and what comes before a job's name on the way to it and once there.
const ROLES := {
	"signal": ["role_signal", "signal technician", "at the shop", "Driving to a call", "On a call"],
	"fire": ["role_fire", "life safety technician", "at the shop", "Driving to a job", "On the job"],
	"power": ["role_power", "power line worker", "at the yard", "Driving to a job", "On the job"],
	"water": ["role_water", "water system operator", "at the yard", "Driving to a job", "On the job"],
	"paving": ["role_paving", "paving crew member", "at the yard", "Driving to a job", "On the job"],
	"sanitation": ["role_sanitation", "sanitation worker", "at the yard", "Driving to a job", "On the job"],
	"bus": ["role_bus", "city bus driver", "at the garage", "Heading out", "On the road"],
	"road": ["role_road", "road crew member", "at the yard", "Driving to a job", "On the job"],
	"snow": ["role_snow", "snowplow driver", "at the yard", "Heading out", "On the job"],
	"tow": ["role_tow", "recovery operator", "at the yard", "Driving to a call", "On a call"],
	"radio": ["role_radio", "radio technician", "at the shop", "Driving to a job", "On the job"],
	"cell": ["role_cell", "cell technician", "at the shop", "Driving to a job", "On the job"],
	"dispatch": ["role_dispatch", "dispatcher", "", "", ""],
	"engine": ["role_engine", "firefighter", "at the station", "Driving to a call", "On a call"],
	"medic": ["role_medic", "paramedic", "at the station", "Driving to a medical call", "On a medical call"],
	"police": ["role_police", "police officer", "at the station", "Driving to a call", "On a call"],
	"parking": ["role_parking", "parking enforcement officer", "at the station", "Driving to a beat", "On the beat"],
	"sweep": ["role_sweep", "street sweeper", "at the yard", "Driving to a job", "On the job"],
	"zone": ["role_zone", "work zone technician", "at the yard", "Driving to a job", "On the job"],
	"metro": ["role_metro", "metro train operator", "at the depot", "Heading to a train", "On shift"],
}
const UNSAID := ["medic"]            # what is wrong with a patient stays out of it

var line: Object                     # a DiscordLine
var _shown := {}
var _shown_at := -GAP
var _knocked := 0
var _job := {}                       # the one in hand, and since when
var _job_since := 0
var _there := false                  # they have got to it
var _since := 0                      # when this day's work began
var _party := "%016x" % (randi() << 32 | randi())       # Discord wants a name for a party. This one is a die roll.
var _timer := Timer.new()
var _noted := ""
var _began := 0


func _ready() -> void:
	_timer.wait_time = EVERY
	_timer.timeout.connect(func() -> void: tick(Time.get_ticks_msec()))
	add_child(_timer)
	GameState.changed.connect(_set_up)
	_set_up()


func _exit_tree() -> void:
	_hang_up()


## Tests and pictures are nobody playing, unless they bring a Discord of their own with --discord-at.
func _wanted() -> bool:
	if APPLICATION == "" or GameState.discord == 0:
		return false
	return GameState.args.has("discord-at") or not (GameState.automated or DisplayServer.get_name() == "headless")


func _set_up() -> void:
	if _wanted() == (line != null):
		return
	if line:
		_hang_up()
		return
	line = DiscordLine.new()
	line.id = APPLICATION
	_began = Time.get_ticks_msec()
	line.at = GameState.args.get("discord-at", "")
	_shown = {}
	_shown_at = Time.get_ticks_msec() - GAP
	_timer.start()
	if line.at != "":
		tick(Time.get_ticks_msec())      # the check of a build is over in a moment


func _hang_up() -> void:
	_timer.stop()
	if line:
		line.stop()
	line = null


## Says what has changed, once enough time has passed since the last change. What comes in between is left out.
func tick(ms: int) -> void:
	if line == null:
		return
	if line is DiscordLine:
		if line.stuck():
			line = line.anew()
			_knocked = ms
			line.knock()
		_note()
	var now := words(look(), GameState.discord == 1)
	if now != _shown and ms - _shown_at >= GAP:
		_shown = now
		_shown_at = ms
		_knocked = ms
		line.say(now)
	elif ms - _knocked >= KNOCK:
		_knocked = ms
		line.knock()


# ---------------------------------------------------------------- what is shown

## How it stands with Discord, for the settings.
func how() -> String:
	if GameState.discord == 0:
		return "Off."
	if line == null:
		return ""
	if line.up:
		return "Connected to Discord."
	if line.refused:
		return "Discord turned the game away."
	if line.silent:
		return "Discord is running but doesn't answer. Quit Discord completely, also in the system tray, and start it again."
	return "Discord isn't running, or the game can't reach it."


## Each change goes in the log once: it is all there is to go by when somebody's status doesn't show.
func _note() -> void:
	var now := how()
	if now != _noted and (line.up or Time.get_ticks_msec() - _began > 5000):
		_noted = now
		print("Discord: ", now)


## What the player is doing, in facts of the game: {at} is "menu", "career", "off", "desk", "way", "job", "storm",
## "driving", "bike", "base", "between" or "roam".
func look() -> Dictionary:
	var game: Game = Party.game if is_instance_valid(Party.game) else null
	if game == null or not game.started:
		_since = 0
		_job = {}
		return {"at": "career" if game and game.windows.open_ == "title" else "menu"}
	if _since == 0:
		_since = _stamp()
	if game.roaming:
		return {"at": "roam", "city": Maps.city(), "since": _since}
	var out := {"at": "between", "trade": game.trade, "practice": game.work.practice, "city": Maps.city(), "since": _since}
	if game.crew:
		out.title = game.crew.title
	if Party.on and Party.who.size() > 1:
		out.party = [_party, Party.who.size(), Party.MOST]
	if game.trade == "dispatch":
		out.at = "off" if game.desk.turned_in else "desk"
		return out
	var pl := game.player
	var job: Dictionary = game.work.active
	if job.is_empty():
		_job = {}
		if game.desk.turned_in:
			out.at = "off"
		elif game.trade == "signal" and not game.storms.active.is_empty():
			out.at = "storm"
		elif pl.truck:
			out.at = "driving"
		elif pl.bike:
			out.at = "bike"
		elif _at_base(game):
			out.at = "base"
		return out
	if not is_same(job, _job):
		_job = job
		_job_since = _stamp()
		_there = false
	# Once there they stay there: a route or a trip leads away from where it began.
	_there = _there or pl.truck == null or _far(pl, game.spot(job).at) < NEAR
	out.at = "job" if _there else "way"
	out.job = str(job.get("title", "")).get_slice(": ", 0)      # a bus trip goes on with its route and its stops
	out.since = _job_since
	return out


func _at_base(game: Game) -> bool:
	var p: Premises.Place = game.crew.base() if game.crew else game.main.premises.find(Maps.at("signals"))
	return p != null and p.rect().grow(20.0).has_point(Vector2(game.player.global_position.x, game.player.global_position.z))


func _far(pl: Player, at: Vector3) -> float:
	return Vector2(at.x - pl.global_position.x, at.z - pl.global_position.z).length()


static func _stamp() -> int:
	return int(Time.get_unix_time_from_system() * 1000.0)


## The activity as Discord takes it. `bare`: only that the game is being played.
static func words(f: Dictionary, bare := false) -> Dictionary:
	var out := {"assets": {"large_image": LOGO, "large_text": GAME}}
	if bare:
		return out
	if f.at == "roam":
		out.details = _short("Exploring %s" % f.city)
		out.state = "Free roam"
		out.timestamps = {"start": f.since}
		return out
	if not f.has("trade"):
		out.details = "Choosing a career" if f.at == "career" else "In the menus"
		return out
	# A trade that is not in the table yet goes by its title, without a picture.
	var r: Array = ROLES.get(f.trade, ["", "", "", "Driving to a job", "On the job"])
	out.details = _doing(f, r)
	var who: String = r[1]
	if who == "":
		out.state = "%s in %s" % [f.get("title", "Working"), f.city]
	else:
		out.state = "Practicing as a %s in %s" % [who, f.city] if f.practice else "%s in %s" % [who.left(1).to_upper() + who.substr(1), f.city]
		out.assets.small_image = r[0]
		out.assets.small_text = who.left(1).to_upper() + who.substr(1)
	out.timestamps = {"start": f.since}
	if f.has("party"):
		out.party = {"id": f.party[0], "size": [f.party[1], f.party[2]]}
	for k in ["details", "state"]:
		out[k] = _short(out[k])
	return out


static func _doing(f: Dictionary, r: Array) -> String:
	match f.at:
		"way", "job":
			var head: String = r[3] if f.at == "way" else r[4]
			# A title with a gap still in it is not fit to be seen.
			return head if f.job == "" or "{" in f.job or f.trade in UNSAID else "%s: %s" % [head, f.job]
		"desk":
			return "At the dispatch desk"
		"off":
			return "Done for the day"
		"storm":
			return "Out in the storm"
		"driving":
			return "Driving around town"
		"bike":
			return "Out on the work bike"
		"base":
			return ("Between jobs " + r[2]).strip_edges()
	return "Between jobs"


## Discord takes 128 characters.
static func _short(t: String) -> String:
	return t if t.length() <= 128 else t.left(127).strip_edges() + "…"
