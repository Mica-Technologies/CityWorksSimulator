// See dpw.gdshader. With HOPPER, for what lies in a garbage truck's hopper.
#include "common.gdshaderinc"
instance uniform float crush : hint_range(0.0, 1.0) = 0.0;
instance uniform vec3 crush_dir = vec3(0.0, 1.0, 0.0);
instance uniform float crush_seed = 0.0;
instance uniform float dirt : hint_range(0.0, 1.0) = 0.35;
instance uniform float soot : hint_range(0.0, 1.0) = 0.0;
instance uniform float indoors : hint_range(0.0, 1.0) = 0.0;     // the inside of a cab: dark after dark, whatever the sky gives
instance uniform float glow : hint_range(0.0, 1.0) = 0.0;
#ifdef HOPPER
// In the hopper nothing goes through the steel: every corner that would end up behind a plate, under the floor or in
// the pressed waste is held on this side of it, and what is soft climbs up the plate that pushes it. All in the
// truck's own space, where the machine is a line in (z, y). See TrashCrush.
uniform vec3 h_origin = vec3(0.0);
uniform mat3 h_basis = mat3(1.0);
uniform vec4 h_blade = vec4(0.0, 0.0, 0.0, -1.0);   // the hinge, and the way the plate hangs from it
uniform vec4 h_trough = vec4(0.0, 0.0, 1.0, 1.0);   // the middle of the round floor, its radius, the plate's length
uniform vec4 h_box = vec4(1.0, 0.0, -9.0, 0.0);     // half the width, the flat floor, the wall of waste, where the flat floor ends
uniform float h_ram = -99.0;                        // the face of a side or front loader's plate
uniform bool h_rear = true;
uniform bool h_push = false;                        // the plate is at work
instance uniform float give : hint_range(0.0, 1.0) = 0.3;
instance uniform float sag : hint_range(0.0, 1.0) = 0.0;

float bottom(float z) {
	if (!h_rear || z < h_box.w) return h_box.y;
	float r = h_trough.z;
	float o = z - h_trough.x;
	// A steep lip between the flat floor of the body and the round one.
	if (o < -0.581 * r) return mix(h_box.y, h_trough.y - 0.814 * r, (z - h_box.w) / (h_trough.x - 0.581 * r - h_box.w));
	return h_trough.y - sqrt(max(r * r - o * o, r * r * 0.45));
}

vec3 held(vec3 t, vec3 mid) {
	if (h_rear) {
		// A mattress takes the shape of what it lies on.
		t.y += sag * max(0.0, bottom(t.z) - bottom(mid.z));
		if (h_push) {
			vec2 n = vec2(h_blade.w, -h_blade.z);
			vec2 o = t.zy - h_blade.xy;
			float along = dot(o, h_blade.zw);
			float d = dot(o, n) - 0.035;
			if (dot(mid.zy - h_blade.xy, n) > -0.25 && along > -0.7 && along < h_trough.w + 0.10 && d < 0.0) {
				t.zy -= n * d;
				t.zy -= h_blade.zw * min(-d, 0.6) * give;
			}
		}
		if (mid.z > h_box.z) t.z = max(t.z, h_box.z);
	} else {
		if (h_push && mid.y < h_box.y + 1.25) {
			float d = h_ram + 0.035 - t.z;
			if (d > 0.0) { t.z += d; t.y += min(d, 0.6) * give; }
		}
		if (mid.z < h_box.z) {
			float d = t.z - h_box.z;
			if (d > 0.0) { t.z -= d; t.y += min(d, 0.5) * give * 0.5; }
		}
	}
	t.y = max(t.y, bottom(t.z) + 0.004);
	t.x = clamp(t.x, -h_box.x, h_box.x);
	return t;
}
#endif
#if defined(HOPPER) || defined(PILE)
// Where it presses on its neighbours: planes in its own space, (which way out, how far). It stays on the near side of
// each and swells a little beside it. See TrashPile.
instance uniform vec4 flat_a = vec4(0.0);
instance uniform vec4 flat_b = vec4(0.0);
instance uniform vec4 flat_c = vec4(0.0);
instance uniform vec4 flat_d = vec4(0.0);
varying float close;
varying float bent;

