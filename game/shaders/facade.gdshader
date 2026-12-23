shader_type spatial;
// Buildings beside the street. uv = metres along (plus 1000 for each side after the front) and up;
// uv2 = style + a random fraction, and the wall's height.
#include "common.gdshaderinc"

float box(vec2 q, vec2 h, vec2 px) {
	vec2 e = clamp((h - abs(q)) / px + 0.5, 0.0, 1.0);
	return e.x * e.y;
}
vec3 pick(float k, vec3 a, vec3 b, vec3 c, vec3 d) { return k < 0.25 ? a : (k < 0.5 ? b : (k < 0.75 ? c : d)); }
varying vec3 wn;
varying vec3 wp;
varying float on;
void vertex() { wn = NORMAL; wp = VERTEX; on = powered((MODEL_MATRIX * vec4(VERTEX, 1.0)).xz); }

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
	float metal = 0.0;
	vec3 glow = vec3(0.0);
	vec2 grid = vec2(3.0, 3.5);
	vec2 win = vec2(0.58, 0.95);
	bool shop = false;
	bool brick = false;
	if (style == 0) { col = pick(key, vec3(0.30, 0.105, 0.07), vec3(0.36, 0.17, 0.10), vec3(0.24, 0.10, 0.075), vec3(0.42, 0.29, 0.19)); shop = front; brick = true; grid.x = 2.4 + k2 * 0.6; }
	else if (style == 1) { col = pick(key, vec3(0.50, 0.47, 0.41), vec3(0.42, 0.40, 0.37), vec3(0.55, 0.50, 0.42), vec3(0.36, 0.33, 0.30)); shop = front; grid.x = 2.9; win = vec2(0.75, 1.05); }
	else if (style == 2) { col = pick(key, vec3(0.42, 0.42, 0.41), vec3(0.50, 0.46, 0.40), vec3(0.20, 0.22, 0.24), vec3(0.33, 0.20, 0.15)); grid = vec2(1.55, 3.6); win = vec2(0.72, 1.18); }
	else if (style == 3) { col = pick(key, vec3(0.27, 0.095, 0.065), vec3(0.30, 0.12, 0.08), vec3(0.25, 0.10, 0.07), vec3(0.32, 0.13, 0.085)); brick = true; grid = vec2(3.3, 3.9); win = vec2(0.85, 1.35); }
	else if (style == 4) { col = pick(key, vec3(0.50, 0.45, 0.37), vec3(0.38, 0.17, 0.12), vec3(0.45, 0.47, 0.46), vec3(0.58, 0.54, 0.46)); shop = front; grid = vec2(3.4, 4.8); win = vec2(0.0); }
	else if (style == 5) { col = pick(key, vec3(0.45, 0.47, 0.48), vec3(0.50, 0.48, 0.42), vec3(0.28, 0.33, 0.38), vec3(0.55, 0.55, 0.53)); grid = vec2(9.0, 20.0); win = vec2(0.0); }
	else { col = pick(key, vec3(0.52, 0.49, 0.43), vec3(0.47, 0.42, 0.36), vec3(0.56, 0.55, 0.52), vec3(0.42, 0.37, 0.32)); grid = vec2(6.0, 20.0); win = vec2(0.0); }
	vec3 wall = col;
	float n = texture(noise_tex, vec2(uv.x + key * 40.0, uv.y) * 0.05).r;
	float g = texture(noise_tex, uv * 0.8).g;
	if (brick) {
		vec2 t = uv / vec2(0.215, 0.072);
		t.x += 0.5 * mod(floor(t.y), 2.0);
		vec2 q = abs(fract(t) - 0.5);
		float m = max(step(0.465, q.x), step(0.43, q.y));
		col *= mix(1.0, 0.72 + 0.5 * hash(floor(t)), fine);
		col = mix(col, vec3(0.42, 0.39, 0.35), m * 0.55 * fine);
	} else if (style == 5) {
		col *= 0.90 + 0.16 * abs(sin(uv.x * 10.0)) * fine;   // ribbed metal
		rough = 0.5; metal = 0.2;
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
	vec2 cell = floor(uv / grid);
	vec2 q = (fract(uv / grid) - 0.5) * grid;
	float h = hash(cell + vec2(key * 971.0, side * 31.0));
	if (uv.y > 0.0) {
		if (shop && cell.y < 0.5) {
			// Shopfront: plate glass over a low stall, a door in one bay, a sign band above.
			float open = box(q - vec2(0.0, -0.22), vec2(grid.x * 0.46, 1.32), px);
			float mull = line(abs(q.x), 0.03) + line(abs(q.y - 0.55), 0.03);
			glass = open * (1.0 - clamp(mull, 0.0, 1.0));
			col = mix(col, vec3(0.07, 0.07, 0.075), open);
			float fascia = box(vec2(uv.x - 0.0, uv.y - 3.42), vec2(500.0, 0.36), px);
			if (style != 4) col = mix(col, pick(k2, vec3(0.06, 0.12, 0.09), vec3(0.30, 0.05, 0.05), vec3(0.05, 0.07, 0.14), vec3(0.10, 0.095, 0.09)), fascia);
			glow += vec3(1.0, 0.80, 0.55) * step(0.25, hash(vec2(key * 311.0, 4.0))) * night * on * glass * 0.9 * (0.5 + 0.5 * texture(noise_tex, uv * 0.23).r);
		} else if (win.x > 0.0 && top > 1.3 && (front || h > 0.35 || style >= 2)) {
			vec2 c = q - vec2(0.0, 0.12);
			float w = box(c, win, px);
			float sill = box(c + vec2(0.0, win.y + 0.09), vec2(win.x + 0.12, 0.08), px) + (brick || style == 1 ? box(c - vec2(0.0, win.y + 0.12), vec2(win.x + 0.1, 0.12), px) : 0.0);
			col = mix(col, vec3(0.50, 0.47, 0.42), clamp(sill, 0.0, 1.0) * (style == 2 ? 0.0 : 1.0));
			float bars = style == 3 ? max(line(abs(fract(c.x / 0.42 + 0.5) - 0.5) * 0.42, 0.018), line(abs(fract(c.y / 0.45) - 0.5) * 0.45, 0.018)) : line(abs(c.y), 0.03);
			col = mix(col, style == 3 ? vec3(0.13, 0.16, 0.15) : (style == 2 ? vec3(0.10) : vec3(0.42, 0.41, 0.38)), w);
			glass = box(c, win - 0.055, px) * (1.0 - bars);
			float blind = step(0.5, h) * step(win.y * (1.0 - 1.6 * fract(h * 17.0)), c.y);
			col = mix(col, vec3(0.42, 0.40, 0.35), glass * blind);
			glass *= 1.0 - 0.6 * blind;
			float lit = step(style == 2 ? 0.72 : 0.68, fract(h * 7.3));
			glow += mix(vec3(1.0, 0.70, 0.40), vec3(0.80, 0.90, 1.0), style == 2 ? 0.8 : step(0.8, h)) * lit * night * on * (glass + 0.4 * blind * w) * (0.25 + 0.5 * h);
		} else if (style == 6 && front) {
			float e = box(vec2(q.x, uv.y - 1.6), vec2(2.4, 1.6), px) * step(0.62, h);
			glass = e * (1.0 - clamp(line(abs(fract(q.x / 1.2) - 0.5) * 1.2, 0.03) + line(abs(uv.y - 2.4), 0.03), 0.0, 1.0));
			col = mix(col, vec3(0.08), e);
			glow += vec3(1.0, 0.93, 0.8) * night * on * glass;
		} else if (style == 5 && front) {
			float dock = box(vec2(q.x, uv.y - 1.9), vec2(1.7, 1.75), px) * step(0.45, h);
			col = mix(col, vec3(0.60, 0.60, 0.57) * (0.82 + 0.18 * step(0.06, fract(uv.y / 0.5))), dock);
		}
	}
	col = mix(col, mix(vec3(0.030, 0.040, 0.050), vec3(0.09, 0.10, 0.105), h), glass);
	rough = mix(rough, 0.07, glass);
	metal = mix(metal, 0.25, glass);
	glow += wall * vec3(0.055, 0.043, 0.030) * night * 0.5 * exp(-max(uv.y, 0.0) * 0.16);
	ALBEDO = col * 0.74;
	ROUGHNESS = rough;
	METALLIC = metal;
	EMISSION = glow;
}
