shader_type spatial;
// Colour from the vertices: uv = red, green; uv2 = blue, roughness (2 + roughness: the instance's
// own colour, drawn as lap siding on walls; 4 + roughness: roof tiles; 6 + roughness: blocks of the instance's colour;
// 8 + roughness: bare galvanized steel; 10 and 12 + roughness: weathered wood, its grain upright or along x; 14 + roughness:
// asphalt shingles; 16 + roughness: paint that rust runs down; 18 + roughness: wood lying along z). See `made` in tools/world/mesh.mjs.
#include "common.gdshaderinc"
uniform bool siding = false;
uniform bool plaster = false;     // walls of the instance's color are plaster, not boards
varying vec3 wp;
varying vec3 wn;
varying vec4 tint;
varying flat float lit;
varying vec3 own;          // in the model's own space, for what goes along with it
varying vec3 own_n;
varying flat vec2 root;    // where it stands, for what is different on each of a kind
void vertex() {
	own = VERTEX;
	own_n = NORMAL;
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
	tint = COLOR;
	root = floor(MODEL_MATRIX[3].xz * 2.0) * 0.5;
	lit = 0.0;
	if (siding) {
		// Lamps are on in some rooms, floor by floor and side by side.
		vec3 o = MODEL_MATRIX[3].xyz;
		lit = step(0.52, hash(o.xz + vec2(floor((wp.y - o.y) / 2.8) * 7.0, floor(wn.x * 1.5 + 0.5) * 3.0 + floor(wn.z * 1.5 + 0.5) * 5.0))) * powered(o.xz);
	}
}
void fragment() {
	vec3 col = vec3(UV, UV2.x);
	float rough = UV2.y;
	float metal = 0.0;
	if (rough > 15.5 && rough < 17.5) {
		// Gray paint of long ago: chalky, and rust that runs down from the rim and wherever a weld has let the wet in.
		rough -= 16.0;
		float a = atan(own.z, own.x - 0.45) * 0.6;
		float runs = texture(noise_tex, abs(own_n.y) > 0.6 ? own.xz * 0.7 : vec2(a * 0.8, own.y * 0.04) + root * 0.13).r;
		float spots = texture(noise_tex, vec2(a, own.y * 0.8) * 1.3 + root * 0.31).g;
		float worn = hash(root * 2.0 + 3.0);
		float low = smoothstep(9.35, 8.95, own.y) + smoothstep(9.72, 10.02, own.y);
		float rust = smoothstep(0.66 - 0.18 * worn, 1.0 - 0.18 * worn, runs + 0.34 * low * spots);
		col *= 0.86 + 0.24 * spots;
		col = mix(col, mix(vec3(0.20, 0.085, 0.035), vec3(0.33, 0.16, 0.07), spots), rust * 0.85);
		rough = mix(rough, 0.95, rust);
	} else if (rough > 13.5 && rough < 15.5) {
		// Shingles in courses up the slope, each a little lighter or darker, with the shadow of the one above on it.
		rough -= 14.0;
		vec3 n = normalize(wn);
		vec2 down = length(n.xz) > 0.02 ? normalize(n.xz) : vec2(0.0, 1.0);
		vec2 q = vec2(dot(wp.xz, vec2(-down.y, down.x)) / 0.305, dot(wp.xz, down) / max(n.y, 0.3) / 0.143);
		q.x += 0.5 * mod(floor(q.y), 2.0);
		float sharp = smoothstep(0.075, 0.018, max(fwidth(q.x) * 0.305, fwidth(q.y) * 0.143));
		float lap = fract(q.y);
		float slot = smoothstep(0.475, 0.492, abs(fract(q.x) - 0.5));
		col *= mix(0.97, (0.80 + 0.42 * hash(floor(q))) * (1.0 - 0.42 * max(smoothstep(0.88, 0.98, lap), slot * step(lap, 0.9))), sharp);
		col *= 0.86 + 0.28 * texture(noise_tex, wp.xz * 0.09).r;
	} else if (rough > 9.5) {
		// Wood that has stood in the weather: gray streaks along the grain, and checks where it has dried open.
		bool across = rough > 17.5;
		bool lying = rough > 11.5;
		rough -= across ? 18.0 : (lying ? 12.0 : 10.0);
		vec3 o = abs(across ? own_n.zyx : own_n);
		vec3 o3 = across ? own.zyx : own;
		vec2 g = lying ? vec2(o.y > 0.6 ? o3.z : o3.y, o3.x) : (o.y > 0.6 ? o3.xz : vec2(o.x > o.z ? o3.z : o3.x, o3.y));
		vec2 o2 = root * 0.37;                     // no two poles are the same tree
		col *= 0.80 + 0.42 * hash(root * 2.0);     // and some are newer than others
		float streak = texture(noise_tex, vec2(g.x * 2.4, g.y * 0.07) + o2).r;
		float fine = texture(noise_tex, vec2(g.x * 9.0, g.y * 0.22) + o2).g;
		float open_ = texture(noise_tex, vec2(g.x * 3.1, g.y * 0.10) + o2).b;
		col *= 0.62 + 0.52 * streak + 0.28 * fine;
		col = mix(col, vec3(dot(col, vec3(0.3, 0.5, 0.2))) * 1.12, 0.35 * smoothstep(0.35, 0.75, streak));
		col *= 1.0 - 0.45 * smoothstep(0.05, 0.0, open_) * (1.0 - smoothstep(8.0, 30.0, -VERTEX.z));
		if (detail > 0.5 && !lying && -VERTEX.z < 25.0 && o.y < 0.6) {
			// Knots, and the holes of all the nails that ever held a notice.
			float near = 1.0 - smoothstep(12.0, 25.0, -VERTEX.z);
			float a = atan(o3.z, o3.x);
			vec2 q = vec2(a * 0.95, o3.y * 0.9) + o2 * 3.0;
			vec2 cell = floor(q);
			vec2 off = fract(q) - 0.5 - 0.3 * (vec2(hash(cell), hash(cell + 31.0)) - 0.5);
			float ring = length(off * vec2(1.0, 0.75));
			col *= 1.0 - near * step(0.62, hash(cell + 7.0)) * (0.55 * smoothstep(0.075, 0.03, ring) + 0.14 * smoothstep(0.03, 0.0, abs(ring - 0.10)));
			vec2 h = vec2(a * 7.0, o3.y * 9.0);
			float nail = step(0.80, hash(floor(h) + floor(root))) * smoothstep(2.4, 1.9, o3.y) * smoothstep(0.9, 1.3, o3.y);
			col *= 1.0 - near * 0.75 * nail * smoothstep(0.11, 0.06, length(fract(h) - 0.5));
		}
	} else if (rough > 7.5) {
		// Zinc, dull after some years: its spangles show in how they shine more than in their color.
		rough -= 8.0;
		vec3 o = abs(own_n);
		float c = texture(noise_tex, (o.y > 0.6 ? own.xz : (o.x > o.z ? own.zy : own.xy)) * 1.7).b;
		col *= 0.84 + 0.16 * smoothstep(0.0, 0.3, c);
		rough = clamp(rough + (0.14 - c) * 0.35, 0.35, 0.9);
		metal = 0.62;
	} else if (rough > 5.5) {
		// Concrete blocks laid in courses, under a flat cap.
		rough -= 6.0;
		vec2 q = vec2(abs(wn.x) > abs(wn.z) ? wp.z : wp.x, wp.y) / vec2(0.40, 0.20);
		q.x += 0.5 * mod(floor(q.y), 2.0);
		float sharp = smoothstep(0.10, 0.02, max(fwidth(q.x) * 0.40, fwidth(q.y) * 0.20));
		vec2 e = abs(fract(q) - 0.5);
		col = tint.rgb * 0.72 * mix(1.0, (0.90 + 0.18 * hash(floor(q))) * (1.0 - 0.30 * max(smoothstep(0.465, 0.485, e.x), smoothstep(0.44, 0.47, e.y))), sharp * step(abs(wn.y), 0.5));
	} else if (rough > 3.5) {
		// Barrel tiles in rows down the slope, no two quite alike.
		rough -= 4.0;
		vec3 n = normalize(wn);
		vec2 down = length(n.xz) > 0.02 ? normalize(n.xz) : vec2(0.0, 1.0);
		vec2 q = vec2(dot(wp.xz, vec2(-down.y, down.x)) / 0.27, dot(wp.xz, down) / 0.36);
		float sharp = smoothstep(0.16, 0.03, max(fwidth(q.x) * 0.27, fwidth(q.y) * 0.36));
		float round_ = abs(fract(q.x) - 0.5) * 2.0;
		float lap = fract(q.y);
		col *= mix(0.92, (0.72 + 0.56 * hash(floor(q))) * (1.0 - 0.55 * round_ * round_) * (1.0 - 0.35 * smoothstep(0.82, 1.0, lap)), sharp);
		col *= 0.62 + 0.30 * hash(floor(MODEL_MATRIX[3].xz) + 5.0);
	} else if (rough > 1.5) {
		rough -= 2.0;
		col = tint.rgb;
		if (plaster) {
			// Trowelled, and streaked under the roof and above the ground.
			vec2 q = vec2(wp.x + wp.z, wp.y);
			col *= 0.72;
			col *= 0.88 + 0.13 * texture(noise_tex, q * 0.14).r + 0.10 * texture(noise_tex, q * 1.3).g;
			col *= 0.94 + 0.08 * texture(noise_tex, vec2(q.x * 0.5, q.y * 0.03)).r;
		} else if (siding && abs(wn.y) < 0.5) {
			float t = fract(wp.y / 0.115);
			float px = fwidth(wp.y / 0.115);
			if (detail > 0.5 && -VERTEX.z < 40.0) NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(0.0, -0.22 + 0.9 * smoothstep(0.86, 0.98, t), 0.0, 0.0)).xyz * (1.0 - smoothstep(15.0, 40.0, -VERTEX.z)));
			col *= 1.0 - 0.34 * smoothstep(0.80, 1.0, t) * clamp(1.5 - px * 2.5, 0.0, 1.0);
			col *= 0.92 + 0.12 * texture(noise_tex, vec2(wp.x + wp.z, wp.y) * 0.12).r;
		}
	}
	col *= 0.90 + 0.18 * texture(noise_tex, (wp.xz + wp.y) * 0.21).r;
	if (wn.y > 0.7) wetten(wp.xz, col, rough, 0.6);
	if (snow > 0.0) snowed(wp.xz, wn.y, col, rough);
	ALBEDO = clamp(col * 0.82, 0.0, 1.0);
	ROUGHNESS = clamp(rough, 0.02, 1.0);
	METALLIC = metal;
	if (siding && rough < 0.2 && abs(wn.y) < 0.5) EMISSION = mix(vec3(1.0, 0.66, 0.34), vec3(1.0, 0.85, 0.62), hash(floor(wp.xz / 5.0))) * lit * night * 0.55;
	SPECULAR = rough < 0.2 ? 0.7 : 0.35;
}
