extends SceneTree
## Writes the licences of Godot and of everything inside it, which every copy of the game must carry:
##   godot --headless --path game -s ../tools/package/notices.gd -- <file to write>


func _init() -> void:
	var out := "The game runs on Godot Engine (https://godotengine.org).\n\n" + Engine.get_license_text() + "\n\nGodot Engine contains these parts.\n"
	for c: Dictionary in Engine.get_copyright_info():
		out += "\n" + c.name + "\n"
		for p: Dictionary in c.parts:
			for w: String in p.copyright:
				out += "    Copyright " + w + "\n"
			out += "    Licence: " + p.license + "\n"
	var all := Engine.get_license_info()
	for k: String in all:
		out += "\n\n---- " + k + " ----\n\n" + all[k] + "\n"
	FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE).store_string(out)
	quit()
