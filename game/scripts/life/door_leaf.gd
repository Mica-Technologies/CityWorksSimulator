extends StaticBody3D
## The moving part of a Door: forwards interaction to it.

var door: Door


func interaction_text() -> String:
	return door.interaction_text()


func interact(player: Node) -> void:
	door.use(player.global_position)
