class_name SiteTrade
extends Crew
## What the radio and the cell technician have in common: sites with a mast to climb, a log to write, and readings
## taken before and after the repair, which the work is proved with.

var seen := {}                      # what was measured before the repair, and after: probe -> reading
var after := {}
var _lens: Usable


## The sites the trade looks after.
func sites() -> RadioWorld:
	return null


## Whether there is a log to write where the job is.
func _has_log() -> bool:
	return true


## The job's fault is mended.
func fixed() -> bool:
	return false


func _open_sites() -> void:
	game.add_child(sites())
	sites().setup(game)
	_lens = Usable.new()
	_lens.collision_layer = 0
	add_child(_lens)


func outfit() -> void:
	super()
	sites().wake(true)


func hints() -> Array:
	return [[Keys.title("tablet"), game.devices.at_hand()], [Keys.title("torch"), "light"], [Keys.title("crouch"), "crouch"], [Keys.fill("{zoom}"), "look closely"]]


## What was measured so far goes along: it is what the work is proved with.
func pack_job() -> Dictionary:
	return _as_it_stands().merged({"seen": seen, "after": after})


func unpack_job(d: Dictionary) -> bool:
	seen = d.seen.duplicate()
	after = d.after.duplicate()
	return super(d)


## The system runs on while time is skipped: batteries drain, a shelter cools.
func pass_(m: float) -> void:
	super(m)
	sites().go_on(m)


func _did_part(part: String, action: String, text: String) -> void:
	if text != "":
		var no := " first" in text or ["You need", "Nobody", "There's no"].any(func(s: String) -> bool: return text.begins_with(s))
		GameState.toast.emit(text, "warn" if no else "info")
	deed("did", [part, action])


func _sign(says := "The site log is written up.") -> void:
	if active.is_empty():
		return
	if not fixed():
		GameState.toast.emit("There's nothing to write yet.", "info")
		return
	active.info.signed = true
	GameState.toast.emit(says, "good")


## Asks how far up the mast: `stops` is [[stop, what the button says]].
func _ask_height(title_: String, stops: Array, go: Callable) -> void:
	game.windows.show_("ladder")
	var v := game.windows._panel(title_, 560, 0)
	v.add_child(game.windows._words("Two lanyards, and always keep one clipped on.", 18, UI.MUTED))
	for q: Array in stops:
		var b := game.windows._button(q[1], func() -> void:
			game.windows.close()
			go.call(q[0]))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.set_meta("id", q[0])
		v.add_child(b)


static func _feet(y: float) -> int:
	return roundi(y * 3.281)


## Clips the player on up there, with the eyes at `eye` and looking at `at`, both in the world.
func _clip_on(stop: String, eye: Vector3, at: Vector3, lower: Callable) -> void:
	var p := game.player
	p.perch = {"at": eye - Vector3(0, Player.EYE, 0), "site": null, "stop": stop, "lower": lower}
	p.global_position = p.perch.at
	p.velocity = Vector3.ZERO
	var look := at - eye
	p.face(atan2(-look.x, -look.z), atan2(look.y, Vector2(look.x, look.z).length()))
	deed("climbed", stop)


func _back_down(foot: Vector3) -> void:
	var p := game.player
	p.perch = {}
	p.global_position = foot
	p.velocity = Vector3.ZERO
	game.pass_time(3.0)


func _craft(notes: Array) -> int:
	var n := 40
	if did("blind") > 0:
		n -= 12
		notes.append([-8, "Changed parts before measuring anything"])
	var waste := did("waste")
	if waste > 0:
		n -= mini(18, waste * 6)
		notes.append([-roundi(mini(18, waste * 6) * 0.625), "%d good part%s replaced for no reason" % [waste, "" if waste == 1 else "s"]])
	if _has_log() and not active.info.get("signed", false):
		n -= 12
		notes.append([-8, "Left no notes for the next technician"])
	return n
