class_name MenuMusic
extends AudioStreamPlayer
## Soft music under the front page and the pages that open from it. None while somebody works, and none on the pause page.
## tools/music/build.mjs makes the recordings.

const PIECE := "still"               # or "hopeful", or "night"
const LEVEL := -6.0                  # the recordings are at -26 dB on average, and this brings them to -32
const IN := 2.0
const OUT := 1.5
const QUIET := -60.0

var game: Game
var wanted := false
var _fade: Tween


func _init() -> void:
	bus = &"Music"
	volume_db = QUIET
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	GameState.changed.connect(look)


## The windows call this whenever one opens or closes, so that nothing has to watch for it.
func look() -> void:
	var now := game.ready_ and not game.started and game.windows.open_ not in ["", "wait"] and GameState.music_db > -39.0
	if now == wanted:
		return
	wanted = now
	if _fade:
		_fade.kill()
	if GameState.music_db <= -39.0:
		stop()
		volume_db = QUIET
		return
	_fade = create_tween()
	if wanted:
		if stream == null:
			stream = load("res://sounds/music/%s.ogg" % PIECE)
		if not playing:
			play()
		# In decibels most of the time would go by before anybody hears it.
		_fade.tween_method(_loud, db_to_linear(volume_db), db_to_linear(LEVEL), IN)
	else:
		_fade.tween_method(_loud, db_to_linear(volume_db), 0.0, OUT)
		_fade.tween_callback(stop)


func _loud(v: float) -> void:
	volume_db = maxf(linear_to_db(v), QUIET)
