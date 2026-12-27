shader_type spatial;
render_mode skip_vertex_transform, shadows_disabled;
// The land past the edge of a map, up to bare mountains miles away. Whatever is farther than NEAR is drawn on the same line of
// sight but closer, so that all of it is within what the camera draws and nothing moves on the screen.
// uv2.x = 1: ground of the map itself, for where its squares are not loaded; left out nearer than CLEAR_TO.
// uv2.y = 1: open water.
#include "common.gdshaderinc"
const float CLEAR_TO = 700.0;
const float NEAR = 3800.0;
const float LAST = 5900.0;
varying vec3 wp;
varying vec3 wn;
varying float under;
varying float away;
varying float sea;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = NORMAL;
	under = UV2.x;
	sea = UV2.y;
	vec3 d = wp - CAMERA_POSITION_WORLD;
	away = length(d);
	float l = away < NEAR ? away : NEAR + (LAST - NEAR) * (1.0 - exp(-(away - NEAR) / (LAST - NEAR)));
	VERTEX = (VIEW_MATRIX * vec4(CAMERA_POSITION_WORLD + d * (l / max(away, 0.001)), 1.0)).xyz;
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
}
void fragment() {
	if (under > 0.5 && away < CLEAR_TO) discard;
	vec2 p = wp.xz;
	float broad = texture(noise_tex, p * 0.0011).r;
	float mid = texture(noise_tex, p * 0.0047 + 0.2).r;
	float fine = texture(noise_tex, p * 0.021).r;
	// The same soil as in land.gdshader, with its scrub.
	vec3 soil = mix(vec3(0.200, 0.136, 0.078), vec3(0.268, 0.196, 0.122), mix(mid, fine, 0.4));
	float spot = texture(noise_tex, p * 0.0043).g * 0.7 + texture(noise_tex, p * 0.0117 + 0.37).g * 0.3;
	soil = mix(soil, vec3(0.070, 0.066, 0.034), smoothstep(0.48, 0.58, spot) * mix(0.25, 0.7, smoothstep(300.0, 2500.0, away)));
	// Rock in tilted layers, darker in the gullies.
	float layer = texture(noise_tex, vec2(p.x * 0.0002 + p.y * 0.0001, wp.y * 0.0060 + broad * 0.35)).r;
	vec3 rock = mix(vec3(0.070, 0.046, 0.036), vec3(0.165, 0.110, 0.078), smoothstep(0.3, 0.7, layer)) * (0.55 + 0.9 * fine);
	float slope = 1.0 - normalize(wn).y;
	vec3 col = mix(soil, rock, smoothstep(0.03, 0.14, slope + (fine - 0.5) * 0.05));
	vec2 cut = (texture(noise_n, p * 0.0016).ba - 0.5) * 1.1 + (texture(noise_n, p * 0.0061).ba - 0.5) * 0.7;
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(cut.x, 0.0, cut.y, 0.0)).xyz * smoothstep(0.02, 0.12, slope));
	float water = smoothstep(0.7, 0.95, sea);
	ALBEDO = clamp(mix(col, vec3(0.020, 0.050, 0.062), water), 0.0, 1.0);
	ROUGHNESS = mix(1.0, 0.32, water);
	SPECULAR = mix(0.05, 0.5, water);
}
