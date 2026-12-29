shader_type spatial;
// Shipping containers. All of a square are one draw, whatever their size and paint: see scripts/world/container_shape.gd.
//   UV: what it is made of (container_shape.gd), and more than 0 where the frame and the folds have to be drawn on a flat wall, 1 where the rods do too.
//   UV2: which end a corner goes with (2: a fold that a short one has no room for), and how much it goes with the top.
//   COLOR of the instance: red + 2 * owner, green + 2 * check digit, blue + 2 * flags (1 short, 2 high, 4 upright code, 8 name on
//   its side), and its number, which all its wear comes from. See tools/world/containers.mjs and data/containers.json.
#include "common.gdshaderinc"
uniform sampler2D letters : filter_linear_mipmap_anisotropic, repeat_disable;
varying vec3 own;
varying vec3 own_n;
varying vec3 wn;
varying flat vec4 size;            // half its length, how much higher it is, its age, a number from 0 to 1
varying flat vec3 paint;
varying flat ivec3 who;            // owner, check digit, flags
varying flat float code;
varying flat vec2 at;

float number(float n, float salt) { return fract(sin(n * 0.0173 + salt * 78.233) * 43758.5453); }

void vertex() {
	who = ivec3(floor(COLOR.rgb * 0.5));
	paint = COLOR.rgb - 2.0 * vec3(who);
	code = floor(COLOR.a + 0.5);
	bool small = (who.z & 1) != 0;
	float cube = (who.z & 2) != 0 ? 0.305 : 0.0;
	if (small) VERTEX.z = UV2.x > 1.5 ? clamp(VERTEX.z, -2.86, 2.86) : VERTEX.z - 3.067 * UV2.x;
	VERTEX.y += cube * UV2.y;
	own = VERTEX;
	own_n = NORMAL;
	wn = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
	at = MODEL_MATRIX[3].xz;
	float n = number(code, 1.0);
	size = vec4(small ? 3.029 : 6.096, cube, 0.12 + 0.88 * n * n, number(code, 2.0));
	// The simple one throws the shadow of the others: a little smaller, so that no wall set back behind it is in it.
	if (IN_SHADOW_PASS) VERTEX *= vec3(0.96, 0.985, 0.992);
}

// How far a point is inside the letters (1) or outside them (0), from a picture of distances. px: how wide a pixel is there.
float stencil(vec2 px, vec2 g) {
	vec2 q = px / vec2(1024.0, 864.0);
	float d = textureGrad(letters, q, vec2(g.x, 0.0) / vec2(1024.0, 864.0), vec2(0.0, g.y) / vec2(1024.0, 864.0)).r - 0.5;
	// Six pixels of the picture are half of all its values.
	float w = max(max(g.x, g.y) / 12.0, 0.012);
	return clamp(d / w + 0.5, 0.0, 1.0);
}
// A piece of the picture (x, y, wide, high) laid into a rectangle of the wall (left, bottom, wide, high). `g`: a pixel in meters.
float laid(vec2 q, vec4 on, vec4 from, vec2 g) {
	vec2 u = (q - on.xy) / on.zw;
	if (u.x <= 0.0 || u.y <= 0.0 || u.x >= 1.0 || u.y >= 1.0) return 0.0;
	return stencil(from.xy + vec2(u.x, 1.0 - u.y) * from.zw, g * from.zw / on.zw);
}
// The code: four letters, six digits and the check digit in its box. `cell` is how large one is, `down` whether they stand in a column.
// `part`: the first of them, and the one after the last: 0 and 11 for all.
float coded(vec2 q, vec2 from, vec2 cell, bool down, vec2 part, vec2 g) {
	vec2 u = (q - from) / cell;
	vec2 s = down ? vec2(u.x, -u.y) : vec2(u.y, u.x);             // across the line, along it
	if (s.x <= 0.0 || s.x >= 1.0 || s.y <= 0.0) return 0.0;
	s.y += part.x;
	if (s.y >= part.y + (part.y > 10.0 ? 0.6 : 0.0)) return 0.0;
	float k = floor(s.y);
	float gap = k > 9.5 ? 0.6 : 0.0;                              // before the check digit
	if (gap > 0.0) { k = floor(s.y - gap); if (k < 10.0 || k > 10.5) return 0.0; }
	vec2 f = down ? vec2(u.x, 1.0 - fract(s.y - gap)) : vec2(fract(s.y - gap), u.y);
	vec2 c;
	if (k < 3.5) c = vec2(float(who.x % 8) * 128.0 + k * 32.0, 384.0 + float(who.x / 8) * 40.0);
	else if (k < 9.5) c = vec2(mod(floor(code / pow(10.0, 9.0 - k) + 0.0001), 10.0) * 32.0, 464.0);
	else c = vec2(float(who.y) * 32.0, 464.0);
	float ink = stencil(c + vec2(f.x, 1.0 - f.y) * vec2(32.0, 40.0), g / cell * vec2(32.0, 40.0));
	if (k > 9.5) { vec2 e = min(f, 1.0 - f) * cell; float t = 0.008; ink = max(ink, clamp((t - min(e.x, e.y)) / max(g.x, g.y) + 0.5, 0.0, 1.0) * min(1.0, t * 2.0 / max(g.x, g.y))); }
	return ink;
}
// The folds of a wall: how deep at t (0 outside, 1 inside), and which way it slopes there.
vec2 folds(float t) {
	float f = fract(t);
	return f < 0.26 ? vec2(0.0) : (f < 0.5 ? vec2((f - 0.26) / 0.24, 1.0) : (f < 0.76 ? vec2(1.0, 0.0) : vec2(1.0 - (f - 0.76) / 0.24, -1.0)));
}

