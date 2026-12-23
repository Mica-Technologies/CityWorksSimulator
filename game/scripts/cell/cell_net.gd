class_name CellNet
extends RadioNet
## The phone carrier's network: its towers, the small cells on street lights, and what a phone gets of them
## anywhere in the city. The ground and what is built on it come from the city's radio map.

const EIRP := 20.0                  # what each tone of a sector leaves with (33 dBm), less what a hand and a pocket take (13 dB)
const BARS := [-118.0, -108.0, -98.0, -87.0]

var small: Array = []               # {id, street, at, front, pole, breaker, modem}


func setup(dir: String) -> bool:
	var path := dir.path_join("cell.json")
	if not super(dir) or not FileAccess.file_exists(path):
		return false
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	sites.clear()
	repeaters.clear()
	for s: Dictionary in d.sites:
		sites.append(CellSite.of(s, sites.size() + 1))
	for s: Dictionary in d.small:
		small.append({"id": s.id, "street": s.street, "at": Vector3(s.p[0], s.p[1], s.p[2]), "front": Vector3(s.f[0], 0, s.f[1]), "pole": s.pole, "breaker": true, "modem": true})
	return true


func cell(id: String) -> CellSite:
	return site(id) as CellSite


func small_cell(id: String) -> Dictionary:
	for s: Dictionary in small:
		if s.id == id:
			return s
	return {}


func tick(delta: float, time_of_day := -1.0) -> void:
	if time_of_day >= 0.0:
		hour = time_of_day
	for s in sites:
		s.tick(delta)


func refresh() -> void:
	pass


## The best there is at a place: {dbm, bars, site, sector}. `site` is "" for a small cell.
func phone(pos: Vector3) -> Dictionary:
	var best := {"dbm": -200.0, "bars": 0, "site": "", "sector": ""}
	for q in sites:
		var s := q as CellSite
		var dx := pos.x - s.pos.x
		var dz := pos.z - s.pos.z
		var far := sqrt(dx * dx + dz * dz)
		if far > 7000.0 or not s.linked():
			continue
		var loss := path_loss(s, pos)
		var way := rad_to_deg(atan2(dx, -dz))
		var under := rad_to_deg(atan2(s.pos.y + s.tower - pos.y, maxf(far, 1.0)))
		for k: String in CellSite.SECTORS:
			var down := s.down(k)
			if down > 100.0:
				continue
			var c: Dictionary = s.rec.sectors[k]
			var side := absf(wrapf(way - float(c.plan) - float(c.swing), -180.0, 180.0))
			var tip := under - float(c.plan_tilt) - float(c.tilt)
			var dbm := EIRP - loss - down - minf(12.0 * pow(side / 68.0, 2.0), 25.0) - minf(12.0 * pow(tip / 9.0, 2.0), 18.0)
			if dbm > best.dbm:
				best = {"dbm": dbm, "bars": 0, "site": s.id, "sector": k}
	for s: Dictionary in small:
		if s.breaker and s.modem:
			var d := maxf(pos.distance_to(s.at), 8.0)
			var dbm := -52.0 - 34.0 * log(d / 10.0) / log(10.0)
			if d < 400.0 and dbm > best.dbm:
				best = {"dbm": dbm, "bars": 0, "site": "", "sector": s.id}
	for b: float in BARS:
		best.bars += 1 if best.dbm > b else 0
	return best
