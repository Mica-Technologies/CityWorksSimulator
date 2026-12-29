shader_type spatial;
// Buildings beside the street. uv = metres along (plus 1000 for each side after the front) and up;
// uv2 = style + a random fraction, and the wall's height.
#include "common.gdshaderinc"
// How bright the day is: rooms are lit by it.
global uniform float day_in;

float box(vec2 q, vec2 h, vec2 px) {
	vec2 e = clamp((h - abs(q)) / px + 0.5, 0.0, 1.0);
	return e.x * e.y;
}
vec3 pick(float k, vec3 a, vec3 b, vec3 c, vec3 d) { return k < 0.25 ? a : (k < 0.5 ? b : (k < 0.75 ? c : d)); }
/// What is seen through a pane into the room behind it. `p` on the glass from the room's middle, `d` the
/// way in, `half_` the room's half width and height.
vec3 room(vec2 p, vec3 d, vec2 half_, float deep, float h, float kind) {
	vec3 inv = 1.0 / max(abs(d), vec3(0.0001));
	vec2 t2 = (half_ - p * sign(d.xy)) * inv.xy;
	float tz = deep * inv.z;
	float t = min(min(t2.x, t2.y), tz);
	vec3 at = vec3(p, 0.0) + d * t;
	vec3 paint = mix(vec3(0.55, 0.50, 0.42), vec3(0.40, 0.46, 0.50), step(0.5, fract(h * 13.7)));
	paint = mix(paint, vec3(0.58, 0.57, 0.54), step(0.6, fract(h * 5.3)));
	vec3 c = paint;
	if (t == t2.y) c = d.y < 0.0 ? mix(vec3(0.20, 0.13, 0.08), vec3(0.22, 0.23, 0.25), kind) : vec3(0.72) + vec3(1.6) * kind * step(abs(at.x), 0.6) * step(fract(at.z / 2.4), 0.25);
	else if (t == tz) {
		// A door, a picture, shelves.
		c *= 0.92;
		float dx = at.x - (fract(h * 91.0) - 0.5) * half_.x;
		c = mix(c, vec3(0.16, 0.10, 0.06), step(abs(dx), 0.45) * step(at.y, half_.y * 0.35) * step(0.45, fract(h * 23.0)));
		c = mix(c, vec3(0.20, 0.22, 0.26) + 0.2 * vec3(fract(h * 31.0), fract(h * 47.0), fract(h * 59.0)), step(abs(dx - 1.1), 0.35) * step(abs(at.y - 0.25), 0.28));
	}
	// Something stands part of the way in: desks, chairs, shelves, goods.
	float tf = (0.9 + 1.4 * fract(h * 71.0)) * inv.z;
	if (tf < t) {
		vec2 q = p + d.xy * tf;
		float slot = floor(q.x / 0.42 + h * 40.0);
		float tall = -half_.y + (0.55 + 0.75 * fract(sin(slot * 12.99 + h * 78.2) * 437.5)) * mix(1.0, 1.35, 1.0 - kind);
		if (q.y < tall && fract(sin(slot * 4.1 + h * 9.0) * 91.7) > 0.35) { c = mix(vec3(0.10, 0.075, 0.055), vec3(0.24, 0.20, 0.18), fract(slot * 0.37)); t = tf; }
	}
	return c * (0.30 + 0.70 * exp(-t * abs(d.z) * 0.32));
}
varying vec3 wn;
varying vec3 wp;
varying float on;
void vertex() { wn = NORMAL; wp = VERTEX; on = powered((MODEL_MATRIX * vec4(VERTEX, 1.0)).xz - NORMAL.xz * 4.0); }

