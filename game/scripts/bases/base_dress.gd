class_name BaseDress
extends Node
## Fits out the crews' home bases, the fire stations and the headquarters while they are being built: what a
## shop of that trade has on its shelves and floors, and what stands in its yard.

const TRADES := {
	"signals": "res://scripts/bases/shop_signals.gd", "power": "res://scripts/bases/shop_power.gd", "dpw": "res://scripts/bases/shop_dpw.gd", "bus": "res://scripts/bases/shop_bus.gd", "water": "res://scripts/bases/shop_water.gd", "paving": "res://scripts/bases/shop_paving.gd", "cell": "res://scripts/bases/shop_cell.gd", "tow": "res://scripts/bases/shop_tow.gd",
	"radio": "res://scripts/bases/public_safety.gd", "station": "res://scripts/bases/station.gd"}

var game: Game:
	set(g):
		game = g
		turnout.dress = self
		turnout.fire = g.fire
		g.fire.turnout = turnout
var turnout := Turnout.new()
var _due := 5.0
var stages := {}                    # place id: Stage


func _ready() -> void:
	add_child(turnout)


## The map's own names go on a shop's signs, in their order, and a fire station's carries its own number.
func before(p: Premises.Place) -> void:
	if p.d.plan in Upkeep.STORES:
		Upkeep.paint(p)
	var signs: Array = Maps.here().get("signs", {}).get(p.id, []).duplicate()
	for q: Dictionary in p.map.props if not signs.is_empty() else []:
		if q.get("model", "") == "shop_sign" and not signs.is_empty():
			q.opts.text = signs.pop_front()
	if p.d.plan == "fire_station":
		for q: Dictionary in p.map.props:
			if str(q.get("opts", {}).get("text", "")).begins_with("STATION "):
				q.opts.text = "STATION " + station(p)


## The number of a fire station, by its name or its id.
static func station(p: Premises.Place) -> String:
	return Maps.number(p.d.name, p.id.get_slice("_", 1) if p.id.contains("_") else "2")


## Called by Premises once a building stands, before people are let in: what is put down here is in their way too.
func fit(p: Premises.Place) -> void:
	var how := ""
	if p.map.has("base"):
		how = TRADES.get(p.map.base.trade, "")
	elif p.map.has("rigs"):
		how = TRADES.get("station", "")
	elif FuelStation.at_plan(p):
		how = "res://scripts/fuel/fuel_station.gd"
	if how == "":
		return
	var root := p.root
	var s := Stage.new(p)
	await load(how).new().fit(s)
	if not is_instance_valid(root) or root != p.root:
		return
	FuelStation.yard(s)
	if p.map.has("base"):
		HighWalls.fit(s)
	await s.finish()
	if not is_instance_valid(root) or root != p.root:
		return
	stages[p.id] = s
	root.tree_exited.connect(func() -> void:
		if stages.get(p.id) == s:
			stages.erase(p.id))
	if GameState.args.has("shot"):
		print("dressed %s: %d meshes, %d triangles, longest step %d ms at %s" % [p.id, s.draws, s.points / 3, s.longest[0] / 1000, s.longest[1]])


## Screens and lamps go out with the building's power.
func _process(delta: float) -> void:
	_due -= delta
	var redraw := _due <= 0.0
	if redraw:
		_due = 5.0
	for id: String in stages:
		var s: Stage = stages[id]
		if s.live != s.place.builder.power:
			s.live = s.place.builder.power
			s.mat.set_shader_parameter("live", 1.0 if s.live else 0.0)
			if not s.screens.is_empty():
				(s.screens[2] as StandardMaterial3D).emission_energy_multiplier = 1.0 if s.live else 0.0
		if redraw and not s.screens.is_empty() and s.live and s.place.near:
			(s.screens[1] as DispatchScreens).queue_redraw()
			(s.screens[0] as SubViewport).render_target_update_mode = SubViewport.UPDATE_ONCE
