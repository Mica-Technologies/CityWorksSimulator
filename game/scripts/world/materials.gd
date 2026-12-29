class_name Mats
extends RefCounted
## The materials the world is drawn with, by the names the world builder uses, and the textures made
## in code that they share.

static var _m := {}


## Made once, before anything is loaded: the noise every surface shares and the leaf cut-outs.
static func setup() -> void:
	if _m.has("asphalt"):
		return
	RenderingServer.global_shader_parameter_set("noise_tex", _noise())
	RenderingServer.global_shader_parameter_set("noise_n", _relief())
	for k in [["asphalt", 0], ["concrete", 1], ["kerb", 2], ["grass", 3], ["ground", 4], ["tactile", 5]]:
		var m := _shader("land")
		m.set_shader_parameter("kind", k[1])
		_m[k[0]] = m
	for k in [["lot_asphalt", 0], ["lot_concrete", 1], ["lot_grass", 3]]:
		var m := _shader("land")
		m.set_shader_parameter("kind", k[1])
		m.set_shader_parameter("placed", true)
		_m[k[0]] = m
	_m.paint_white = _shader("paint")
	_m.paint_yellow = _shader("paint")
	_m.paint_yellow.set_shader_parameter("color", Color(0.90, 0.56, 0.05))
	# Under the white lines, whatever order they are drawn in.
	_m.paint_green = _shader("paint")
	_m.paint_green.set_shader_parameter("color", Color("469655"))
	_m.paint_green.render_priority = -1
	_m.paint_blue = _shader("paint")
	_m.paint_blue.set_shader_parameter("color", Color(0.02, 0.17, 0.46))
	_m.sealant = _shader("paint")
	_m.sealant.set_shader_parameter("color", Color(0.022, 0.022, 0.024))
	for k in ["facade", "water", "metro", "lamp", "canopy", "flat", "leaf", "bark", "mountain"]:
		_m[k] = _shader(k)
	_m.house = _shader("flat")
	_m.house.set_shader_parameter("siding", true)
	_m.leaf.set_shader_parameter("leaf_tex", _leaves(false))
	_m.leaf.set_shader_parameter("pine_tex", _leaves(true))
	_m.wire = _shader("wire")
	var s := StandardMaterial3D.new()
	s.albedo_texture = _stop_sign()
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	s.roughness = 0.45
	_m.sign = s
	# Its picture comes with the map: see parking_signs.
	var p := StandardMaterial3D.new()
	p.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	p.roughness = 0.5
	_m.parking = p


## The faces of a map's parking signs, one picture for all of them. A map without parking has none.
static func parking_signs(dir: String) -> void:
	var file := dir.path_join("parking.png")
	var im := Image.load_from_file(file) if FileAccess.file_exists(file) else null
	if im:
		im.generate_mipmaps()
	(_m.parking as StandardMaterial3D).albedo_texture = ImageTexture.create_from_image(im) if im else null


## The ground and the houses as they are where the map is. For every map that is opened: the materials are the same ones.
static func dress() -> void:
	var dry: float = Scenery.look().dry
	for k in ["asphalt", "concrete", "kerb", "grass", "ground", "lot_asphalt", "lot_concrete", "lot_grass", "canopy", "leaf"]:
		_m[k].set_shader_parameter("dry", dry)
	_m.house.set_shader_parameter("plaster", dry > 0.0)


static func of(name: String) -> Material:
	return _m.get(name, _m.flat)


static func _shader(name: String) -> ShaderMaterial:
	Boot.breathe()
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/%s.gdshader" % name)
	return m


static func _noise() -> ImageTexture:
	const N := 512
	var parts: Array[Image] = []
	for spec: Array in [[FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.012, 5], [FastNoiseLite.TYPE_VALUE, 0.32, 3], [FastNoiseLite.TYPE_CELLULAR, 0.03, 1], [FastNoiseLite.TYPE_PERLIN, 0.05, 3]]:
		var f := FastNoiseLite.new()
		f.seed = 7 + parts.size()
		f.noise_type = spec[0]
		f.frequency = spec[1]
		f.fractal_type = FastNoiseLite.FRACTAL_FBM if spec[2] > 1 else FastNoiseLite.FRACTAL_NONE
		f.fractal_octaves = spec[2]
		f.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
		var im := f.get_seamless_image(N, N, false, false, 0.12, true)
		im.convert(Image.FORMAT_L8)
		parts.append(im)
		Boot.breathe()
	var data := PackedByteArray()
	data.resize(N * N * 4)
	var d: Array[PackedByteArray] = []
	for im in parts:
		d.append(im.get_data())
	for i in N * N:
		data[i * 4] = d[0][i]
		data[i * 4 + 1] = d[1][i]
		data[i * 4 + 2] = d[2][i]
		data[i * 4 + 3] = d[3][i]
	var out := Image.create_from_data(N, N, false, Image.FORMAT_RGBA8, data)
	out.generate_mipmaps()
	return ImageTexture.create_from_image(out)


