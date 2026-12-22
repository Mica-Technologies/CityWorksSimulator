extends Node
## Loads every script, so that a mistake in one that is only loaded later shows at once.


func _ready() -> void:
	_all("res://scripts")
	get_tree().quit()


func _all(dir: String) -> void:
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"):
			load(dir + "/" + f)
	for d in DirAccess.get_directories_at(dir):
		_all(dir + "/" + d)
