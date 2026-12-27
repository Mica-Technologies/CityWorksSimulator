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
	await _by_the_curb()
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


## The truck is left where a parked car had made way for it. When the game is opened again that car is parked there as ever.
func _by_the_curb() -> void:
	var w: World = game.main.world
	var tr := game.truck
	var best: Array = []
	for k: Vector2i in w._near:
		for kind: String in World.PARKED:
			var mmi: MultiMeshInstance3D = w._near[k].get_node_or_null("car_" + kind) if w._near[k] is Node3D else null
			if mmi == null:
				continue
			var data: PackedFloat32Array = mmi.get_meta("data")
			for i in data.size() / 16:
				var q := World._placed(data, i * 16)
				var far := q.origin.distance_to(tr.global_position)
				if absf(q.origin.y - tr.global_position.y) < 20.0 and (best.is_empty() or far < best[0]):
					best = [far, q]
	t.ok(not best.is_empty(), "there is a parked car nearby")
	if best.is_empty():
		return
	var car: Transform3D = best[1]
	var way := (-car.basis.z * Vector3(1, 0, 1)).normalized()
	t.ok(w.clear_parked(Transform3D(Basis.looking_at(way), car.origin), Vector2(4.2, 14.0)) > 0, "it makes way for the truck")
	await t.frames(5)
	tr.put(car.origin, way)
	var stood := tr.global_transform
	t.ok(game.save_now(), "saved at the curb")
	Saves.finish()
	game.keeper.forced = false
	game.crew.give_up()
	game.crew.open.clear()
	Kit.reset()
	# Far away for a moment, so that this part of the city is loaded anew.
	await game.settle(stood.origin + Vector3(-2500, 0, 0))
	await t.frames(30)
	game.started = false
	await game.begin("continue")
	await t.frames(60)
	game.keeper.forced = true
	var now := tr.global_transform
	var lean := rad_to_deg(now.basis.y.angle_to(stood.basis.y))
	t.ok(now.origin.distance_to(stood.origin) < 0.3 and lean < 3.0, "the truck stands on the road again, not on a car: %.2f m and %.1f degrees off" % [now.origin.distance_to(stood.origin), lean])


func _put(text: String) -> void:
	var f := FileAccess.open(Saves.at(FILE), FileAccess.WRITE)
	f.store_string(text)
	f.close()
