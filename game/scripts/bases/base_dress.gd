class_name BaseDress
extends Node
## Fits out the crews' home bases, the fire stations and the headquarters while they are being built: what a
## shop of that trade has on its shelves and floors, and what stands in its yard.

const TRADES := {"signals": "res://scripts/bases/shop_signals.gd"}

var game: Game
var stages := {}                    # place id: Stage


## Called by Premises once a building stands, before people are let in: what is put down here is in their way too.
func fit(p: Premises.Place) -> void:
	var how := ""
	if p.map.has("base"):
		how = TRADES.get(p.map.base.trade, "")
	elif p.map.has("rigs"):
		how = TRADES.get("station", "")
	if how == "":
		return
	var root := p.root
	var s := Stage.new(p)
	await load(how).new().fit(s)
	if not is_instance_valid(root) or root != p.root:
		return
	await s.finish()
	if not is_instance_valid(root) or root != p.root:
		return
	stages[p.id] = s
	root.tree_exited.connect(func() -> void:
		if stages.get(p.id) == s:
			stages.erase(p.id))
	if GameState.args.has("shot"):
		print("dressed %s: %d meshes, %d triangles" % [p.id, s.draws, s.points / 3])


## Screens and lamps go out with the building's power.
func _process(_delta: float) -> void:
	for id: String in stages:
		var s: Stage = stages[id]
		if s.live != s.place.builder.power:
			s.live = s.place.builder.power
			s.mat.set_shader_parameter("live", 1.0 if s.live else 0.0)