vec3 kept(vec3 v, vec4 f, inout float gap, inout float by) {
	if (dot(f.xyz, f.xyz) < 0.5) return v;
	float s = dot(v, f.xyz) - f.w - 0.003;
	gap = min(gap, max(s, 0.0));
	if (s < 0.0) {
		vec3 off = v - f.xyz * dot(v, f.xyz);
		v -= f.xyz * s;
		v += off * min(-s, 0.12) * 0.9;
		by = max(by, -s);
	}
	return v;
}
#endif
varying vec3 op;
varying vec3 on;
varying float metal;
varying float takes;
#ifdef LAMP
// A lamp along x, for stop.gdshader: how high it is, how far back, half its length, and how bright.
uniform vec4 lamp = vec4(2.4, 0.0, 1.35, 1.0);
uniform vec3 warmth : source_color = vec3(1.0);
varying vec2 stands;
#endif

vec3 three(vec3 p) {
	return vec3(textureLod(noise_tex, p.xy + p.z * 0.37, 2.0).r, textureLod(noise_tex, p.yz + p.x * 0.41 + 0.3, 2.0).r, textureLod(noise_tex, p.zx + p.y * 0.43 + 0.6, 2.0).r) - 0.5;
}

void vertex() {
	metal = UV.x;
	takes = UV.y;
	op = VERTEX;
	on = NORMAL;
#ifdef LAMP
	stands = MODEL_MATRIX[3].xz;
#endif
	if (crush > 0.001) {
		vec3 d = normalize(crush_dir);
		float a = dot(VERTEX, d);
		vec3 off = VERTEX - d * a;
		vec3 n1 = three(op * 0.55 + crush_seed);
		vec3 n2 = three(op * 1.7 + crush_seed * 1.7);
		float c = crush;
		VERTEX = off * (1.0 + 0.22 * c) + d * a * (1.0 - 0.80 * c);
		VERTEX += (n1 * 1.0 + n2 * 0.42) * c * (1.6 - 0.8 * c) * min(0.42, length(op) * 0.9);
	}
#if defined(HOPPER) || defined(PILE)
	float gap = 1.0;
	float by = 0.0;
	VERTEX = kept(VERTEX, flat_a, gap, by);
	VERTEX = kept(VERTEX, flat_b, gap, by);
	VERTEX = kept(VERTEX, flat_c, gap, by);
	VERTEX = kept(VERTEX, flat_d, gap, by);
	close = 1.0 - smoothstep(0.0, 0.10, gap);
#endif
#ifdef PILE
	bent = clamp(by * 6.0, 0.0, 1.0);
#endif
#ifdef HOPPER
	mat3 m = mat3(MODEL_MATRIX);
	mat3 back = transpose(h_basis);
	vec3 mid = back * (MODEL_MATRIX[3].xyz - h_origin);
	vec3 t = mid + back * (m * VERTEX);
	// Only what is in this truck: another one has its own floor.
	vec3 moved = dot(mid, mid) < 90.0 ? held(t, mid) - t : vec3(0.0);
	bent = clamp(max(length(moved), by) * 6.0, 0.0, 1.0);
	if (dot(moved, moved) > 0.0) VERTEX += inverse(m) * (h_basis * moved);
#endif
}

