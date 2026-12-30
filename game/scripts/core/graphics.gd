class_name Graphics
extends RefCounted
## What the picture is made of: every graphics setting, the presets that set them together, and putting them to
## work on the renderer. The sky, the grass and the lamps read the settings that are theirs.

const PRESETS := ["Low", "Medium", "High", "Ultra"]
const CUSTOM := 4
const START := "user://start.cfg"      # see application/config/project_settings_override
const SAMPLES := "anti_aliasing/quality/msaa_3d"
## Each setting at each preset.
const LEVELS := {
	"g_shadows": [0, 1, 2, 3],
	"g_lamp_shadows": [0, 0, 1, 2],
	"g_ao": [0, 1, 2, 2],
	"g_bounce": [0, 0, 1, 2],
	"g_reflections": [0, 0, 1, 2],
	"g_haze": [0, 0, 1, 1],
	"g_halos": [0, 0, 1, 1],
	"g_grass": [0, 1, 2, 3],
	"g_ground": [0, 0, 1, 2],
	"g_clouds": [0, 1, 2, 3],
	"g_detail": [0, 1, 2, 2],
	"g_eye": [0, 1, 1, 1],
	"g_bloom": [0, 1, 1, 1],
	"g_aa": [1, 2, 4, 4],
	"view_chunks": [2, 3, 3, 4],
}
const AA := ["Off", "FXAA (fastest)", "SMAA", "MSAA 2x", "MSAA 4x + SMAA", "TAA"]
const VSYNC := ["Off", "On", "Adaptive", "Fast (newest picture)"]
const WINDOW := ["Window", "Borderless full screen", "Exclusive full screen"]
## Names for how large the picture is drawn, by one side of it.
const SCALES := [["Full", 1.0], ["Quality", 0.77], ["Balanced", 0.67], ["Performance", 0.5]]
const CAPS := [0, 30, 40, 48, 60, 72, 90, 120, 144, 165, 240]


## The ways of drawing at a lower resolution this computer can use.
static func upscalers() -> Array:
	var out := ["Plain", "AMD FSR 1", "AMD FSR 2"]
	if OS.get_name() == "macOS":
		out.append_array(["MetalFX", "MetalFX temporal"])
	return out


## The preset somebody means by its name or its number, or -1.
static func named(what: String) -> int:
	for p in PRESETS.size():
		if what.to_lower() == PRESETS[p].to_lower() or what == str(p):
			return p
	return -1


## Sets everything a preset covers.
static func choose(preset: int) -> void:
	GameState.quality = preset
	if preset < CUSTOM:
		for k: String in LEVELS:
			GameState.set(k, LEVELS[k][preset])


## Which preset the settings amount to.
static func matches() -> int:
	for p in PRESETS.size():
		if LEVELS.keys().all(func(k: String) -> bool: return int(GameState.get(k)) == LEVELS[k][p]):
			return p
	return CUSTOM


static func samples() -> Viewport.MSAA:
	var g := GameState
	return Viewport.MSAA_DISABLED if g.upscaler == 2 or g.upscaler == 4 else [Viewport.MSAA_DISABLED, Viewport.MSAA_DISABLED, Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X, Viewport.MSAA_DISABLED][g.g_aa]


## The renderer prepares how things are drawn before they are seen, but for one kind of edge smoothing only: the one in the project's settings as
## it starts. With another, all of it is made in the middle of a picture, which then takes long. So the one that is chosen is written
## where the engine finds it at the next start.
static func share() -> void:
	var c := ConfigFile.new()
	c.load(START)
	if c.get_value("rendering", SAMPLES, 0) != int(samples()):
		c.set_value("rendering", SAMPLES, int(samples()))
		c.save(START)


