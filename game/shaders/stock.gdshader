shader_type spatial;
// Everything that stands about in a crew's shop and yard, in one surface: COLOR its colour, UV roughness and
// metal, UV2.x how strongly it shines (below zero: whether the building has power or not), UV2.y what it is made of.
render_mode cull_disabled;
#include "common.gdshaderinc"
uniform float live = 1.0;
uniform sampler2D signs : source_color, filter_linear_mipmap_anisotropic;      // the faces of road signs: see SignBoard
varying vec3 at;
varying vec3 facing;
varying vec4 made;
varying flat float kind;
void vertex() {
	at = VERTEX;
	facing = NORMAL;
	made = vec4(UV, UV2);
	kind = UV2.y;
}
vec4 around(vec3 p) {
	vec3 w = abs(facing);
	if (w.y > w.x && w.y > w.z) return texture(noise_tex, p.xz);
	return w.x > w.z ? texture(noise_tex, p.zy) : texture(noise_tex, p.xy);
}
void fragment() {
	int k = int(kind + 0.5);
	vec3 col = pow(COLOR.rgb, vec3(2.2)) * 0.76;
	float rough = made.x;
	float close = 1.0 - smoothstep(6.0, 26.0, -VERTEX.z);
	vec4 n = around(at * 0.42);
	col *= 0.93 + 0.14 * n.r;
	rough = clamp(rough + (n.r - 0.5) * 0.16, 0.03, 1.0);
	if (k >= 1 && k <= 3) {
		// Wood, its grain along x, y or z.
		vec3 q = at;
		q[k - 1] *= 0.06;
		float g = around(q * 2.6).r;
		float f = around(q * 11.0).g;
		col *= 0.62 + 0.62 * g + (f - 0.5) * 0.35 * close;
	} else if (k == 4) {
		// Zinc: spangles.
		float c = around(at * 1.7).b;
		col *= 0.90 + 0.5 * smoothstep(0.0, 0.25, c) * 0.4;
		rough = clamp(rough + (0.12 - c) * 0.5, 0.2, 0.9);
	} else if (k == 5) {
		// Concrete.
		col *= 0.80 + 0.22 * n.r + 0.26 * (around(at * 2.1).g - 0.5);
	} else if (k == 6) {
		// Loose stone in a heap.
		float s = around(at * 2.3).g;
		float t = around(at * 0.9).b;
		col *= 0.45 + 1.0 * s + 0.25 * smoothstep(0.0, 0.2, t);
		vec2 d = stones(at.xz + at.y * 0.37, 0.42);
		NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(d.x, 0.0, d.y, 0.0)).xyz * 0.75 * (0.35 + 0.65 * close));
	} else if (k == 7) {
		// Sand and salt.
		col *= 0.86 + 0.26 * around(at * 3.1).g;
		vec2 d = lumps(at.xz + at.y * 0.4, 1.3) * 0.45 + stones(at.xz + at.y, 0.16) * 0.12;
		NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(d.x, 0.0, d.y, 0.0)).xyz);
	} else if (k == 8) {
		// Paint that has been out in the weather: rust at the scratches.
		float r = smoothstep(0.62, 0.86, n.r) * smoothstep(0.46, 0.74, around(at * 3.0).g);
		col = mix(col, vec3(0.085, 0.038, 0.020), r * 0.8);
		rough = mix(rough, 0.95, r);
	} else if (k == 9) {
		// Woven: hose, webbing, canvas.
		vec3 w = abs(fract(at * 160.0) - 0.5);
		col *= 1.0 - 0.25 * close * step(0.25, max(w.x, max(w.y, w.z)) - 0.1);
	}
	else if (k == 11 || k == 12) {
		// A road sign: UV is its place in the picture, or it is one color.
		col = k == 12 ? pow(COLOR.rgb, vec3(2.2)) : mix(pow(COLOR.rgb, vec3(2.2)), vec3(0.95), texture(signs, made.xy).rgb);
		col *= 0.90 + 0.10 * n.r;
		rough = 0.5;
	}
	float glow = made.z;
	// Fluorescent plastic and sheeting are brighter than white by day. After dark there is nothing for them to turn into light.
	if (k == 10) glow *= 1.0 - night;
	float on = glow < 0.0 ? 1.0 : live;
	if (k == 21) on *= step(0.35, fract(TIME * (0.6 + 2.2 * hash(floor(at.xz * 60.0))) + hash(floor(at.xy * 90.0))));
	ALBEDO = col;
	EMISSION = col * abs(glow) * on * (glow < 0.0 ? 1.0 : 1.3);
	ROUGHNESS = rough;
	METALLIC = k == 11 || k == 12 ? 0.0 : made.y;
	SPECULAR = 0.45;
}
