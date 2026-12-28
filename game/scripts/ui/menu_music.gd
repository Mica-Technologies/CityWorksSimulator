class_name MenuMusic
extends Node
## Soft music under the front page and the pages that open from it. None while somebody works, and none on the pause page.
## Each scene behind the front page has its own piece (TitleView.SCENES). tools/music/build.mjs makes the recordings.

const LEVEL := -6.0                  # the recordings are at -26 dB on average, and this brings them to -32
const IN := 2.0
const OUT := 1.5
const QUIET := -60.0

var game: Game
var piece := ""                      # what goes with the scene
var player: AudioStreamPlayer        # what is heard, or nothing. One that fades out is let go of
var _playing := ""


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	GameState.changed.connect(look)


## The windows call this whenever one opens or closes, so that nothing has to watch for it. When the piece is another
## one, the old goes while the new comes.
func look() -> void:
	var on := GameState.music_db > -39.0
	var want := piece if on and game.ready_ and not game.started and game.windows.open_ not in ["", "wait"] else ""
	if want == _playing:
		return
	_playing = want
	if player:
		if on:
			_fade(player, 0.0, OUT).tween_callback(player.queue_free)
		else:
			player.stop()
			player.queue_free()
		player = null
	if want != "":
		player = AudioStreamPlayer.new()
		player.stream = load("res://sounds/music/%s.ogg" % want)
		player.bus = &"Music"
		player.volume_db = QUIET
		add_child(player)
		player.play()
		_fade(player, db_to_linear(LEVEL), IN)


## In decibels most of the time would go by before anybody hears it.
func _fade(p: AudioStreamPlayer, to: float, secs: float) -> Tween:
	if p.has_meta("fade"):
		(p.get_meta("fade") as Tween).kill()
	var t := p.create_tween()
	p.set_meta("fade", t)
	t.tween_method(func(v: float) -> void: p.volume_db = maxf(linear_to_db(v), QUIET), db_to_linear(p.volume_db), to, secs)
	return t
