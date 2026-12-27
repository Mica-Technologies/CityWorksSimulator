class_name DesertFaults
## What goes wrong on poles where it hardly ever rains (`power: { desert: true }`): dust on the insulators that a drizzle
## turns to mud, so that the pole top burns; a foil balloon in the wires; and transformers that a heat wave overloads.
## The places, the fuse of the street and the line between two poles are those of PowerJobs' limb on the line.

const KINDS := {
	"pole_fire": ["Pole on fire", ["It's barely raining and the pole across the street is on fire! Just the top of it.", "Fire dispatch: smoke and sparks from the top of a pole. {engine} is keeping its hoses off it until you say so."], 95, 1180, 2, "Dust on the insulator, wet from a drizzle, had carried current into the wood"],
	"balloon": ["A street without power", ["There was a flash and a bang, and now the whole street's out. There's something shiny up in the wires.", "We had a birthday party, and one of the balloons got away. I'm so sorry. The lights went out."], 60, 540, 1, "A foil balloon in the wires had blown the street's fuse"],
}
## Kinds that every map has, told the way they are there.
const TOLD := {
	"tx_over": ["Low voltage in the heat", ["It's 112 outside and the air conditioner just hums. The lights are dim, too.", "Everybody's got the AC on, and now mine won't start. The lights go brown when it tries."], 70, 760, 2, "The heat wave had put more load on the transformer than it was built for"],
}
const PARTS := {"pole_pin": ["Pole-top pin and insulator", 48, 3]}
const TELLS := {
	"pole_fire": "the street still had power while the pole burned, and it had just begun to drizzle after months of dust.",
	"balloon": "the street's fuse hung open, and a piece of foil fluttered in the wires.",
}
const GUIDE := ["Dust, drizzle and foil", "Months without rain leave dust on every insulator. Dry, it does no harm. The first drizzle turns it to mud that carries a little current into the wood, and the pole starts to burn from the top. A real downpour would wash it clean.\nThat's often too little to blow the fuse, so treat the line as live while the pole burns. Open the fuse, test, ground, and only then put the fire out.\nA party balloon with a foil skin is a conductor. Where it touches a wire and anything else, it takes the street out with a bang. Treat it like the wire it hangs on."]


static func here() -> bool:
	return Maps.here().get("power", {}).get("desert", false)


static func begin(p: PowerJobs, j: Dictionary) -> void:
	if j.kind == "balloon":
		_begin_balloon(p, j)
	else:
		_begin_fire(p, j)


static func build(p: PowerJobs, j: Dictionary) -> void:
	if j.kind == "balloon":
		p._build_tree(j)
		var at: Transform3D = (p.t.things.limb as Usable).global_transform
		p.t.piece("limb", balloon, at)
		(p.t.things.limb as Usable).label = "Something shiny in the wires"
	else:
		_build_fire(p, j)


# ---------------------------------------------------------------- a balloon in the wires

## The same as a limb on the line but for what lies there.
static func _begin_balloon(p: PowerJobs, j: Dictionary) -> void:
	p._begin_tree(j)
	for a: Dictionary in j.acts:
		match a.id:
			"limb": a.merge({"say": "A foil balloon, wrapped around the wires.", "know": "There's a foil balloon in the wires", "why": "Its skin is metal, thinner than hair. That's enough to join two wires."}, true)
			"cut": a.merge({"hint": "Pull the balloon off", "do": "Unwind the balloon and its ribbon, and bag every scrap of it.", "why": "A piece left behind blows into the wires again tomorrow.", "check": "Balloon out of the wires", "harm": [PowerTrade.SHOCK, "Took hold of a balloon that hung on a live line"]}, true)
			"unground": a.merge({"why": "The wire has a few black pits, and every strand is whole. It can go back in as soon as your ground is off."}, true)


# ---------------------------------------------------------------- a pole that burns