void fragment() {
	int kind = int(UV.x + 0.5);
	bool drawn = UV.y > 0.5;
	float away = -VERTEX.z;
	float close = 1.0 - smoothstep(18.0, 45.0, away);
	float top = 2.591 + size.y;
	float old = size.z;
	vec3 n = normalize(own_n);
	vec3 an = abs(n);
	bool roof = kind == 4;
	// Along the wall to the right as somebody before it sees it, and up. On the roof: along it, and across.
	bool side = an.x > an.z;
	float turn = side ? -sign(n.x) : sign(n.z);
	vec2 q = roof || an.y > 0.7 ? own.zx : vec2((side ? own.z : own.x) * turn, own.y);
	vec2 g = max(fwidth(q), vec2(0.0001));
	float end = side || roof ? size.x : 1.219;
	vec2 salt = vec2(size.w * 7.3, code * 0.00137) + n.xz * 0.37;

	vec3 col = paint;
	float rough = 0.48;
	float metal = 0.0;
	float shade = 1.0;
	float rusty = 0.0;             // how much rust gathers there
	bool bare = false;
	bool frame = kind == 0;
	vec3 bend = vec3(0.0);

	// ---- the frame, where it is only drawn
	if (drawn && kind <= 3) {
		float sill = kind == 3 ? 0.17 : 0.16;
		float head = kind == 3 ? 0.13 : 0.075;
		float post = side ? 0.17 : 0.11;
		if (end - abs(q.x) < post || q.y < sill || top - q.y < head) frame = true;
		// The rail over a wall throws its shadow on it, and so does the post beside it.
		else shade *= 1.0 - 0.45 * smoothstep(0.05, 0.0, top - head - q.y) - 0.25 * smoothstep(0.03, 0.0, end - post - abs(q.x));
	}
	if (frame) {
		rusty = 0.36;
		// Castings with their holes, and the pockets for a fork lift.
		vec2 c = vec2(end - abs(q.x), min(q.y, top - q.y));
		vec2 hole = side ? vec2(0.089, 0.052) : vec2(0.080, 0.052);
		if (c.x < 0.178 && c.y < 0.118 && an.y < 0.5) {
			rusty = 0.72;
			vec2 o = (c - hole) / (side ? vec2(0.040, 0.026) : vec2(0.032, 0.026));
			float in_ = 1.0 - smoothstep(0.8, 1.0 + 18.0 * g.x, length(o));
			shade *= 1.0 - 0.96 * in_;
			shade *= 1.0 - 0.35 * line(max(c.x - 0.176, c.y - 0.116), 0.004);
		}
		if (side && size.x < 4.0 && q.y < 0.125 && abs(abs(q.x) - 1.025) < 0.18) shade *= 0.10;
		// Black and yellow over the corners of a high one.
		if (size.y > 0.0 && top - q.y < 0.075 && c.x > 0.18 && c.x < 0.62 && an.y < 0.5) col = mix(vec3(0.62, 0.36, 0.01), vec3(0.018), step(0.5, fract((q.x + q.y) * 5.0)));
	}

	// ---- the folds
	float fold = 0.0;
	if (!frame && (kind == 1 || kind == 2)) {
		float pitch = kind == 1 ? 0.278 : 0.2218;
		float t = (side ? own.z : own.x) / pitch;
		fold = folds(t).x;
		float fine = 1.0 - smoothstep(0.22, 0.6, g.x / pitch);
		if (drawn) {
			float s = folds(t).y * fine;
			bend = (side ? vec3(0.0, 0.0, 1.0) : vec3(1.0, 0.0, 0.0)) * s * 0.52;
		}
		shade *= mix(0.90, 1.0 - 0.20 * fold, fine);
	} else if (!frame && kind == 3) {
		// Two leaves with five folds across the one and four across the other, rubber round them, and the rods.
		float y = fract((q.y - 0.42) / 0.44 + 0.5) * 0.44 - 0.22;
		bool flat_ = q.y < 0.3 || q.y > 2.27 || abs(q.x) < 0.074 || abs(q.x) > 1.033 || (q.x > 0.0 && abs(q.y - 1.30) < 0.2);
		float s = flat_ ? 0.0 : smoothstep(0.075, 0.035, abs(y));
		fold = s;
		float fine = 1.0 - smoothstep(0.05, 0.2, g.y);
		shade *= mix(0.92, 1.0 - 0.22 * s, fine);
		if (drawn) {
			if (!flat_ && abs(y) > 0.035 && abs(y) < 0.075) bend = vec3(0.0, -sign(y) * 0.6 * fine, 0.0);
			float gap = min(abs(q.x), min(1.109 - abs(q.x), min(q.y - 0.17, top - 0.13 - q.y)));
			float seal = line(gap, 0.013);
			col = mix(col, vec3(0.012), seal);
			if (UV.y > 0.9) {
				// From farther off, where the rods are too thin to be drawn as they are.
				float bar = min(abs(abs(q.x) - 0.88), abs(abs(q.x) - 0.20));
				col = mix(col, vec3(0.36, 0.37, 0.37), line(bar, 0.019) * 0.85);
				float handle = line(abs(q.y - 1.12), 0.018) * step(abs(abs(q.x) - 0.54), 0.34);
				col = mix(col, vec3(0.33, 0.34, 0.34), handle * 0.8);
			}
		}
	} else if (roof) {
		float t = own.z / 0.209;
		float fine = 1.0 - smoothstep(0.2, 0.55, g.x / 0.209);
		float in_ = step(abs(own.x), 1.10) * step(abs(own.z), size.x - 0.2);
		bend = vec3(0.0, 0.0, folds(t).y * 0.30 * fine * in_);
		fold = folds(t).x * in_;
		shade *= 1.0 - 0.14 * fold * fine;
		rusty = 0.30;
	} else if (kind == 5) {
		bare = true;
		col = mix(vec3(0.40, 0.41, 0.41), paint, step(0.62, size.w));          // some rods are painted with the rest
		metal = 0.35 * (1.0 - step(0.62, size.w));
		rusty = 0.35;
	} else if (kind == 6) {
		col = vec3(0.012); rough = 0.9; bare = true;
	} else if (kind == 7) {
		// The floor from below: cross members, a fifth of a meter and more apart, and dark between them.
		col = mix(vec3(0.05, 0.045, 0.04), vec3(0.012), step(0.25, fract(own.z / 0.29))); rough = 0.9; bare = true;
	}

	// ---- weather
	vec4 broad = texture(noise_tex, q * 0.17 + salt);
	vec4 grain = texture(noise_tex, q * 1.3 + salt * 1.7);
	if (!bare) {
		float gray = dot(col, vec3(0.3, 0.55, 0.15));
		float up = roof ? 1.0 : 0.35 + 0.35 * smoothstep(0.6, 2.6, q.y);
		// The sun takes the color out from the top down.
		col = mix(col, vec3(gray) * 0.55 + col * 0.62 + 0.012, old * up * (0.35 + 0.65 * broad.r));
		col *= 0.88 + 0.22 * broad.r;
		if (detail > 0.5 && !roof && !frame && kind < 3 && away < 90.0) {
			// Where a dent was beaten out and painted over, in a paint that was nearly the same.
			for (int i = 0; i < 2; i++) {
				float h = number(code, 3.0 + float(i) + n.x * 5.0 + n.z * 9.0);
				if (h < old * 0.55) {
					vec2 m = vec2((number(code, 11.0 + float(i) + n.x) - 0.5) * 1.6 * end, 0.5 + 1.5 * number(code, 17.0 + float(i) + n.x));
					vec2 w = vec2(0.25, 0.18) + vec2(0.55, 0.3) * number(code, 23.0 + float(i));
					vec2 e = w - abs(q - m);
					col *= mix(1.0, 0.72 + 0.5 * number(code, 29.0 + float(i)), clamp(min(e.x, e.y) / max(g.x, g.y) + 0.5, 0.0, 1.0));
				}
			}
			// Knocked in here and there.
			vec2 dent = lumps(q + salt * 3.0, 2.3);
			bend += (side ? vec3(0.0, dent.y, dent.x) : vec3(dent.x, dent.y, 0.0)) * 0.22 * old * smoothstep(0.5, 0.75, broad.g) * close;
		}
	}

	// ---- what is painted on it
	float pale = smoothstep(0.24, 0.32, dot(paint, vec3(0.3, 0.55, 0.15)));
	vec3 ink = mix(vec3(0.60, 0.60, 0.57), who.x == 3 ? vec3(0.02, 0.055, 0.16) : (who.x == 7 ? vec3(0.34, 0.03, 0.025) : vec3(0.025)), pale);
	float said = 0.0;
	if (side && an.y < 0.5 && kind <= 1) {
		if (who.x > 0 && who.x < 8 && (who.z & 8) != 0) {
			float w = size.x > 4.0 ? mix(6.0, 8.6, step(0.5, size.w)) : 4.1;
			float k = float(who.x - 1);
			said = laid(q, vec4(size.x > 4.0 ? -w * 0.5 - 0.55 : -w * 0.5 - 0.35, 1.28 + size.y * 0.5 - w * 0.094, w, w * 0.1875), vec4(mod(k, 2.0) * 512.0, floor(k * 0.5) * 96.0, 512.0, 96.0), g);
		}
		if (away < 70.0) {
			float three = size.x < 4.0 ? 0.0 : (size.y > 0.0 ? 2.0 : 1.0);
			if ((who.z & 4) != 0) {
				said = max(said, coded(q, vec2(size.x - 0.78, top - 0.36), vec2(0.105, 0.135), true, vec2(0.0, 11.0), g));
				vec2 u = vec2((q.x - (size.x - 0.42)) / 0.105, (top - 0.36 - q.y) / 0.135);
				if (u.x > 0.0 && u.x < 1.0 && u.y > 0.0 && u.y < 4.0) said = max(said, stencil(vec2(320.0 + three * 128.0 + floor(u.y) * 32.0 + u.x * 32.0, 464.0 + fract(u.y) * 40.0), g / vec2(0.105, 0.135) * vec2(32.0, 40.0)));
			} else {
				said = max(said, coded(q, vec2(size.x - 1.62, top - 0.34), vec2(0.112, 0.14), false, vec2(0.0, 11.0), g));
				said = max(said, laid(q, vec4(size.x - 0.82, top - 0.52, 0.448, 0.14), vec4(320.0 + three * 128.0, 464.0, 128.0, 40.0), g));
			}
		}
	} else if (kind == 3 && away < 60.0 && an.y < 0.75) {
		float three = size.x < 4.0 ? 0.0 : (size.y > 0.0 ? 2.0 : 1.0);
		// Between the rods of the leaf and over its handles; the number between two folds, the table where the leaf has none.
		said = coded(q, vec2(0.275, 2.013), vec2(0.070, 0.086), false, vec2(0.0, 4.0), g);
		said = max(said, coded(q, vec2(0.275, 1.920), vec2(0.070, 0.086), false, vec2(4.0, 11.0), g));
		said = max(said, laid(q, vec4(0.275, 1.824, 0.28, 0.086), vec4(320.0 + three * 128.0, 464.0, 128.0, 40.0), g));
		said = max(said, laid(q, vec4(0.285, 1.172, 0.488, 0.488), vec4(three * 256.0, 504.0, 256.0, 256.0), g) * 0.95);
		if (who.x > 0 && who.x < 8) said = max(said, laid(q, vec4(-0.835, 1.90, 0.59, 0.1106), vec4(mod(float(who.x - 1), 2.0) * 512.0, floor(float(who.x - 1) * 0.5) * 96.0, 512.0, 96.0), g));
		// The plate of its approval, in steel.
		vec4 plate = vec4(-0.69, 0.497, 0.285, 0.285);
		vec2 u = (q - plate.xy) / plate.zw;
		if (u.x > 0.0 && u.y > 0.0 && u.x < 1.0 && u.y < 1.0 && !frame) {
			col = mix(vec3(0.33, 0.33, 0.32), vec3(0.05), laid(q, plate, vec4(768.0, 504.0, 256.0, 256.0), g) * 0.8);
			metal = 0.4; rough = 0.4;
		}
	}
	// Yellow marks on a high one, where a driver under a bridge would like to know.
	if (size.y > 0.0 && away < 80.0 && !frame && (kind == 1 || kind == 3)) {
		vec4 on = kind == 3 ? vec4(-0.80, 2.27, 0.46, 0.17) : vec4(-size.x + 0.42, top - 0.42, 0.50, 0.19);
		vec2 u = (q - on.xy) / on.zw;
		if (u.x > 0.0 && u.y > 0.0 && u.x < 1.0 && u.y < 1.0) { col = mix(vec3(0.62, 0.37, 0.012), vec3(0.015), laid(q, on, vec4(0.0, 760.0, 256.0, 96.0), g)); said = 0.0; }
	}
	if (!frame && !bare) {
		// Vinyl and stencil paint come off in flakes, and from the outside of the folds first.
		float worn = smoothstep(0.62, 0.80, grain.g * 0.75 + old * 0.28 + 0.06 * (1.0 - fold));
		col = mix(col, ink * (0.9 + 0.12 * broad.r), said * (1.0 - 0.75 * worn * close) * (0.97 - 0.25 * old));
	}

	// ---- rust: it starts at the edges and the seams, and runs down
	if (kind < 6) {
		float low = roof ? 0.0 : smoothstep(0.55, 0.0, q.y - 0.12);
		float run = texture(noise_tex, vec2(q.x * 1.1, q.y * 0.045) + salt).g;
		float from = frame || roof || bare ? rusty : 0.12 + 0.36 * low;
		float r = smoothstep(0.80 - 0.10 * from, 0.92 - 0.10 * from, grain.g * 0.55 + broad.g * 0.40 + from * 0.42 * old + 0.16 * old);
		vec3 iron = mix(vec3(0.105, 0.036, 0.016), vec3(0.23, 0.085, 0.030), grain.r);
		col = mix(col, iron, r * (0.55 + 0.45 * close));
		metal *= 1.0 - r;
		rough = mix(rough + 0.22 * old, 0.92, r);
		if (!roof && !bare) {
			float streak = smoothstep(0.56, 0.78, run) * old * (0.25 + 0.5 * smoothstep(1.4, 2.6, q.y) + 0.35 * low);
			col = mix(col, mix(iron, col * 0.55, 0.45), streak * 0.55);
			// Splashed from below.
			col = mix(col, vec3(0.13, 0.11, 0.085), smoothstep(0.7, 0.0, q.y) * 0.22 * (0.4 + broad.r));
		} else if (roof) {
			// Dust lies in the folds.
			col = mix(col, vec3(0.20, 0.17, 0.135), (0.18 + 0.35 * old) * (0.35 + 0.65 * fold) * broad.r);
		}
	}
	col *= shade * 0.86;
	if (bend != vec3(0.0)) NORMAL = normalize(NORMAL + (VIEW_MATRIX * MODEL_MATRIX * vec4(bend, 0.0)).xyz * (FRONT_FACING ? 1.0 : -1.0));
	vec2 p = at + own.xz;
	if (wn.y > 0.7) wetten(p, col, rough, 0.6);
	else { col *= 1.0 - 0.14 * wet; rough = mix(rough, rough * 0.6, wet * 0.7); }
	if (snow > 0.0) snowed(p, wn.y, col, rough);
	ALBEDO = clamp(col, 0.0, 1.0);
	ROUGHNESS = clamp(rough, 0.05, 1.0);
	METALLIC = metal;
	SPECULAR = 0.4;
}
