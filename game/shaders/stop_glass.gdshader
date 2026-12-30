shader_type spatial;
render_mode cull_back, depth_draw_never;
#include "common.gdshaderinc"
// The panes of a bus shelter: clear, with two bands of printed dots so that nobody walks into them, and dull where hands and
// rain have been.
varying vec3 op;
varying vec3 face;

void vertex() {
	op = VERTEX;
	face = NORMAL;
}

void fragment() {
	vec2 p = abs(face.z) > 0.5 ? op.xy : op.zy;
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	// Dots that get smaller toward the edges of a band, and one gray where they are too small to see.
	float up = min(abs(p.y - 1.45), abs(p.y - 0.92));
	float r = 0.0105 * (1.0 - smoothstep(0.02, 0.11, up));
	vec2 g = p / 0.026;
	g.x += 0.5 * mod(floor(g.y), 2.0);
	float d = length(fract(g) - 0.5) * 0.026;
	float px = max(fwidth(p.x) + fwidth(p.y), 0.00001);
	float dots = mix(clamp((r - d) / px + 0.5, 0.0, 1.0) * step(0.001, r), 3.14 * r * r / (0.026 * 0.026), smoothstep(0.006, 0.02, px));
	float film = texture(noise_tex, p * vec2(0.9, 0.35)).r;
	float dust = (0.05 + 0.10 * smoothstep(0.45, 0.8, film)) * (0.6 + 0.8 * smoothstep(1.0, 0.2, p.y));
	ALBEDO = mix(vec3(0.20, 0.25, 0.24), vec3(0.72, 0.74, 0.73), max(dots, dust * 2.0));
	ROUGHNESS = mix(0.05, 0.5, dots);
	SPECULAR = 0.7;
	ALPHA = clamp(max(mix(0.10, 0.78, f), dots * 0.80) + dust, 0.0, 1.0);
}