static func _begin_fire(p: PowerJobs, j: Dictionary) -> void:
	j.sec = p.sec_at(j.pole)
	j.span = p._span_of(j.sec)
	var on: int = j.span[0]
	var by := p.g.pole_name(on)
	var fuse := p.g.pole_name(j.pole)
	var foot := p.g.pole_at(on)
	var a := PowerJobs._a
	j.where = {"cutout": p.g.pole_at(j.pole), "top": foot, "wire": foot, "people": foot}
	j.at = foot
	j.acts = [PowerJobs.GEAR,
		a.call("see", "top", "look", "Look at the top of the pole", "Look up at the pole that burns.", {"place": by, "say": "The wood is burning under the insulator, and the street lights are still on.", "know": "The pole burns, and the line is live", "why": "It leaks only a little current. That's enough to light wood, and far too little to blow a fuse."}),
		a.call("people", "people", "hands", "Set up the barrier", "Set up the barrier, and keep the firefighters behind it.", {"needs": ["see"], "place": by, "check": "People kept back", "why": "If the top burns through, the wire comes down with it.", "fx": func() -> void: p.t.piece("barrier", PowerModels.barrier, j.barrier)}),
		a.call("take", "cutout", "stick", "Open it, take the tube and tag it", "Go to the street's fuse. Open it with the stick, lift the tube out and hang your tag.", {"needs": ["see"], "safe": ["ppe"], "harm": [20, "Opened a cutout without gloves or suit"], "place": fuse, "check": "Fuse out and tagged", "why": "It hasn't blown, so everything past it is live. One pull, all the way.", "fx": func() -> void:
			p._tap_tag(j.pole)
			p._out(j, [j.sec], [])}),
		a.call("test", "wire", "meter", "Test that the line is dead", "Back at the pole, from the bucket: test the line.", {"needs": ["take"], "safe": ["ppe"], "harm": PowerJobs.BARE, "place": by, "read": "Tester works. On the line: no voltage", "check": "The line tested dead"}),
		a.call("ground", "wire", "stick", "Ground the line", "Ground it: the neutral end first, then the line.", {"needs": ["test"], "safe": ["ppe"], "harm": PowerJobs.BARE, "place": by, "check": "The line was grounded", "fx": func() -> void: p.t.piece("ground", PowerModels.clamp_.bind(Vector3(0, -2.4, 0)), PowerJobs._by(p._span_frame(on, j.span[1], 0.0, 0.0), Vector3(0.5, 11.95, -0.13)))}),
		a.call("douse", "top", "hold", "Put the fire out", "Put it out with the extinguisher, and scrape the burned wood down to where it's sound.", {"needs": ["see"], "safe": ["take", "test", "ground", "ppe"], "harm": [PowerTrade.SHOCK, "Went at a fire on a live line"], "bare": PowerJobs.BARE, "place": by, "check": "Fire out", "say": "It's charred a finger deep. The pole will stand.", "why": "Water and hot wood both carry current. That's why the firefighters waited for you.", "fx": func() -> void:
			for k: String in ["smoke", "flame", "glow"]:
				p.t.gone(k)
			p.t.piece("char", charred.bind(false), p._at_pole(on))}),
		a.call("pin", "top", "hold", "Put in a new pin and insulator", "Set a new pin and insulator in sound wood, and tie the wire in.", {"needs": ["douse"], "safe": ["ground", "ppe"], "harm": PowerJobs.LIVE, "bare": PowerJobs.BARE, "place": by, "part": "pole_pin", "check": "New insulator up", "why": "The old one is caked with dust. Mud on it is what started this.", "fx": func() -> void: p.t.piece("pin", pin, p._at_pole(on))}),
		a.call("unground", "wire", "stick", "Take the ground off", "Take the ground off: the line first, the neutral last.", {"needs": ["pin", "ground"], "safe": ["ppe"], "harm": PowerJobs.BARE, "place": by, "check": "The ground is off", "fx": func() -> void: p.t.gone("ground")}),
		a.call("link", "cutout", "hands", "Tag off, tube back in", "Back to the fuse. Take your tag off and hang the tube in its hinge.", {"needs": ["unground", "take"], "safe": ["ppe"], "harm": PowerJobs.BARE, "place": fuse, "check": "Tag off", "why": "The link in it never blew, so it's still good.", "fx": func() -> void:
			p.t.gone("tag")
			p._tube(j.pole, PowerJobs.TAPCUT, false)}),
		a.call("shut", "cutout", "stick", "Close it", "Close it with the stick, in one swing.", {"needs": ["link"], "safe": ["ppe"], "harm": [20, "Closed a cutout without gloves or suit"], "check": "The street has power", "say": "The street comes on, house by house.", "place": fuse, "fx": func() -> void:
			p._tube(j.pole, PowerJobs.TAPCUT, true)
			p._back()}),
		p._call("tell", "Call operations: the pole's out, the street is back", "Tell operations the street is back, and that the insulators there need a wash.", "Operations: the wash truck gets that street next. Two more poles are smoking across town.", {"needs": ["shut"], "skip": [4, "Never told operations"]})]


