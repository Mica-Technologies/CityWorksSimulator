class_name HighLine
## Work on the line that feeds the substations, where a map has one (`power: { high: { kv: 69 } }`): one of its three wires
## goes to ground through a string of insulators that somebody has shot at. It happens on the steel poles, which carry
## nothing else, so that no other line has to be put out. `high` is the number of the pole in the grid's `high.at`.

const KINDS := {
	"high_line": ["High line out", ["Operations here. The high line tripped, closed and tripped again. One wire goes to ground, and the relay says it's within a pole or two of you.", "Operations here. We've lost the high line. The stations are holding on from the other side, but not for long in this heat. Can you find out why?"], 120, 1640, 3, "Somebody had shot at the insulators of one wire of the high line"],
}
const PARTS := {"high_string": ["Insulator string for the high line", 260, 2]}
const TELLS := {"high_line": "the line had tripped twice on the same wire, and there were empty shells in the dirt around the pole."}
const GUIDE := ["The high line", "The tall poles with three wires on long strings of insulators bring the power from far away to the substations. The more discs a string has, the higher the voltage. No house hangs on it directly: when it goes out, the stations take power from the other side for a while.\nWhen one wire goes to ground, the breakers at both ends open, and the relay says about how far away it is. Drive there and look up: a string with broken discs, a nest, a kite.\nOperations opens both ends and holds them open for you. Then test, and ground all three wires, not only the one you work on: they run side by side for miles, and a live line next to them can charge a dead one."]


static func here() -> bool:
	return Maps.here().get("power", {}).has("high")


static func name_of(i: int) -> String:
	return "steel pole %d" % (i + 1)


static func steel(g: PowerGrid, i: int) -> bool:
	return int(g.high.at[i * 6 + 5]) == 1


## Whether the work can be done on this one: a steel pole on a calm street, with room at the curb for the truck.
static func fits(p: PowerJobs, i: int) -> bool:
	var e := int(p.g.high.of[i])
	return steel(p.g, i) and p._calm(e) and p._curb(p.g.high_at(i).origin, e)


static func place(p: PowerJobs, j: Dictionary) -> void:
	var of: Array = p.g.high.get("of", [])
	var i := p._pick(of.size(), func(q: int) -> bool: return fits(p, q), func(q: int) -> Vector3: return p.g.high_at(q).origin) if not of.is_empty() else -1
	if i < 0:
		return
	j.high = i
	j.at = p.g.high_at(i).origin
	j.spot = "%s, %s" % [name_of(i).capitalize(), p.g.street(int(of[i]))]


static func begin(p: PowerJobs, j: Dictionary) -> void:
	var a := PowerJobs._a
	var by := name_of(j.high)
	var f := p.g.high_at(j.high)
	for q: String in ["string", "wire"]:
		j.where[q] = j.at
	j.acts = [PowerJobs.GEAR,
		a.call("see", "string", "look", "Look at the lowest string", "Look up at the insulators, one string after the other.", {"place": by, "say": "Half the discs of the lowest string are shot to pieces. There are black burns on what's left.", "know": "The lowest string is shot to pieces", "why": "Each disc holds back a share of the voltage. With four of them gone, it jumps over the rest."}),
		p._call("ask", "Call operations: I've found it", "Tell operations what you found, and ask for the high line.", "Operations: both ends are open, locked and tagged in your name. The clearance is yours.", {"needs": ["see"], "check": "Operations gave you the clearance", "why": "The line closes by itself when it's allowed to. Only operations can hold both ends open."}),
		a.call("test", "wire", "meter", "Test that the line is dead", "From the bucket: test the wires.", {"needs": ["ask"], "safe": ["ppe"], "harm": PowerJobs.BARE, "place": by, "read": "Tester works. On all three: no voltage", "check": "The line tested dead"}),
		a.call("ground", "wire", "stick", "Ground all three wires", "Ground all three wires: the clamp to the steel first, then the wire.", {"needs": ["test"], "safe": ["ppe"], "harm": PowerJobs.BARE, "place": by, "check": "All three wires were grounded", "why": "A live line that runs next to a dead one for miles puts a charge on it.", "fx": func() -> void: p.t.piece("ground", grounds, f)}),
		a.call("off", "string", "hold", "Take the broken string down", "Hang the wire on the hoist, and take the broken string down.", {"needs": ["see"], "safe": ["ask", "test", "ground", "ppe"], "harm": [PowerTrade.SHOCK, "Reached for the high line before it was grounded"], "bare": PowerJobs.BARE, "place": by, "why": "The wire pulls down with a few hundred pounds. The hoist has to hold it first.", "fx": func() -> void: p.t.piece("string", hoist, f)}),
		a.call("hang", "string", "hold", "Hang the new string", "Hang the new string, and clamp the wire to it.", {"needs": ["off"], "safe": ["ground", "ppe"], "harm": PowerJobs.LIVE, "bare": PowerJobs.BARE, "place": by, "part": "high_string", "check": "New string up", "fx": func() -> void: p.t.piece("string", string.bind(false), f)}),
		a.call("unground", "wire", "stick", "Take the grounds off", "Take all three grounds off: the wire first, the steel last.", {"needs": ["hang", "ground"], "safe": ["ppe"], "harm": PowerJobs.BARE, "place": by, "check": "The grounds are off", "fx": func() -> void: p.t.gone("ground")}),
		p._call("tell", "Call operations: clear of the high line", "Tell operations you're clear, and give the line back.", "Operations: closing. It holds, 69,000 volts on all three. We'll send the sheriff a note about the shooting.", {"needs": ["unground"], "check": "Clearance given back, and the line is on"})]


