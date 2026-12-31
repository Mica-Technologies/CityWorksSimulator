extends Node3D
## Every shader that the front page and the squares around it need is in shaders/ready, where the start prepares them one at a
## time and an export bakes them. One that is missing makes the first start stand still while it is made.
##   godot --headless --path game res://scenes/ready_test.tscn -- --test --map=merrimack
## --write=1 puts in what is missing, and --seed= goes to other front pages, of which there are many. Needs no window: it goes by the materials, not by what is drawn.

const HOME := "res://shaders/ready"
## What tells one of the engine's own materials from another, as BaseMaterial3D.MaterialKey has it. Numbers and pictures don't count.
const KEY := ["texture_filter", "detail_uv_layer", "transparency", "alpha_antialiasing_mode", "shading_mode", "blend_mode", "depth_draw_mode", "depth_test", "cull_mode",
	"diffuse_mode", "specular_mode", "billboard_mode", "detail_blend_mode", "roughness_texture_channel", "emission_operator", "distance_fade_mode",
	"stencil_mode", "stencil_flags", "stencil_compare", "stencil_reference", "heightmap_deep_parallax", "grow", "proximity_fade_enabled"]

var found := {}                     # key: a material
var where := {}                     # key: the first node that has it


func _ready() -> void:
	Dice.again(int(GameState.args.get("seed", "1")))
	var main: Node3D = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	var game: Game = null
	while game == null or not game.ready_:
		await get_tree().process_frame
		for n in main.get_children():
			if n is Game:
				game = n
	for i in 20:
		await get_tree().process_frame
	# The three front pages are at different places and hours.
	for scene: String in TitleView.SCENES:
		game._scene = scene
		await game._stage()
		for i in 40:
			await get_tree().process_frame
		_look(get_tree().root)
	var have := {}
	for f in ResourceLoader.list_directory(HOME):
		if f.get_extension() in ["tres", "material"]:
			have[key(load(HOME.path_join(f)))] = f
	var missing := found.keys().filter(func(k: String) -> bool: return not have.has(k))
	if GameState.args.has("write"):
		for k: String in missing:
			_write(k)
		_others()
		print("%d written, %d were there" % [missing.size(), have.size()])
		get_tree().quit()
		return
	for dir: String in ["res://shaders", "res://shaders/life"]:
		for f in ResourceLoader.list_directory(dir):
			if f.get_extension() == "gdshader" and not ResourceLoader.exists(HOME.path_join(f.get_basename() + ".tres")) and not ResourceLoader.exists(HOME.path_join("later/%s.tres" % f.get_basename())):
				missing.append(f)
				where[f] = "a file in shaders"
	for k: String in missing:
		print("FAIL  not in shaders/ready: %s (%s)" % [k, where[k]])
	print("ready: %d shaders needed, %d there, %d missing" % [found.size(), have.size(), missing.size()])
	if not missing.is_empty():
		print("Put them in with: godot --headless --path game res://scenes/ready_test.tscn -- --test --write=1 --map=%s" % GameState.map_id)
	get_tree().quit(1 if not missing.is_empty() else 0)


static func key(m: Material) -> String:
	if m is ShaderMaterial:
		var s: Shader = (m as ShaderMaterial).shader
		return "" if s == null else (s.resource_path if s.resource_path != "" and not "::" in s.resource_path else "code %d" % s.code.hash())
	if m is ParticleProcessMaterial:
		return "particles " + ",".join(_set_ones(m, func(_n: String, t: int) -> bool: return t in [TYPE_BOOL, TYPE_INT]))
	if m is BaseMaterial3D:
		return "%s %s" % ["orm" if m is ORMMaterial3D else "own", ",".join(_set_ones(m, func(n: String, t: int) -> bool: return n in KEY or t == TYPE_BOOL and n != "resource_local_to_scene"))]
	return ""


## The properties that count and are not as they are in a new one.
static func _set_ones(m: Material, counts: Callable) -> Array:
	var fresh: Material = ClassDB.instantiate(m.get_class())
	var l := []
	for p in m.get_property_list():
		if p.usage & PROPERTY_USAGE_STORAGE and counts.call(p.name, p.type) and p.name != "render_priority" and m.get(p.name) != fresh.get(p.name):
			l.append("%s=%s" % [p.name, m.get(p.name)])
	return l