## Slopes of two reliefs, for surfaces seen up close: packed stones, and soft lumps.
static func _relief() -> ImageTexture:
	const N := 512
	var h: Array[PackedByteArray] = []
	for spec: Array in [[FastNoiseLite.TYPE_CELLULAR, 0.055, 2], [FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.02, 4]]:
		var f := FastNoiseLite.new()
		f.seed = 21
		f.noise_type = spec[0]
		f.frequency = spec[1]
		f.fractal_octaves = spec[2]
		f.cellular_return_type = FastNoiseLite.RETURN_DISTANCE
		var im := f.get_seamless_image(N, N, true, false, 0.12, true)
		im.convert(Image.FORMAT_L8)
		h.append(im.get_data())
		Boot.breathe()
	var data := PackedByteArray()
	data.resize(N * N * 4)
	for y in N:
		Boot.breathe()
		for x in N:
			var i := y * N + x
			var r := y * N + (x + 1) % N
			var d := ((y + 1) % N) * N + x
			for k in 2:
				data[i * 4 + k * 2] = clampi(128 + (h[k][i] - h[k][r]) * (5 if k == 0 else 14), 0, 255)
				data[i * 4 + k * 2 + 1] = clampi(128 + (h[k][i] - h[k][d]) * (5 if k == 0 else 14), 0, 255)
	var out := Image.create_from_data(N, N, false, Image.FORMAT_RGBA8, data)
	out.generate_mipmaps()
	return ImageTexture.create_from_image(out)


## A card of leaves (or of pine needles along a bough): white shapes, shaded, with holes between.
static func _leaves(pine: bool) -> ImageTexture:
	const N := 512
	var im := Image.create(N, N, false, Image.FORMAT_RGBA8)
	im.fill(Color(0.5, 0.5, 0.5, 0.0))
	var r := RandomNumberGenerator.new()
	r.seed = 4
	if pine:
		for k in 1500:
			Boot.breathe()
			var y := r.randf_range(0.02, 0.98)
			var w := 0.06 + 0.42 * y
			var x := 0.5 + r.randf_range(-w, w)
			var a := Vector2(x - 0.5, 0.35 + 0.3 * r.randf()).normalized()
			var c := r.randf_range(0.25, 0.75)
			for t in 34:
				var p := Vector2(x, y) * N + a * t * 1.1
				for o in 2:
					var q := Vector2i(int(p.x) + o, int(p.y))
					if q.x >= 0 and q.y >= 0 and q.x < N and q.y < N:
						im.set_pixelv(q, Color(c, c, c, 1.0))
	else:
		for k in 2100:
			Boot.breathe()
			var at := Vector2(r.randf_range(-1, 1), r.randf_range(-1, 1))
			if at.length() > 0.96:
				continue
			var p := (at * 0.46 + Vector2(0.5, 0.5)) * N
			var ang := r.randf() * TAU
			var l := r.randf_range(5.0, 9.0)
			var c := r.randf_range(0.25, 0.8)
			for y in range(-int(l), int(l) + 1):
				for x in range(-int(l), int(l) + 1):
					var q := Vector2(x, y).rotated(ang)
					var w := l * 0.46 * (1.0 - pow(absf(q.y) / l, 1.8))
					if absf(q.x) < w:
						var i := Vector2i(p) + Vector2i(x, y)
						if i.x >= 0 and i.y >= 0 and i.x < N and i.y < N:
							var v := c * (0.75 if absf(q.x) < 0.8 else 1.0)
							im.set_pixelv(i, Color(v, v, v, 1.0))
	im.generate_mipmaps()
	# Mipmaps thin a cut-out away: keep the same share of it covered at every size.
	return ImageTexture.create_from_image(im)


static func _stop_sign() -> ImageTexture:
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="256" height="256" viewBox="0 0 256 256"><rect width="256" height="256" fill="#f4f4f0"/><path d="M80 14h96l66 66v96l-66 66H80l-66-66V80z" fill="#b01217"/><g fill="none" stroke="#f6f6f2" stroke-width="13"><path d="M81 103c-4-8-10-11-17-11-9 0-16 5-16 14 0 20 35 12 35 34 0 10-8 17-19 17-9 0-16-4-20-12"/><path d="M92 97h42M113 97v66"/><rect x="142" y="97" width="28" height="60" rx="12"/><path d="M188 163V98h13c10 0 16 6 16 15s-6 16-16 16h-13"/></g></svg>'
	var im := Image.new()
	im.load_svg_from_string(svg, 1.0)
	im.generate_mipmaps()
	return ImageTexture.create_from_image(im)


static var _grain: ImageTexture


## Blotchy roughness for galvanized steel and bare aluminium.
static func grain() -> ImageTexture:
	if _grain == null:
		var f := FastNoiseLite.new()
		f.noise_type = FastNoiseLite.TYPE_CELLULAR
		f.frequency = 0.05
		f.cellular_return_type = FastNoiseLite.RETURN_CELL_VALUE
		var im := f.get_seamless_image(256, 256)
		im.convert(Image.FORMAT_L8)
		for y in 256:
			for x in 256:
				var v := 0.72 + 0.28 * im.get_pixel(x, y).r
				im.set_pixel(x, y, Color(v, v, v))
		im.generate_mipmaps()
		_grain = ImageTexture.create_from_image(im)
	return _grain
