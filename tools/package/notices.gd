extends SceneTree
## Writes the licences of Godot, of everything inside it, of the typefaces and of the voice, which every copy of the game must carry:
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
	out += "\n\nThe game's typefaces, each under the SIL Open Font License 1.1.\n"
	for f in DirAccess.get_files_at("res://fonts"):
		if f.ends_with("-OFL.txt"):
			out += "\n\n---- " + f.trim_suffix("-OFL.txt") + " ----\n\n" + FileAccess.get_file_as_string("res://fonts/" + f).strip_edges() + "\n"
	out += "\n\nThe faces of the road signs are made from the drawings in Standard Highway Signs, 2024, by the Federal Highway\nAdministration of the United States. A work of the United States government, in the public domain.\n"
	var voice := "res://speech/licenses/"
	out += "\n\n" + FileAccess.get_file_as_string(voice + "about.txt")
	for q: Array in [["apache-2.0", "Kitten TTS 2 and misaki"], ["cmudict", "The CMU Pronouncing Dictionary"], ["onnxruntime", "ONNX Runtime"]]:
		out += "\n\n---- %s ----\n\n" % q[1] + FileAccess.get_file_as_string(voice + q[0] + ".txt").strip_edges() + "\n"
	out += "\n\n---- The parts of ONNX Runtime ----\n\n" + FileAccess.get_file_as_bytes(voice + "onnxruntime-parts.txt.gz").decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP).get_string_from_utf8()
	FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE).store_string(out)
	quit()