static func build(p: PowerJobs, j: Dictionary) -> void:
	var f := p.g.high_at(j.high)
	# The pole without its lowest string stands in for the one that is there.
	p.t.hide_("pole_steel", f.origin)
	var pole := MeshInstance3D.new()
	pole.mesh = p.t.game.main.world._prefabs.get("pole_steel_open")
	p.t.root.add_child(pole)
	pole.global_transform = f
	p.t.pieces.pole = pole
	p.t.piece("string", string.bind(true), f)
	p.t.thing("string", "Lowest string of insulators", PowerJobs._by(f, Vector3(0, 15.0, -1.5)), Vector3(0.5, 0.9, 0.5), true)
	p.t.thing("wire", "High line, %s" % name_of(j.high), PowerJobs._by(f, Vector3(0, 14.25, -1.5)), Vector3(1.6, 0.4, 0.4), true)


# ---------------------------------------------------------------- what it looks like

## About the foot of the pole, like the one in line_prefabs.mjs: seven discs, and four of them in pieces after the shooting.
static func string(k: Dictionary, shot: bool) -> void:
	for i in 7:
		var y := 14.4 + i * 0.151
		var gone := shot and i in [1, 2, 4, 5]
		Hardware.tube(k, "dull" if gone else "w_brown", [Vector3(0, y, -1.5), Vector3(0, y + 0.04, -1.5), Vector3(0, y + 0.12, -1.5), Vector3(0, y + 0.151, -1.5)], [0.05, 0.055, 0.05, 0.05] if gone else [0.08, 0.145, 0.075, 0.08], 10)
		if gone:
			# What is left of the disc: a jagged piece on one side.
			var a := i * 1.9
			var o := Vector3(sin(a), 0, cos(a))
			Hardware.tube(k, "w_brown", [Vector3(0, y + 0.05, -1.5) + o * 0.04, Vector3(0, y + 0.045, -1.5) + o * 0.11, Vector3(0, y + 0.03, -1.5) + o * 0.15], [0.045, 0.03, 0.004], 5)
	Hardware.tube(k, "galv", [Vector3(-0.16, 14.3, -1.5), Vector3(0, 14.35, -1.5), Vector3(0.16, 14.3, -1.5)], [0.03, 0.055, 0.03], 6)


## A strap hoist from the arm to the wire, with the string gone.
static func hoist(k: Dictionary) -> void:
	Hardware.tube(k, "yellow", [Vector3(0.2, 15.58, -1.45), Vector3(0.2, 14.95, -1.5)], [0.018, 0.018], 6)
	PowerModels._box(k, "red", Vector3(0.2, 14.9, -1.5), Vector3(0.10, 0.18, 0.08))
	Hardware.tube(k, "yellow", [Vector3(0.2, 14.8, -1.5), Vector3(0.2, 14.32, -1.5)], [0.018, 0.018], 6)
	PowerModels._box(k, "bare", Vector3(0.2, 14.31, -1.5), Vector3(0.12, 0.07, 0.05))


static func grounds(k: Dictionary) -> void:
	for q: Array in [[14.3, -1.5], [16.1, 1.5], [17.9, -1.5]]:
		var at := Vector3(-0.35, q[0], q[1])
		PowerModels._box(k, "bare", at, Vector3(0.04, 0.09, 0.05))
		Hardware.tube(k, "yellow", [at + Vector3(0, -0.04, 0), at + Vector3(0, -0.7, -float(q[1]) * 0.25), Vector3(-0.1, float(q[0]) - 0.9, float(q[1]) * 0.17)], [0.02, 0.02, 0.02], 8)
