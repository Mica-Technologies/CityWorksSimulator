class_name CellWorld
extends RadioWorld
## The phone carrier's network as it stands in the city: its towers with the way up to each, and the small cells
## on the street lights. What the network does, every phone in the city shows in its bars.

var cells := {}                     # id -> SmallCell
var _was := {}
var _asked := 0
var _said := {}


## The carrier's name on this map.
static func carrier() -> String:
	return Maps.agency("cell", "The phone company")


func _init() -> void:
	net = CellNet.new()
	trade_id = "cell"


func setup(g: Game) -> void:
	game = g
	ready_ = net.setup(game.main.map.dir)
	if not ready_:
		return
	for s in net.sites:
		Boot.breathe()
		var a := CellArt.stand(net as CellNet, s.id)
		add_child(a)
		sites[s.id] = a
		var l := SiteArt.LOT + 1.5
		if not a._bare():
			game.main.world.grass.bare.append(Rect2(s.pos.x - l, s.pos.z - l, l * 2.0, l * 2.0))
			var way := _way(a)
			game.main.world.grass.bare.append(Rect2(Vector2(way[0].x, way[0].z), Vector2.ZERO).expand(Vector2(way[1].x, way[1].z)).grow(TRACK + 0.3))
	for r: Dictionary in (net as CellNet).small:
		var c := SmallCell.on(r)
		add_child(c)
		cells[r.id] = c
	wake(false)


func wake(on: bool) -> void:
	super(on)
	for c: SmallCell in cells.values():
		for u: Usable in c.uses.values():
			u.collision_layer = Usable.LAYER if on else 0


## What a phone has at a place: {bars, dbm, site, sector}. It holds for half a second.
func phone(at: Vector3) -> Dictionary:
	if not ready_:
		return {"bars": 4, "dbm": -70.0, "site": "", "sector": ""}
	var now := Time.get_ticks_msec()
	if _said.is_empty() or now - _asked > 500 or _said.at.distance_to(at) > 3.0:
		_asked = now
		_said = (net as CellNet).phone(at)
		_said.at = at
	return _said


func shared(name_: String) -> Array:
	return [[name_ + ".sites", _parts, _part, false, like, _part_fits], [name_ + ".small", _odd_cells, _cell_to, false, Callable(),
		func(k: Variant, v: Variant) -> bool: return cells.has(k) and (v == null or v is Array and v.size() == 3 and v.all(Fit.yes))]]


func _odd_cells() -> Dictionary:
	var out := {}
	for k: String in cells:
		var c: SmallCell = cells[k]
		if not c.rec.breaker or not c.rec.modem or c.open:
			out[k] = [c.rec.breaker, c.rec.modem, c.open]
	return out


func _cell_to(k: String, v: Variant) -> void:
	if not cells.has(k):
		return
	var c: SmallCell = cells[k]
	c.rec.breaker = v == null or v[0]
	c.rec.modem = v == null or v[1]
	c.open = v != null and v[2]
	c.refresh()


func _process(delta: float) -> void:
	if not ready_ or not game.started:
		return
	# Twice a second, by all the time that has gone by: a slow computer must not slow the network down.
	_t += delta
	if _t < 0.5:
		return
	var dt := _t
	_t = 0.0
	if _awake:
		net.tick(dt, game.signals.clock / 3600.0)
	for id: String in sites:
		ground_work(id)


func ground_work(id: String) -> bool:
	return true if sites[id].site.kind == "water" else super(id)


## The nearest place to stop for something that is not behind a gate of ours.
func parking(id: String) -> Array:
	if cells.has(id):
		return game.kerbside(entrance(id))
	if sites[id].site.kind != "water":
		return await super(id)
	return game.kerbside(entrance(id))


func entrance(id: String) -> Vector3:
	if cells.has(id):
		return (cells[id] as SmallCell).to_global(Vector3(0, 0.2, -1.3))
	if sites[id].site.kind == "water":
		return sites[id].to_global(Vector3(3.9, 0.2, -3.2))
	return super(id)


## What people call a place: its site, or the street the small cell stands on.
func title(id: String) -> String:
	return "%s cell site" % net.site(id).title if sites.has(id) else "Small cell %s, %s" % [id.trim_prefix("s"), cells[id].rec.street]
