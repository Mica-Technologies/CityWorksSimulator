extends Node3D
## Pictures of what the trades work with, on sheets of small ones: --sheet=<name>,<name> (see SHEETS) or --items=<item>,<item>.
## An item is <source>:<name>, from power, loop, water, stock, model (with its size), device or street (out of the built map).
##   godot --path game res://scenes/trade_shots.tscn -- --test --sheet=power
## --way=<x>/<y>/<z> is where it is seen from, --at=<x>/<y>/<z>/<radius> what part of it.
## They land in .tmp/a as trade_<sheet>.jpg, and the triangles of each item are printed.

const SHEETS := {
	"power": ["power:light_cabinet:true", "power:hand_box:true", "power:hand_box:false", "power:recloser_panel", "power:house_meter:true", "power:house_meter:false", "power:gauge_panel", "power:fan:true",
		"power:pad_open:false", "power:pad_open:true", "power:elbow:true:0.5", "power:flag:true", "power:thumper", "power:blower", "power:barrier", "power:vault",
		"loop:gear_open", "loop:fuse:false", "loop:dial:true", "loop:pit", "loop:digger:true", "street:pad_one", "street:pad_three", "street:substation"],
	"water": ["water:gauge", "water:wrench", "water:coupling", "water:diffuser", "water:key", "water:torn", "water:pit_lid", "water:box_lid", "water:curb_lid",
		"stock:water_meters:5", "stock:keys:2.6", "stock:fittings:8", "stock:valve_boxes:12", "stock:manholes:3", "street:manhole", "street:basin",
		"street:park_meter", "street:park_station", "street:park_post", "street:mailbox", "street:bin", "street:bench", "street:shelter", "street:bike_post"],
	"yard": ["stock:meters:1.3:1.0", "stock:padmount:1.25:1.1:1.1", "stock:outdoor_cabinet:0.8:1.8:0.8", "stock:generator:2.6", "stock:radio_rack:2.1", "stock:charger:6", "stock:test_rack:1.9", "stock:cavities:4",
		"stock:panels:5:2.4", "stock:radios:4", "stock:bottles:1.6", "stock:bunkers:2", "stock:tool_wall:3.0", "stock:hose_hang:8:3.4", "stock:gas_bottles:4", "stock:toolbox:red",
		"stock:roller", "stock:plate", "stock:lutes:2.6", "stock:tack", "stock:saw", "stock:spreader:3.2", "stock:drum:red", "stock:shelter:3.0:2.7:2.2"],
	"safety": ["device:panel_vx", "device:remote_annunciator", "device:beacon_red", "device:water_motor_gong", "device:sprinkler_alarm_valve", "device:osy_gate_valve", "device:fdc_brass", "device:fire_extinguisher_abc",
		"device:extinguisher_cabinet_steel", "device:fire_hose_cabinet", "device:c49_horn_red", "device:smoke_trivant", "device:heat_ts56", "device:c49_hornstrobe_red", "device:c49_speakerstrobe_white", "device:pull_crossbar",
		"device:sprinkler_pendant_chrome", "device:emergency_light_twin_head_white", "device:exit_edge_green", "device:exit_box_red", "device:pull_wedgeline", "device:fire_extinguisher_k", "device:exit_sign_diecast", "device:fire_extinguisher_co2"],
	"rooms": ["model:workbench:1.8:0.95:0.7", "model:tool_chest:1.0:1.2:0.5", "model:compressor:1.2:1.3:0.6", "model:test_board:1.8:1.9:0.3", "model:turnout_rack:2.4:2.0:0.6", "model:hose_rack:2.0:2.0:0.6", "model:tank:1.0:2.0:1.0", "model:flammables:1.1:1.6:0.5",
		"model:panelboard:0.6:0.9:0.15", "model:server_rack:0.7:2.0:0.9", "model:lockers:1.8:1.8:0.45", "model:kiosk:0.6:1.7:0.5", "model:gurney:0.7:1.0:2.0", "model:headwall:2.0:1.6:0.2", "model:hospital_bed:1.0:1.1:2.1", "model:iv_pole:0.5:1.9:0.5",
		"model:stove:0.76:1.2:0.65", "model:bunk:1.0:1.7:2.0", "model:drums:1.2:0.9:1.2", "model:forklift:1.2:2.1:2.4", "model:vending:0.95:1.85:0.8", "model:shop_tool:0.9:1.6:0.8", "model:operating_table:0.7:1.0:2.0", "model:nurse_station:2.6:1.1:0.9"],
}

const TILE := Vector2i(400, 300)

var cam := Camera3D.new()
var _stock: ShaderMaterial


func _ready() -> void:
	get_window().size = TILE * 2
	var sky := SkyDome.new()
	Mats.setup()
	add_child(sky)
	sky.hour = float(GameState.args.get("hour", "15.0"))
	sky.settle()
	var g := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(120, 120)
	g.mesh = pm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.16, 0.16, 0.165)
	m.roughness = 0.93
	g.material_override = m
	add_child(g)
	cam.near = 0.01
	cam.attributes = sky.lens
	add_child(cam)
	cam.current = true
	if GameState.args.has("items"):
		await _sheet(String(GameState.args.get("name", "items")), Array(String(GameState.args.items).split(",")))
	else:
		for s: String in String(GameState.args.get("sheet", "power")).split(","):
			await _sheet(s, SHEETS[s])
	get_tree().quit()