void fragment() {
	int style = int(floor(UV2.x + 0.001));
	float key = fract(UV2.x + 0.001);
	float k2 = fract(key * 37.7);
	float side = floor((UV.x + 200.0) / 1000.0);
	vec2 uv = vec2(UV.x - side * 1000.0, UV.y);
	bool front = side < 0.5;
	float H = UV2.y;
	vec2 px = max(fwidth(vec2(UV.x, UV.y)), vec2(0.002));
	float fine = clamp(0.06 / max(px.x, px.y), 0.0, 1.0);
	vec3 col = vec3(0.5);
	float rough = 0.9;
	float metal;
	vec3 glow = vec3(0.0);
	vec2 grid = vec2(3.0, 3.5);
	vec2 win = vec2(0.58, 0.95);
	bool shop = false;
	bool curtain = false;        // glass from floor to floor
	bool brick = false;
	if (style == 0) { col = pick(key, vec3(0.30, 0.105, 0.07), vec3(0.36, 0.17, 0.10), vec3(0.24, 0.10, 0.075), vec3(0.42, 0.29, 0.19)); shop = front; brick = true; grid.x = 2.4 + k2 * 0.6; }
	else if (style == 1) { col = pick(key, vec3(0.50, 0.47, 0.41), vec3(0.42, 0.40, 0.37), vec3(0.55, 0.50, 0.42), vec3(0.36, 0.33, 0.30)); shop = front; grid.x = 2.9; win = vec2(0.75, 1.05); }
	else if (style == 2) { col = pick(key, vec3(0.42, 0.42, 0.41), vec3(0.50, 0.46, 0.40), vec3(0.20, 0.22, 0.24), vec3(0.33, 0.20, 0.15)); grid = vec2(1.55, 3.6); win = vec2(0.72, 1.18); }
	else if (style == 3) { col = pick(key, vec3(0.27, 0.095, 0.065), vec3(0.30, 0.12, 0.08), vec3(0.25, 0.10, 0.07), vec3(0.32, 0.13, 0.085)); brick = true; grid = vec2(3.3, 3.9); win = vec2(0.85, 1.35); }
	else if (style == 4) { col = pick(key, vec3(0.50, 0.45, 0.37), vec3(0.38, 0.17, 0.12), vec3(0.45, 0.47, 0.46), vec3(0.58, 0.54, 0.46)); shop = front; grid = vec2(3.4, 4.8); win = vec2(0.0); }
	else if (style == 5) { col = pick(key, vec3(0.45, 0.47, 0.48), vec3(0.50, 0.48, 0.42), vec3(0.28, 0.33, 0.38), vec3(0.55, 0.55, 0.53)); grid = vec2(9.0, 20.0); win = vec2(0.0); }
	else if (style >= 7) {
		// The Southwest's: plaster, concrete panels and glass.
		col = pick(key, vec3(0.66, 0.56, 0.43), vec3(0.56, 0.42, 0.30), vec3(0.70, 0.64, 0.54), vec3(0.60, 0.47, 0.38));
		if (style == 7) { shop = front; grid.x = 2.9 + k2; win = vec2(0.52 + 0.2 * k2, 0.80); if (key > 0.7 && k2 > 0.5) col = pick(k2 * 2.0 - 1.0, vec3(0.34, 0.45, 0.43), vec3(0.62, 0.36, 0.26), vec3(0.70, 0.55, 0.28), vec3(0.42, 0.44, 0.47)); }
		else if (style == 8) { shop = front; grid.x = 3.8; win = vec2(0.0); }
		else if (style == 9) { col = pick(key, vec3(0.62, 0.60, 0.55), vec3(0.56, 0.52, 0.45), vec3(0.66, 0.65, 0.62), vec3(0.52, 0.50, 0.46)); grid = vec2(7.4, 30.0); win = vec2(0.0); }
		else if (style == 10) { grid = vec2(6.0, 30.0); win = vec2(0.0); }
		else if (style == 11) { col = pick(key, vec3(0.70, 0.65, 0.57), vec3(0.58, 0.50, 0.40), vec3(0.74, 0.72, 0.68), vec3(0.50, 0.40, 0.33)); grid = vec2(3.0 + k2, 3.7); win = vec2(1.22, 0.98); }
		else if (style == 12) { curtain = k2 > 0.5; col = pick(key, vec3(0.62, 0.50, 0.35), vec3(0.72, 0.68, 0.61), vec3(0.46, 0.33, 0.25), vec3(0.56, 0.54, 0.52)); grid = vec2(3.9, 3.3); win = curtain ? vec2(1.90, 1.52) : vec2(1.55, 1.12); }
		else if (style == 13) { col = vec3(0.56, 0.53, 0.47); grid = vec2(8.4, 3.15); win = vec2(0.0); }
		else { grid = vec2(4.2, 3.05); win = vec2(0.0); }
		col *= 0.80;
	}
	else { col = pick(key, vec3(0.52, 0.49, 0.43), vec3(0.47, 0.42, 0.36), vec3(0.56, 0.55, 0.52), vec3(0.42, 0.37, 0.32)); grid = vec2(6.0, 20.0); win = vec2(0.0); }
	vec3 wall = col;
	float n = texture(noise_tex, vec2(uv.x + key * 40.0, uv.y) * 0.05).r;
	float g = texture(noise_tex, uv * 0.8).g;
	vec2 joint = vec2(0.0);      // how the face of a brick turns in at its edges
	if (brick) {
		vec2 t = uv / vec2(0.215, 0.072);
		t.x += 0.5 * mod(floor(t.y), 2.0);
		vec2 q = abs(fract(t) - 0.5);
		// Mortar thinner than a pixel melts into the wall: drawn sharp, the courses would swim.
		vec2 gap = vec2(0.0075, 0.0050);
		vec2 mj = clamp((gap - (0.5 - q) * vec2(0.215, 0.072)) / px + 0.5, 0.0, 1.0) * min(vec2(1.0), 2.0 * gap / px);
		float sharp = smoothstep(0.050, 0.014, max(px.x, px.y));
		float m = mix(0.16, max(mj.x, mj.y), sharp);
		col *= mix(0.97, 0.72 + 0.5 * hash(floor(t)), sharp);
		col = mix(col, vec3(0.42, 0.39, 0.35), m * 0.55);
		joint = sign(fract(t) - 0.5) * vec2(smoothstep(0.38, 0.47, q.x), smoothstep(0.28, 0.45, q.y)) * sharp;
	} else if (style == 5) {
		col *= 0.90 + 0.16 * abs(sin(uv.x * 10.0)) * fine;   // ribbed metal
		rough = 0.6;               // painted: the steel under it does not show
	} else if (style >= 7) {
		col *= 0.92 + 0.14 * texture(noise_tex, uv * 1.4).g * fine + 0.06 * texture(noise_tex, vec2(uv.x * 0.45, uv.y * 0.03)).r;
		if (style == 9) {
			// Panels cast on the ground and stood up, a band of paint across them.
			col *= 1.0 - 0.45 * line(abs(fract(uv.x / 7.4) - 0.5) * 7.4 - 3.7, 0.02);
			vec3 paint = pick(k2, vec3(0.10, 0.22, 0.34), vec3(0.42, 0.17, 0.09), vec3(0.16, 0.30, 0.25), vec3(0.45, 0.36, 0.20));
			col = mix(col, paint, step(abs(uv.y - (H - 1.9)), 0.55));
		} else if (style == 10) {
			col = mix(col, wall * vec3(0.62, 0.56, 0.50), step(uv.y, 1.3));
			col *= 1.0 - 0.35 * line(abs(uv.y - H * 0.62), 0.05);
		} else if (style == 12) col *= 1.0 - 0.22 * step(abs(fract(uv.x / 3.9) - 0.5), 0.455);
	} else {
		col *= 1.0 - 0.25 * max(line(abs(fract(uv.y / 0.61) - 0.5) * 0.61, 0.006), 0.0) * fine;
	}
	col *= 0.80 + 0.30 * n + 0.12 * (g - 0.5);
	col *= 0.86 + 0.14 * smoothstep(0.0, 1.6, uv.y);
	// Cornice and floor bands.
	float top = H - uv.y;
	if (style <= 1) { col = mix(col, vec3(0.52, 0.49, 0.43) * (0.85 + 0.2 * n), step(top, 0.75) * step(0.12, top)); col *= 1.0 - 0.5 * step(abs(top - 0.8), 0.06); }
	else if (style == 4 && front) { col = mix(col, vec3(0.14, 0.15, 0.17), step(top, 1.3) * step(0.1, top)); }
	else if (style == 6 && front) { col = mix(col, wall * 0.55, step(uv.y, 1.1)); }
	float glass = 0.0;
	vec3 inside = vec3(0.0);
	float seen = 0.0;            // how much of a room shows
	vec2 shift = vec2(0.0);      // where the glass is, set back in the wall
	vec3 way = vec3(0.0, 0.0, 1.0);
	vec3 along = vec3(1.0, 0.0, 0.0);
	bool deep = detail > 0.5 && -VERTEX.z < 160.0;
	if (deep) {
		vec3 d = -(INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz;
		along = normalize(cross(vec3(0.0, 1.0, 0.0), wn));
		along *= sign(dot(along, dFdx(wp) * dFdx(UV.x) + dFdy(wp) * dFdy(UV.x)));
		way = vec3(dot(d, along), d.y, max(-dot(d, wn), 0.05));
		shift = clamp(way.xy / way.z, vec2(-4.0), vec2(4.0)) * (style == 2 || style == 12 ? 0.05 : 0.13);
	}
	vec2 cell = floor(uv / grid);
	vec2 q = (fract(uv / grid) - 0.5) * grid;
	float h = hash(cell + vec2(key * 971.0, side * 31.0));
	if (uv.y > 0.0) {
		if (shop && cell.y < 0.5) {
			// Shopfront: plate glass over a low stall, a door in one bay, a sign band above.
			float open = box(q - vec2(0.0, -0.22), vec2(grid.x * 0.46, 1.32), px);
			float mull = line(abs(q.x), 0.03) + line(abs(q.y - 0.55), 0.03);
			glass = open * (1.0 - clamp(mull, 0.0, 1.0));
			if (deep) {
				vec2 s = q + shift;
				float in_ = box(s - vec2(0.0, -0.22), vec2(grid.x * 0.46, 1.32), px);
				mull = line(abs(s.x), 0.03) + line(abs(s.y - 0.55), 0.03);
				glass = open * in_ * (1.0 - clamp(mull, 0.0, 1.0));
				inside = room(s, way, grid * 0.5, 5.0, hash(vec2(floor((cell.x + key * 90.0) / 2.0), side)), 1.0);
				seen = 1.0;
			}
			col = mix(col, vec3(0.07, 0.07, 0.075), open);
			float fascia = box(vec2(uv.x - 0.0, uv.y - 3.42), vec2(500.0, 0.36), px);
			if (style != 4) col = mix(col, pick(k2, vec3(0.06, 0.12, 0.09), vec3(0.30, 0.05, 0.05), vec3(0.05, 0.07, 0.14), vec3(0.10, 0.095, 0.09)), fascia);
			glow += vec3(1.0, 0.80, 0.55) * step(0.25, hash(vec2(key * 311.0, 4.0))) * night * on * glass * 0.9 * (0.5 + 0.5 * texture(noise_tex, uv * 0.23).r);
		} else if (style == 13) {
			// Decks open on every side between their low walls.
			float open = box(q - vec2(0.0, 0.42), vec2(3.95, 0.72), px) * step(0.8, top);
			float lamp = box(vec2(fract(uv.x / 2.8) - 0.5, q.y - 0.92) * vec2(2.8, 1.0), vec2(0.5, 0.05), px);
			col = mix(col, vec3(0.045, 0.042, 0.038) + 0.05 * smoothstep(0.2, 0.8, texture(noise_tex, vec2(uv.x * 0.09, cell.y * 0.37)).g), open);
			glow += vec3(1.0, 0.90, 0.72) * open * night * on * (0.10 + 1.6 * lamp);
		} else if (style == 14) {
			// A door and a window to each room.
			if (front || side > 1.5 && side < 2.5) {
				float d = box(q - vec2(-1.1, -0.42), vec2(0.45, 1.05), px);
				float w = box(q - vec2(0.75, -0.10), vec2(0.95, 0.68), px);
				col = mix(col, pick(k2, vec3(0.10, 0.27, 0.29), vec3(0.42, 0.13, 0.07), vec3(0.50, 0.34, 0.12), vec3(0.13, 0.17, 0.24)), d);
				col = mix(col, vec3(0.40, 0.37, 0.31), w);
				glass = box(q - vec2(0.75, -0.10), vec2(0.88, 0.61), px);
				float drape = step(fract(h * 9.0) * 1.6 - 0.9, q.x - 0.75);
				col = mix(col, vec3(0.46, 0.39, 0.30) * (0.8 + 0.2 * abs(sin(q.x * 32.0))), glass * drape);
				glow += vec3(1.0, 0.70, 0.40) * step(0.55, h) * night * on * glass * (0.25 + 0.35 * drape);
				glow += vec3(1.0, 0.78, 0.50) * night * on * 0.35 * exp(-5.0 * length(q - vec2(-1.1, 0.85)));
				glass *= 1.0 - 0.7 * drape;
			}
		} else if (win.x > 0.0 && top > 1.3 && (front || h > 0.35 || style >= 2)) {
			vec2 c = q - vec2(0.0, 0.12);
			float w = box(c, win, px);
			float sill = box(c + vec2(0.0, win.y + 0.09), vec2(win.x + 0.12, 0.08), px) + (brick || style == 1 ? box(c - vec2(0.0, win.y + 0.12), vec2(win.x + 0.1, 0.12), px) : 0.0);
			col = mix(col, vec3(0.50, 0.47, 0.42), clamp(sill, 0.0, 1.0) * (style == 2 ? 0.0 : 1.0));
			vec2 c0 = c;
			if (deep) {
				c += shift;
				inside = room(c, way, grid * 0.5, 3.2 + 2.0 * h, h, style == 2 || style == 3 ? 1.0 : 0.0);
				seen = 1.0;
			}
			float bars = style == 3 ? max(line(abs(fract(c.x / 0.42 + 0.5) - 0.5) * 0.42, 0.018), line(abs(fract(c.y / 0.45) - 0.5) * 0.45, 0.018)) : line(abs(c.y), 0.03);
			col = mix(col, style == 3 ? vec3(0.13, 0.16, 0.15) : (style == 2 ? vec3(0.10) : vec3(0.42, 0.41, 0.38)), w);
			glass = box(c, win - 0.055, px) * (1.0 - bars);
			if (deep) {
				// The sides of the opening, in their own shade.
				float past = w * (1.0 - box(c, win, px));
				col = mix(col, wall * 0.55, past);
				col *= 1.0 - 0.35 * w * (1.0 - past) * smoothstep(0.30, 0.0, win.y - c.y);
				glass *= w;
			}
			float blind = step(0.5, h) * (deep ? w * box(c, win - 0.055, px) : 1.0) * step(win.y * (1.0 - 1.6 * fract(h * 17.0)), c.y);
			col = mix(col, vec3(0.42, 0.40, 0.35) * (deep ? 0.86 + 0.14 * smoothstep(0.2, 0.5, abs(fract(c.y / 0.05) - 0.5)) * fine : 1.0), glass * blind);
			glass *= 1.0 - 0.6 * blind;
			seen *= 1.0 - blind;
			float lit = step(style == 2 ? 0.72 : (style == 12 ? 0.50 : 0.68), fract(h * 7.3));
			if (curtain) seen *= 0.25;
			glow += mix(vec3(1.0, 0.70, 0.40), vec3(0.80, 0.90, 1.0), style == 2 ? 0.8 : step(0.8, h)) * lit * night * on * (glass + 0.4 * blind * w) * (0.25 + 0.5 * h);
		} else if ((style == 6 || style == 10) && front) {
			float e = box(vec2(q.x, uv.y - 1.6), vec2(2.4, 1.6), px) * step(0.62, h);
			glass = e * (1.0 - clamp(line(abs(fract(q.x / 1.2) - 0.5) * 1.2, 0.03) + line(abs(uv.y - 2.4), 0.03), 0.0, 1.0));
			col = mix(col, vec3(0.08), e);
			glow += vec3(1.0, 0.93, 0.8) * night * on * glass;
		} else if ((style == 5 || style == 9) && front && abs(uv.x) < 400.0) {
			float dock = box(vec2(q.x, uv.y - 1.9), vec2(1.7, 1.75), px) * step(0.45, h);
			col = mix(col, vec3(0.60, 0.60, 0.57) * (0.82 + 0.18 * step(0.06, fract(uv.y / 0.5))), dock);
		}
	}
	col = mix(col, mix(vec3(0.030, 0.040, 0.050), vec3(0.09, 0.10, 0.105), h) * (1.0 - 0.7 * seen), glass);
	if (seen > 0.0) {
		// By day the rooms are dim beside the street; at night the lit ones shine out.
		float ndv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
		float through = 1.0 - 0.75 * pow(1.0 - ndv, 3.0);
		glow = glow * mix(vec3(1.0), inside * 2.6, seen) + inside * glass * seen * through * (1.0 - night) * day_in * 0.30;
	}
	if (detail > 0.5) {
		float close = 1.0 - smoothstep(10.0, 40.0, -VERTEX.z);
		if (close > 0.0 && glass < 0.5 && deep) {
			vec2 s = joint * 0.55 + stones(uv, 0.5) * 0.10;
			NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(along * s.x + vec3(0.0, s.y, 0.0), 0.0)).xyz * close);
		}
		// Old plate glass is not quite flat.
		if (glass > 0.5) NORMAL = normalize(NORMAL + 0.012 * (texture(noise_n, uv * 0.18 + key).baa - 0.5));
	}
	if (style == 12) {
		glow *= vec3(0.55, 0.43, 0.30);      // curtains are drawn before most lamps
		// The top of a hotel is lit all round, and so is a line up each of its edges.
		float crown = step(top, 3.4) * step(1.5, top);
		glow += mix(vec3(1.0, 0.72, 0.36), pick(key, vec3(1.0, 0.62, 0.25), vec3(0.45, 0.65, 1.0), vec3(1.0, 0.35, 0.45), vec3(0.85, 0.55, 1.0)), 0.75) * night * on * crown * 0.45;
	}
	if (curtain) col = mix(col, pick(key, vec3(0.30, 0.19, 0.07), vec3(0.05, 0.12, 0.19), vec3(0.17, 0.10, 0.06), vec3(0.06, 0.13, 0.13)) * (0.75 + 0.5 * h), glass);
	rough = mix(rough, 0.07, glass);
	metal = curtain ? 0.12 * glass : 0.0;      // only coated glass mirrors more than plain
	glow += wall * vec3(0.055, 0.043, 0.030) * night * 0.5 * exp(-max(uv.y, 0.0) * 0.16);
	ALBEDO = clamp(col * 0.74, 0.0, 1.0);
	ROUGHNESS = clamp(rough, 0.02, 1.0);
	METALLIC = metal;
	EMISSION = clamp(glow, 0.0, 12.0);
	SPECULAR = mix(0.4, 0.85, glass);
}
