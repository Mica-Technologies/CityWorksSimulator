extends SceneTree
## Draws the hand and the walking person into the picture that the lit faces read. See walk_symbols.gd.

func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(WalkSymbols.PICTURE.get_base_dir()))
	var e := WalkSymbols.picture().save_png(ProjectSettings.globalize_path(WalkSymbols.PICTURE))
	print("symbols: ", error_string(e))
	quit(0 if e == OK else 1)