func _add(m: Material, n: Node) -> void:
	while m:
		var k := key(m)
		if k == "" or found.has(k):
			return
		found[k] = m
		where[k] = "%s %s" % [n.get_path(), n.get_class()]
		m = m.next_pass


func _mesh(m: Mesh, n: Node) -> void:
	if m:
		for i in m.get_surface_count():
			_add(m.surface_get_material(i), n)


func _look(n: Node) -> void:
	if n is GeometryInstance3D:
		_add(n.material_override, n)
		_add(n.material_overlay, n)
	if n is MeshInstance3D and n.mesh:
		_mesh(n.mesh, n)
		for i in n.get_surface_override_material_count():
			_add(n.get_surface_override_material(i), n)
	elif n is MultiMeshInstance3D and n.multimesh:
		_mesh(n.multimesh.mesh, n)
	elif n is GPUParticles3D:
		_add(n.process_material, n)
		for i in n.draw_passes:
			_mesh(n.get_draw_pass_mesh(i), n)
	elif n is CPUParticles3D:
		_mesh(n.mesh, n)
	elif n is Label3D or n is Sprite3D:
		_add(_flat(n), n)
	elif n is WorldEnvironment and n.environment and n.environment.sky:
		_add(n.environment.sky.sky_material, n)
	for c in n.get_children(true):
		_look(c)


## What the engine makes for words and pictures out in the world: see StandardMaterial3D::get_material_for_2d.
static func _flat(n: Node3D) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL if n.shaded else BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = [BaseMaterial3D.TRANSPARENCY_ALPHA, BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR, BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS, BaseMaterial3D.TRANSPARENCY_ALPHA_HASH][n.alpha_cut]
	m.cull_mode = BaseMaterial3D.CULL_DISABLED if n.double_sided else BaseMaterial3D.CULL_BACK
	m.vertex_color_is_srgb = true
	m.vertex_color_use_as_albedo = true
	m.no_depth_test = n.no_depth_test
	m.fixed_size = n.fixed_size
	m.alpha_antialiasing_mode = n.alpha_antialiasing_mode
	m.texture_filter = n.texture_filter
	if n.billboard != BaseMaterial3D.BILLBOARD_DISABLED:
		m.billboard_keep_scale = true
		m.billboard_mode = n.billboard
	return m


## Only what tells it from others: no pictures, no numbers.
func _write(k: String) -> void:
	var m: Material = found[k]
	var bare: Material = ClassDB.instantiate(m.get_class())
	var name_ := ""
	if m is ShaderMaterial:
		(bare as ShaderMaterial).shader = (m as ShaderMaterial).shader
		name_ = k.get_file().get_basename() if k.begins_with("res://") else k.replace(" ", "_")
	else:
		var fresh: Material = ClassDB.instantiate(m.get_class())
		for p in m.get_property_list():
			if p.usage & PROPERTY_USAGE_STORAGE and (p.name in KEY or p.type == TYPE_BOOL or m is ParticleProcessMaterial and p.type == TYPE_INT) and p.name != "render_priority" and m.get(p.name) != fresh.get(p.name):
				bare.set(p.name, m.get(p.name))
		name_ = "%s_%s" % ["particles" if m is ParticleProcessMaterial else "own", k.md5_text().left(8)]
	DirAccess.make_dir_recursive_absolute(HOME)
	var e := ResourceSaver.save(bare, HOME.path_join(name_ + ".tres"))
	if e != OK or key(bare) != k:
		print("FAIL  %s came out as %s (%d)" % [k, key(bare), e])


## The rest of the game's shaders go into a folder of their own. The start leaves those alone, but an export bakes them as well,
## and it only sees what a material in a file wears.
func _others() -> void:
	DirAccess.make_dir_recursive_absolute(HOME.path_join("later"))
	for dir: String in ["res://shaders", "res://shaders/life"]:
		for f in ResourceLoader.list_directory(dir):
			var to := f.get_basename() + ".tres"
			if f.get_extension() == "gdshader" and not ResourceLoader.exists(HOME.path_join(to)):
				var m := ShaderMaterial.new()
				m.shader = load(dir.path_join(f))
				ResourceSaver.save(m, HOME.path_join("later").path_join(to))
