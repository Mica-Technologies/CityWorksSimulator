class_name SavePlay
extends RefCounted
## Leaving the game in the middle of a call and coming back to it, with a damaged save and one from a newer game.
## Run with --auto=saving. It saves in a folder of its own, never where the player's careers are.

const FILE := "water_career.json"

var t: Node
var game: Game


func _init(test: Node) -> void:
	t = test
	game = test.game


## Careers go to a folder of their own from here on.
static func aside() -> void:
	Saves.finish()
	Saves.folder = OS.get_temp_dir().path_join("city_works_play_%d" % OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(Saves.folder)


static func done() -> void:
	Saves.finish()
	for f in DirAccess.get_files_at(Saves.folder):
		DirAccess.remove_absolute(Saves.folder.path_join(f))
	DirAccess.remove_absolute(Saves.folder)
	Saves.folder = Saves.HOME


func call_() -> void:
	aside()
	GameState.trade = "water"
	await game.begin("new")
	game.keeper.forced = true
	var c := game.crew
	await t.frames(30)
	c.take(c.open[0])
	var title: String = c.active.title
	await t.frames(30)
	t.ok(FileAccess.file_exists(Saves.at(FILE)), "taking a call saves the career")
	game.truck.put(game.truck.global_position + Vector3(300, 0, 200), Vector3.RIGHT)
	var at := game.truck.global_position
	t.ok(game.save_now(), "saved")
	# Two saves so close together may be written as one, the newer: then the copy before is from the shop.
	Saves.finish()
	t.ok(game.save_now(), "and once more, so that there is one before it")
	Saves.finish()
	t.ok(FileAccess.file_exists(Saves.at(FILE) + ".old"), "the one before is kept")
	# The file is cut short, as if the power had gone.
	var text := FileAccess.get_file_as_string(Saves.at(FILE))
	_put(text.left(text.length() / 2))
	# Closing the game loads everything anew: nothing is in hand and no call is on the list.
	game.keeper.forced = false
	c.give_up()
	c.open.clear()
	Kit.reset()
	game.started = false
	await game.begin("continue")
	await t.frames(60)
	game.keeper.forced = true
	t.ok(game.truck.global_position.distance_to(at) < 3.0, "the truck is where it was left")
	t.ok(c.active.get("title", "") == title, "the call is in hand again")
	t.ok(not c.open.any(func(j: Dictionary) -> bool: return j == c.active), "and no longer on the list")
	await t.pic("saving_back")
	game.windows.show_("tablet")
	await t.frames(20)
	await t.pic("saving_calls")
	game.windows.close()
	# A newer game saved it.
	game.keeper.forced = false
	Saves.finish()
	_put(JSON.stringify({"v": Saves.VERSION + 1, "money": 1.0}))
	Saves.open("user://" + FILE)
	game.windows._asked = "water"
	game.windows.show_("title")
	await t.frames(20)
	await t.pic("saving_newer")
	t.ok(Keeper.about("user://" + FILE) != "", "the page of the trade says that a newer game saved it")
	game.windows.close()
	done()


func _put(text: String) -> void:
	var f := FileAccess.open(Saves.at(FILE), FileAccess.WRITE)
	f.store_string(text)
	f.close()
