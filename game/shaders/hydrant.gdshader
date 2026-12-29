shader_type spatial;
// Fire hydrants, and the small lids of the water works. All hydrants of a square are one draw, whatever their make: each corner
// carries its place in three shapes (VERTEX, CUSTOM0, CUSTOM1), and the instance says which. See scripts/world/hydrants.gd.
//   UV: what it is made of, how much of an edge it is (less 2 on the upper cap of the wet kind). UV2: how much rust runs from it, which loose piece it belongs to.
//   COLOR of the instance: class of flow (4 not tested) | make + 4 * way to the marker in the road, in 1/20 m |
//   its number, 0 to 255, + 256 * height of that marker, in 1/400 m from half a meter down | what is off or on it, in bits.
#include "common.gdshaderinc"
uniform vec3 barrel = vec3(0.47, 0.022, 0.016);
uniform float sun = 0.0;           // 1 where paint bleaches faster than iron rusts
uniform float cut = 1.0;           // 0 for a map without the reflective band
varying vec3 own;
varying vec3 wn;
varying vec2 at;
varying float sent;
varying flat float number;
varying flat float flow;

vec3 unfold(vec2 e) {
	vec3 v = vec3(e, 1.0 - abs(e.x) - abs(e.y));
	if (v.z < 0.0) v.xy = (1.0 - abs(v.yx)) * vec2(v.x >= 0.0 ? 1.0 : -1.0, v.y >= 0.0 ? 1.0 : -1.0);
	return normalize(v);
}
void vertex() {
	float make = mod(COLOR.g + 0.5, 4.0);
	if (make > 2.0) { VERTEX = CUSTOM1.xyz; NORMAL = unfold(CUSTOM2.zw); }
	else if (make > 1.0) { VERTEX = CUSTOM0.xyz; NORMAL = unfold(CUSTOM2.xy); }
	own = VERTEX;
	number = mod(COLOR.b + 0.5, 256.0) / 256.0;
	flow = COLOR.r;
	at = MODEL_MATRIX[3].xz;
	int bits = int(COLOR.a + 0.5);
	int piece = int(UV2.y + 0.5);
	if (piece >= 1 && piece <= 3 && (bits & (1 << (piece - 1))) != 0) {
		// A cap that is off hangs below its outlet by the chain.
		vec3 way = piece == 1 || UV.y < -0.5 ? vec3(0.0, 0.0, -1.0) : vec3(piece == 2 ? -1.0 : 1.0, 0.0, 0.0);
		vec3 middle = way * 0.19 + vec3(0.0, UV.y < -0.5 ? 0.62 : (piece == 1 ? 0.43 : 0.47), 0.0);
		vec3 q = VERTEX - middle;
		float c = 0.26;
		float s = 0.966;
		vec3 side = cross(way, vec3(0.0, 1.0, 0.0));
		mat3 tip = mat3(side, vec3(0.0, 1.0, 0.0), way);
		vec3 l = transpose(tip) * q;
		vec3 n = transpose(tip) * NORMAL;
		l = vec3(l.x, l.y * c - l.z * s, l.y * s + l.z * c);
		n = vec3(n.x, n.y * c - n.z * s, n.y * s + n.z * c);
		VERTEX = middle + tip * l + side * 0.07 - vec3(0.0, 0.17, 0.0) - way * 0.015;
		NORMAL = tip * n;
	} else if (piece == 4 && (bits & 8) == 0 || piece == 5 && (bits & 16) == 0) {
		VERTEX = vec3(0.0);
	} else if (piece == 6) {
		// The marker lies in the road, however the hydrant leans.
		float away = floor(COLOR.g / 4.0 + 0.01) / 20.0;
		vec2 f = -normalize(MODEL_MATRIX[2].xz + vec2(0.0, 0.00001));
		vec3 to = away > 0.0 ? vec3(f.x, 0.0, f.y) * (away - VERTEX.z) + vec3(-f.y, 0.0, f.x) * VERTEX.x + vec3(0.0, floor(COLOR.b / 256.0) / 400.0 - 0.5 + VERTEX.y, 0.0) : vec3(0.0);
		vec3 n = vec3(-f.y, 0.0, f.x) * NORMAL.x + vec3(0.0, NORMAL.y, 0.0) - vec3(f.x, 0.0, f.y) * NORMAL.z;
		VERTEX = to * mat3(MODEL_MATRIX);
		NORMAL = n * mat3(MODEL_MATRIX);
	}
	wn = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
}
void fragment() {
	int kind = int(UV.x + 0.5);
	float edge = UV.y < -0.5 ? UV.y + 2.0 : UV.y;        // see the caps in vertex()
	float near = 1.0 - smoothstep(12.0, 30.0, -VERTEX.z);
	float old = 0.35 + 0.65 * fract(number * 7.31);
	vec2 q = vec2(atan(own.x, own.z + 0.0001) * 0.12, own.y) + number * vec2(3.7, 1.9);
	float broad = texture(noise_tex, q * 1.3).r;
	float fine = texture(noise_tex, q * 6.0).g;
	vec3 col = barrel;
	float rough = 0.42;
	float metal = 0.0;
	bool painted = true;
	sent = 0.0;
	if (kind == 1) {
		col = flow < 0.5 ? vec3(0.055, 0.25, 0.50) : (flow < 1.5 ? vec3(0.008, 0.185, 0.055) : (flow < 2.5 ? vec3(0.83, 0.17, 0.008) : (flow < 3.5 ? vec3(0.50, 0.014, 0.014) : vec3(0.36, 0.36, 0.35))));
		sent = 0.22;
	} else if (kind == 2) {
		col = mix(vec3(0.27, 0.26, 0.25), vec3(0.17, 0.065, 0.028), smoothstep(0.35, 0.7, broad * 0.5 + fine * 0.3 + old * 0.3) * (1.0 - 0.6 * sun));
		rough = 0.62; metal = 0.45; painted = false;
	} else if (kind == 3) {
		// Links: every other one is seen from its edge.
		col = vec3(0.24, 0.225, 0.21); rough = 0.5; metal = 0.6; painted = false;
	} else if (kind == 4) {
		if (cut > 0.5) { col = vec3(0.72, 0.73, 0.72); rough = 0.35; sent = 2.0; }
	} else if (kind == 5) {
		col = vec3(0.80, 0.12, 0.006); rough = 0.5;
	} else if (kind == 6) {
		col = vec3(0.75, 0.76, 0.75); rough = 0.35; sent = 2.0; painted = false;
	} else if (kind == 7) {
		col = vec3(0.42, 0.27, 0.11) * (0.7 + 0.5 * fine); rough = 0.42; metal = 0.75; painted = false;
	} else if (kind == 8) {
		// The ring of one that is out of service.
		col = vec3(0.86, 0.50, 0.01); rough = 0.4; sent = 1.2; painted = false;
	} else if (kind == 9) {
		col = vec3(0.012); rough = 0.9; painted = false;
	} else if (kind == 10) {
		col = vec3(0.013, 0.075, 0.36); rough = 0.25; sent = 9.0; painted = false;
	} else if (kind >= 11) {
		// Cast lids in the street: iron that wheels keep bright on its raised parts, and one painted for the water works.
		float n = texture(noise_tex, own.xz * 5.0 + at * 0.37).g;
		float m = texture(noise_tex, own.xz * 1.6 + at * 0.21).r;
		col = mix(vec3(0.075, 0.062, 0.052), vec3(0.15, 0.085, 0.05), smoothstep(0.4, 0.75, m));
		if (kind == 12) col = mix(vec3(0.028, 0.10, 0.24), col, smoothstep(0.44, 0.60, n * 0.55 + m * 0.35 + edge * 0.22));
		col = mix(col, vec3(0.27, 0.265, 0.26), edge * 0.5 * smoothstep(0.3, 0.6, n));
		rough = 0.62; metal = 0.35; painted = false;
	}
	if (painted) {
		// Paint bleaches where the sun gets at it, chips at its edges, and rust runs down from the bolts.
		float up = max(normalize(wn).y, 0.0);
		float gray = dot(col, vec3(0.35, 0.5, 0.15));
		col = mix(col, vec3(gray) * 0.75 + col * 0.45 + 0.03, (0.12 + 0.55 * up) * old * (0.55 + 0.45 * sun) * (0.6 + 0.6 * broad));
		col *= 0.90 + 0.18 * broad;
		float run = texture(noise_tex, vec2(atan(own.x, own.z + 0.0001) * 0.9 + number * 5.0, own.y * 0.22 + number)).g;
		float rust = clamp(UV2.x, 0.0, 1.0) * smoothstep(0.42, 0.66, run) * old * (1.0 - 0.55 * sun);
		col = mix(col, vec3(0.16, 0.055, 0.018), rust * 0.75);
		float gone = smoothstep(0.70, 0.76, fine * 0.62 + broad * 0.22 + edge * 0.24 * old);
		vec3 bare = mix(vec3(0.115, 0.045, 0.022), vec3(0.20, 0.19, 0.18), smoothstep(0.55, 0.8, broad) * sun);
		col = mix(col, bare, gone * mix(0.35, 1.0, near));
		sent *= 1.0 - gone;
		rough = mix(rough + 0.25 * old * up, 0.85, max(rust * 0.7, gone));
		// Splashed from the street.
		col = mix(col, vec3(0.10, 0.085, 0.065), smoothstep(0.24, 0.0, own.y) * (0.25 + 0.4 * broad));
	}
	if (wn.y > 0.7) wetten(at + own.xz, col, rough, 0.6);
	else col *= 1.0 - 0.12 * wet;
	rough = mix(rough, rough * 0.6, wet * 0.7);
	if (snow > 0.0) { snowed(at + own.xz, wn.y, col, rough); if (wn.y > 0.6) sent *= 1.0 - snow; }
	ALBEDO = clamp(col, 0.0, 1.0);
	ROUGHNESS = clamp(rough, 0.05, 1.0);
	METALLIC = metal;
	SPECULAR = 0.4;
}

// Plain paint is lit like any other; sheeting is held down, and the marker in the road is a lens that glares.
#define MOST (sent > 5.0 ? 3.0 : (sent > 1.0 ? 0.26 : 0.85))
#define SENT_BACK sent
#include "sheeting.gdshaderinc"