static func _build_fire(p: PowerJobs, j: Dictionary) -> void:
	p._fuse_pole(j.pole, false)
	p._pole_things(j.pole, PowerJobs.TAPCUT)
	var on: int = j.span[0]
	var f := p._at_pole(on)
	p.t.piece("char", charred.bind(true), f)
	p.t.pieces.smoke = TrashFx.stream(p.t.root, p.t.root.to_local(f * Vector3(0, 11.7, 0)), "smoke", Vector3(0.15, 0.3, 0.15))
	# It has burned for a while when anybody gets here: the smoke stands over the roofs from the first moment.
	p.t.pieces.smoke.preprocess = 5.0
	p.t.pieces.smoke.visibility_aabb = AABB(Vector3(-6, -3, -6), Vector3(14, 22, 14))
	p.t.pieces.smoke.emitting = true
	p.t.pieces.flame = TrashFx.stream(p.t.root, p.t.root.to_local(f * Vector3(0, 11.35, 0)), "flame", Vector3(0.16, 0.4, 0.16))
	p.t.pieces.flame.preprocess = 1.0
	p.t.pieces.flame.emitting = true
	var glow := OmniLight3D.new()
	glow.light_color = Color(1.0, 0.48, 0.14)
	glow.light_energy = 5.0
	glow.omni_range = 16.0
	p.t.root.add_child(glow)
	glow.global_position = f * Vector3(0, 11.9, -0.9)
	p.t.pieces.glow = glow
	var side := f.basis.x
	j.barrier = Transform3D(Basis.looking_at(side, Vector3.UP), p.t.ground(f.origin + side * 6.0 + Vector3(0, 0.5, 0)))
	p.t.thing("people", "Sidewalk", PowerJobs._by(j.barrier, Vector3(0, 0.7, 0)), Vector3(1.0, 1.2, 0.8), false, {"arm": 3.2})
	p.t.thing("top", "Top of the pole", PowerJobs._by(f, Vector3(0, 11.2, -0.02)), Vector3(0.6, 0.7, 0.5), true)
	p.t.thing("wire", "High wire, %s" % p.g.pole_name(on), Transform3D(f.basis, p.g.on_pole(on, Vector3(0, 11.9, -0.13))), Vector3(1.6, 0.35, 0.3), true)


# ---------------------------------------------------------------- what it looks like

static func balloon(k: Dictionary) -> void:
	# Half empty: a crumpled pillow of foil, a tail of it, and the ribbon.
	Hardware.tube(k, "bare", [Vector3(-0.06, 0.30, 0.02), Vector3(0.02, 0.22, 0.0), Vector3(0.10, 0.02, -0.03), Vector3(0.06, -0.18, 0.02), Vector3(0.0, -0.30, 0.0)], [0.03, 0.17, 0.24, 0.15, 0.015], 9)
	Hardware.tube(k, "red", [Vector3(-0.02, 0.10, -0.12), Vector3(0.12, 0.0, -0.17), Vector3(0.10, -0.08, -0.14)], [0.05, 0.13, 0.04], 7)
	Hardware.tube(k, "bare", [Vector3(0.0, 0.44, 0.0), Vector3(-0.30, 0.47, 0.03), Vector3(-0.55, 0.42, 0.0)], [0.02, 0.035, 0.01], 5)
	Hardware.tube(k, "red", [Vector3(0, -0.30, 0), Vector3(0.10, -0.62, 0.06), Vector3(-0.04, -0.95, 0.0), Vector3(0.07, -1.35, 0.05)], [0.006, 0.006, 0.006, 0.006], 4)


static func charred(k: Dictionary, hot: bool) -> void:
	Hardware.tube(k, "dull", [Vector3(0, 10.75, 0), Vector3(0, 11.0, 0), Vector3(0, 11.5, 0), Vector3(0, 11.77, 0)], [0.116, 0.124, 0.121, 0.112], 10)
	if hot:
		# Embers all the way round, and tongues of fire that show against a bright sky, where the soft ones do not.
		for i in 14:
			var a := i * 2.4
			var y := 10.85 + fmod(i * 0.37, 0.85)
			var o := Vector3(sin(a), 0, -cos(a)) * 0.118
			Hardware.tube(k, "ember", [o + Vector3(0, y - 0.09, 0), o + Vector3(0.012, y, 0), o + Vector3(0, y + 0.08, 0)], [0.006, 0.028, 0.006], 5)
		for i in 6:
			var a := i * 1.05
			var o := Vector3(sin(a), 0, -cos(a)) * 0.13
			var y := 11.2 + fmod(i * 0.23, 0.5)
			Hardware.tube(k, "ember", [o + Vector3(0, y, 0), o * 1.35 + Vector3(0, y + 0.16, 0), o * 0.9 + Vector3(0, y + 0.42, 0), o * 0.5 + Vector3(0, y + 0.62 + 0.12 * (i % 3), 0)], [0.02, 0.075, 0.045, 0.004], 6)


static func pin(k: Dictionary) -> void:
	Hardware.box(k, "galv", Transform3D(Basis.IDENTITY, Vector3(0, 11.6, -0.13)), Vector3(0.03, 0.17, 0.012))
	Hardware.tube(k, "white", [Vector3(0, 11.80, -0.135), Vector3(0, 11.84, -0.135), Vector3(0, 11.90, -0.135), Vector3(0, 11.965, -0.135)], [0.03, 0.082, 0.078, 0.035], 14)
