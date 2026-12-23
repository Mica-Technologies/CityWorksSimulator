extends Node
## The bus driver's play-through in the whole city, without a window and without pictures:
##   godot --headless --path game res://scenes/bus_city_test.tscn -- --test --part=bus [--steps] [--only=detour]
## It opens the game as --auto=<part> does. What it checks is in bus_play.gd.


func _ready() -> void:
	GameState.args.auto = GameState.args.get("part", "bus")
	add_child(load("res://scenes/main.tscn").instantiate())