void fragment() {
	vec3 w = abs(on);
	vec2 p = w.y > max(w.x, w.z) ? op.xz : (w.x > w.z ? op.zy : op.xy);
	vec3 col = COLOR.rgb;
	float rough = COLOR.a;
	float broad = texture(noise_tex, p * 0.31).r;
	float fine = texture(noise_tex, p * 1.9).g;
	float streak = texture(noise_tex, vec2(p.x * 2.6, p.y * 0.16)).r;
	// Road dirt from below, streaks down the sides, muck where it is handled.
	float g = takes * dirt * (smoothstep(0.40, 0.95, broad) * 0.5 + smoothstep(0.50, 0.85, streak) * 0.8 * (1.0 - w.y) + 0.25);
	g = clamp(g * (0.7 + 0.6 * fine), 0.0, 0.92);
	col = mix(col, vec3(0.050, 0.043, 0.034), g);
	rough = mix(rough, 0.88, g);
	// Bare edges where paint has gone.
	float chip = takes * smoothstep(0.62, 0.80, dirt) * smoothstep(0.66, 0.74, broad * 0.6 + fine * 0.5);
	col = mix(col, vec3(0.13, 0.055, 0.025), chip * 0.9);
	rough = mix(rough, 0.95, chip);
	col = mix(col, vec3(0.012), soot);
#if defined(HOPPER) || defined(PILE)
	// Little light comes in between two bags.
	col *= 1.0 - 0.62 * close * close;
	float worked = max(crush, bent);
#else
	float worked = crush;
#endif
	if (worked > 0.02) {
		vec3 f = normalize(cross(dFdy(VERTEX), dFdx(VERTEX)));
		f *= sign(dot(f, VIEW));
		NORMAL = normalize(mix(NORMAL, f, min(0.85, worked * 1.4)));
		col *= 1.0 - 0.45 * crush * smoothstep(0.35, 0.65, broad);
	}
	float r2 = rough;
	wetten(p, col, r2, 0.35);
	ALBEDO = col * (1.0 - 0.74 * indoors * night);
	ROUGHNESS = clamp(r2, 0.03, 1.0);
	METALLIC = metal * (1.0 - g) * (1.0 - chip);
	SPECULAR = 0.5 * (1.0 - 0.8 * indoors * night);
	if (metal > 1.5) {
		// A mirror nobody pays a camera for: the sky, a dim line of trees and the road, by the way it looks. In those out on
		// their arms the lines of the lanes run back to the horizon, and the side of the truck, which is this far from
		// its middle, stands along the edge.
		vec3 r = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, NORMAL), 0.0)).xyz;
		float trees = 0.02 + 0.13 * texture(noise_tex, vec2(atan(r.x, r.z) * 0.9, 0.37)).r;
		vec3 sky = mix(vec3(0.34, 0.41, 0.47), vec3(0.13, 0.21, 0.33), smoothstep(0.0, 0.5, r.y));
		vec3 land = mix(vec3(0.115, 0.12, 0.12), vec3(0.06, 0.063, 0.066), 1.0 - smoothstep(-0.4, 0.0, r.y));
		land = mix(vec3(0.035, 0.05, 0.032), land, 1.0 - smoothstep(-0.035, 0.0, r.y));
		vec3 seen = mix(land, sky, smoothstep(trees - 0.012, trees + 0.012, r.y));
		float s = sign(op.x);
		vec3 b = normalize(transpose(mat3(MODEL_MATRIX)) * r) * vec3(s, 1.0, 1.0);
		if (takes > 0.5 && b.z > 0.0) {
			if (b.y < -0.012) {
				vec2 road = b.xz * (max(op.y, 0.5) / -b.y);
				float soft = 0.05 + road.y * 0.012;
				float lane = 1.0 - smoothstep(0.06, 0.06 + soft, abs(road.x - 0.9));
				lane = max(lane * step(0.55, fract(road.y / 9.0)), 1.0 - smoothstep(0.06, 0.06 + soft, abs(road.x - 4.6)));
				seen = mix(seen, vec3(0.42, 0.42, 0.40), lane * 0.75 * smoothstep(0.012, 0.05, -b.y));
			}
			float away = (abs(op.x) - takes) / max(-b.x, 0.0001);
			if (b.x < 0.0 && away > 0.0 && away * b.z < 7.0) {
				float up = op.y + away * b.y;
				float side = smoothstep(0.42, 0.50, up) * (1.0 - smoothstep(2.75, 2.85, up));
				seen = mix(seen, mix(vec3(0.24, 0.24, 0.235), vec3(0.09), smoothstep(1.35, 1.2, up)), side);
			}
		}
		ALBEDO = vec3(0.0);
		METALLIC = 0.0;
		SPECULAR = 0.0;
		EMISSION = seen * mix(0.8, 0.05, night);
	} else
	EMISSION = vec3(1.0, 0.28, 0.03) * glow * smoothstep(0.35, 0.7, fine + broad * 0.4) * 6.0;
#ifdef LAMP
	METALLIC = max(METALLIC, 0.0);
	float shines = night * powered(stands);
	if (metal < -0.5) {
		// The lens itself, and what is lit from behind.
		EMISSION = COLOR.rgb * warmth * shines * (metal < -1.5 ? 4.0 : 0.55);
	} else if (shines > 0.0) {
		vec3 l = vec3(clamp(op.x, -lamp.z, lamp.z), lamp.x, lamp.y) - op;
		float far = dot(l, l);
		EMISSION = col * warmth * shines * lamp.w * max(dot(normalize(on), l / sqrt(far + 0.0001)) + 0.03, 0.0) / (0.6 + far) * step(op.y, lamp.x + 0.06);
	}
#endif
}