func _sheet(name_: String, items: Array) -> void:
	var wide := mini(int(GameState.args.get("wide", "6")), items.size())
	var big := Image.create(TILE.x * wide, TILE.y * ceili(items.size() / float(wide)), false, Image.FORMAT_RGB8)
	for i in items.size():
		var n := _item(items[i])
		if n == null:
			print("no ", items[i])
			continue
		add_child(n)
		var box := AABB()
		var tris := 0
		var draws := 0
		for mi: MeshInstance3D in [n] + n.find_children("*", "MeshInstance3D", true, false):
			if mi.mesh:
				var b := mi.transform * mi.mesh.get_aabb()
				box = b if box.size == Vector3.ZERO else box.merge(b)
				draws += mi.mesh.get_surface_count()
				for s in mi.mesh.get_surface_count():
					var a := mi.mesh.surface_get_arrays(s)
					tris += (a[Mesh.ARRAY_INDEX].size() if a[Mesh.ARRAY_INDEX] else a[Mesh.ARRAY_VERTEX].size()) / 3
		print("%s: %d triangles, %d draws, %s" % [items[i], tris, draws, box.size.snapped(Vector3.ONE * 0.01)])
		var r := maxf(box.size.length() / 2.0, 0.03)
		var up := maxf(0.02 - box.position.y, 0.0) + (0.0 if box.size.y > 0.5 or not String(items[i]).begins_with("device") else 1.4)
		n.position.y += up
		var c := box.get_center() + Vector3.UP * up
		var way := Vector3(-0.42, 0.32 if box.size.y > 0.15 * r else 0.9, -1.0).normalized()
		if GameState.args.has("way"):
			var q := String(GameState.args.way).split_floats("/")
			way = Vector3(q[0], q[1], q[2]).normalized()
		if GameState.args.has("at"):
			var q := String(GameState.args.at).split_floats("/")
			c = Vector3(q[0], q[1] + up, q[2])
			r = q[3]
		cam.fov = 30.0
		cam.look_at_from_position(c + way * r * 3.4 / float(GameState.args.get("zoom", "1")), c)
		for f in 12:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var pic := get_viewport().get_texture().get_image()
		pic.convert(Image.FORMAT_RGB8)
		pic.resize(TILE.x, TILE.y, Image.INTERPOLATE_LANCZOS)
		big.blit_rect(pic, Rect2i(Vector2i.ZERO, TILE), Vector2i(i % wide, i / wide) * TILE)
		n.queue_free()
		await get_tree().process_frame
	big.save_jpg("res://../.tmp/a/trade_%s.jpg" % name_, 0.88)


func _item(what: String) -> MeshInstance3D:
	var a := what.split(":")
	var rest := []
	for q: String in a.slice(2):
		rest.append(q == "true" if q in ["true", "false"] else float(q) if q.is_valid_float() else q)
	var mi := MeshInstance3D.new()
	match a[0]:
		"power", "loop":
			var kit := {}
			Callable(PowerModels if a[0] == "power" else LoopModels, a[1]).callv([kit] + rest)
			mi.mesh = GearCloseup.finish(kit)
		"water":
			mi.mesh = Callable(HydrantGear, a[1]).call()
		"stock":
			mi.mesh = Stock.piece(":".join(a.slice(1))).whole()
			_stocked(mi)
		"model":
			var k := StockKit.new()
			k.model(a[1], Vector3(rest[0], rest[1], rest[2]))
			mi.mesh = k.whole()
			_stocked(mi)
		"device":
			mi.mesh = Catalogue.mesh(a[1])
		"street" when a[1] in GearCloseup.SIZES:
			mi.mesh = GearCloseup.shut(a[1])
		"bag":
			mi.mesh = Ambulance.bag(a[1])
		"dig" when a[1] == "meter":
			var hole := PlaneMesh.new()
			hole.size = Vector2(0.5, 0.5)
			var m := ShaderMaterial.new()
			m.shader = load("res://shaders/pit.gdshader")
			for q: Array in [["half_size", Vector2(0.24, 0.24)], ["depth", 0.7], ["pipe_r", 0.05], ["pipe_y", 0.42], ["pipe_color", Color(0.45, 0.24, 0.07)], ["crack", 0.0], ["meter", true]]:
				m.set_shader_parameter(q[0], q[1])
			hole.material = m
			mi.mesh = hole
		"dig":
			mi.mesh = DigCloseup.patch() if a[1] == "patch" else DigCloseup.heap(Vector3(0.78, 0.80, 1.22))
		"street" when a[1] in StopShape.KINDS:
			mi.mesh = StopShape.of(a[1], false, Maps.find(GameState.args.get("map", "merrimack")))
		"street" when a[1] in StreetShape.KINDS:
			mi.mesh = StreetShape.of(a[1])
		"street":
			var dir := "res://maps/%s" % GameState.args.get("map", "merrimack")
			var net: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir + "/world.json"))
			if not net.prefabs.has(a[1]):
				return null
			var f := FileAccess.open(dir + "/prefabs.bin", FileAccess.READ)
			f.seek(int(net.prefabs[a[1]][0]))
			mi.mesh = PackFile.open(f.get_buffer(int(net.prefabs[a[1]][1]))).mesh([], {})
	return mi if mi.mesh and mi.mesh.get_surface_count() > 0 else null


func _stocked(mi: MeshInstance3D) -> void:
	if _stock == null:
		_stock = ShaderMaterial.new()
		_stock.shader = load("res://shaders/stock.gdshader")
	mi.material_override = _stock