static func apply(vp: Viewport) -> void:
	var g := GameState
	var fsr2 := g.upscaler == 2 or g.upscaler == 4
	vp.msaa_3d = samples()
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED if fsr2 else [Viewport.SCREEN_SPACE_AA_DISABLED, Viewport.SCREEN_SPACE_AA_FXAA, Viewport.SCREEN_SPACE_AA_SMAA, Viewport.SCREEN_SPACE_AA_DISABLED, Viewport.SCREEN_SPACE_AA_SMAA, Viewport.SCREEN_SPACE_AA_DISABLED][g.g_aa]
	vp.use_taa = g.g_aa == 5 and not fsr2
	vp.scaling_3d_mode = [Viewport.SCALING_3D_MODE_BILINEAR, Viewport.SCALING_3D_MODE_FSR, Viewport.SCALING_3D_MODE_FSR2, Viewport.SCALING_3D_MODE_METALFX_SPATIAL, Viewport.SCALING_3D_MODE_METALFX_TEMPORAL][clampi(g.upscaler, 0, upscalers().size() - 1)]
	# The two that rebuild a larger picture cannot draw a smaller one.
	vp.scaling_3d_scale = g.render_scale if g.upscaler == 0 else minf(g.render_scale, 1.0)
	vp.fsr_sharpness = 2.0 * (1.0 - g.sharpness)
	# Textures as sharp as the picture will be, not as the smaller one that is drawn.
	vp.texture_mipmap_bias = log(minf(g.render_scale, 1.0)) / log(2.0)
	vp.use_debanding = true
	vp.mesh_lod_threshold = [3.0, 1.5, 1.0, 0.6][g.g_shadows]
	vp.positional_shadow_atlas_size = [0, 4096, 8192][g.g_lamp_shadows]
	RenderingServer.directional_shadow_atlas_set_size([2048, 4096, 6144, 8192][g.g_shadows], true)
	var soft: RenderingServer.ShadowQuality = [RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW, RenderingServer.SHADOW_QUALITY_SOFT_LOW, RenderingServer.SHADOW_QUALITY_SOFT_HIGH, RenderingServer.SHADOW_QUALITY_SOFT_ULTRA][g.g_shadows]
	RenderingServer.directional_soft_shadow_filter_set_quality(soft)
	RenderingServer.positional_soft_shadow_filter_set_quality([RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW, RenderingServer.SHADOW_QUALITY_SOFT_LOW, RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM][g.g_lamp_shadows])
	var full: bool = g.g_ao == 2
	RenderingServer.environment_set_ssao_quality(RenderingServer.ENV_SSAO_QUALITY_HIGH if full else RenderingServer.ENV_SSAO_QUALITY_MEDIUM, not full, 0.5, 2, 50.0, 300.0)
	RenderingServer.environment_set_ssil_quality(RenderingServer.ENV_SSIL_QUALITY_HIGH if g.g_bounce == 2 else RenderingServer.ENV_SSIL_QUALITY_MEDIUM, g.g_bounce < 2, 0.5, 4, 50.0, 300.0)
	RenderingServer.environment_set_ssr_half_size(g.g_reflections < 2)
	RenderingServer.global_shader_parameter_set("detail", float(g.g_detail))
	SignBoard.dress()
	RenderingServer.global_shader_parameter_set("ground_depth", float(g.g_ground))
	Human.dress()


## How large the pictures of the rooms are that shiny things indoors show. The renderer sets room aside for all of them
## when a world is made, so this comes before anything is in it, and a change of preset counts from the next start.
static func rooms(vp: Window) -> void:
	if GameState.quality > 0 or DisplayServer.get_name() == "headless":
		return
	ProjectSettings.set_setting("rendering/reflections/reflection_atlas/reflection_size", 64)
	vp.world_3d = World3D.new()


static func window() -> void:
	var g := GameState
	DisplayServer.window_set_vsync_mode([DisplayServer.VSYNC_DISABLED, DisplayServer.VSYNC_ENABLED, DisplayServer.VSYNC_ADAPTIVE, DisplayServer.VSYNC_MAILBOX][g.vsync_mode])
	var want: DisplayServer.WindowMode = [DisplayServer.WINDOW_MODE_WINDOWED, DisplayServer.WINDOW_MODE_FULLSCREEN, DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN][g.window_mode]
	var now := DisplayServer.window_get_mode()
	if g.monitor >= 0 and g.monitor < DisplayServer.get_screen_count() and DisplayServer.window_get_current_screen() != g.monitor:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_current_screen(g.monitor)
		now = DisplayServer.WINDOW_MODE_WINDOWED
	if now != want and not (want == DisplayServer.WINDOW_MODE_WINDOWED and now == DisplayServer.WINDOW_MODE_MAXIMIZED):
		DisplayServer.window_set_mode(want)


## The limit on frames: the one chosen, or a low one while another window is in front. The front page needs no more than
## a film does twice over, and hardly any while nobody looks. In company it goes on as at work, for the others' sake.
static func limit(in_front := true) -> void:
	Engine.max_fps = frames(CAPS[clampi(GameState.fps_cap, 0, CAPS.size() - 1)], GameState.at_title and not Party.on, not in_front and GameState.rest_behind and not Boot.on)


static func frames(chosen: int, title: bool, behind: bool) -> int:
	if behind:
		return 15 if title else 30
	return (mini(chosen, 60) if chosen > 0 else 60) if title else chosen
