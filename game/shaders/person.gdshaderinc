// A whole person. uv2.x says what a point is: 0 skin, 1 the face, 2 top, 3 trousers or skirt, 4 hair,
// 5 leather and soles, 6 things carried. uv is in metres: round from the front and up the body, or on the face
// from between the eyes. The features of the face and the cut of the clothes are drawn here.
#include "common.gdshaderinc"
instance uniform vec4 eyes = vec4(0.2, 0.12, 0.06, 0.5);     // colour; a: how heavy the brows are
instance uniform vec4 lips = vec4(0.5, 0.25, 0.2, 0.0);      // colour; a: stubble
instance uniform vec4 hair = vec4(0.1, 0.07, 0.05, 0.0);     // colour; a: age, 0 to 1
instance uniform vec4 under = vec4(0.8, 0.8, 0.8, 0.0);      // the shirt under a jacket, or a second colour; a: cut of the top
instance uniform vec4 tie = vec4(0.3, 0.05, 0.05, 0.0);      // a: 1 when there is one
instance uniform float odd = 0.0;
varying flat float what;
varying vec3 shade;
void vertex() {
	what = UV2.x;
	shade = COLOR.rgb;
}
float ln(float d, float w) { return line(abs(d), w); }
float ell(vec2 p, vec2 r) { return (length(p / r) - 1.0) * min(r.x, r.y); }
float ink(float d) { return 1.0 - smoothstep(-0.0006, 0.0010 + fwidth(d) * 0.7, d); }
void fragment() {
	vec3 col = shade;
	float rough = 0.85;
	float spec = 0.3;
	vec2 p = UV;
	int k = int(what + 0.5);
	float near = detail > 0.5 ? 1.0 - smoothstep(6.0, 18.0, -VERTEX.z) : 0.0;
	if (k <= 1) {
		rough = 0.52;
		spec = 0.35;
		float n = texture(noise_tex, p * 3.0 + odd).r;
		col *= 0.93 + 0.14 * n;
		if (k == 1 && UV2.y > 0.02) {
			vec2 q = vec2(abs(p.x), p.y);
			// Warmer cheeks, nose and ears; darker round the eyes, more so with age.
			col = mix(col, col * vec3(1.18, 0.82, 0.78), 0.45 * exp(-dot(vec2(q.x - 0.040, q.y + 0.028) / 0.022, vec2(q.x - 0.040, q.y + 0.028) / 0.022)) + 0.35 * exp(-dot(vec2(q.x, q.y + 0.030) / 0.013, vec2(q.x, q.y + 0.030) / 0.013)));
			col *= 1.0 - (0.16 + 0.20 * hair.a) * exp(-dot((q - vec2(0.031, -0.009)) / vec2(0.016, 0.009), (q - vec2(0.031, -0.009)) / vec2(0.016, 0.009)));
			// Lines of age beside the mouth and across the brow.
			float fold = ln(q.x - 0.026 - (-q.y - 0.034) * 0.30, 0.0011) * step(-0.066, q.y) * step(q.y, -0.034);
			float brow_lines = ln(abs(fract((q.y - 0.040) / 0.010) - 0.5) * 0.010, 0.0006) * step(0.040, q.y) * step(q.y, 0.068) * step(q.x, 0.038);
			col *= 1.0 - hair.a * (0.28 * fold + 0.16 * brow_lines);
			// Stubble or a shaved shadow.
			float jaw = smoothstep(-0.040, -0.052, q.y + 0.10 * max(0.0, 0.03 - q.x) - 0.12 * max(0.0, q.x - 0.045)) * (1.0 - ink(ell(p - vec2(0.0, -0.060), vec2(0.024, 0.008))));
			col = mix(col, mix(col, hair.rgb, 0.55), lips.a * jaw * (0.55 + 0.45 * texture(noise_tex, p * 9.0).g));
			// Lips, with the line between them.
			float bow = -0.0555 + 0.0018 * cos(min(q.x, 0.02) * 260.0) * step(q.x, 0.012);
			float mouth = max(ell(p - vec2(0.0, -0.0600), vec2(0.0235, 0.0085)), q.y - bow);
			col = mix(col, lips.rgb, ink(mouth) * 0.55);
			col *= 1.0 - 0.65 * ln(q.y + 0.0600 - q.x * q.x * 2.0, 0.0008) * step(q.x, 0.0235);
			// Nostrils.
			col *= 1.0 - 0.6 * ink(ell(q - vec2(0.0068, -0.0375), vec2(0.0036, 0.0019)));
			// Brows.
			float arch = 0.0165 + 0.004 * sin((q.x - 0.012) * 75.0);
			float bw = 0.0014 + 0.0026 * eyes.a;
			float brow = max(abs(q.y - arch) - bw * smoothstep(0.052, 0.040, q.x), max(0.0125 - q.x, q.x - 0.050));
			col = mix(col, hair.rgb * 0.8, ink(brow) * 0.85);
			// Eyes: white, iris, pupil, a dark upper lid. They blink now and then.
			vec2 e = q - vec2(0.0315, 0.0);
			float t = fract(TIME * 0.23 + odd * 3.1);
			float open = 1.0 - smoothstep(0.0, 0.012, t) * (1.0 - smoothstep(0.018, 0.034, t));
			float lid = max(length(e - vec2(0.0, -0.0075)) - 0.0158, length(e - vec2(0.0, 0.0085)) - 0.0158);
			lid = max(lid, e.y - mix(-0.006, 0.02, open));
			float in_ = ink(lid);
			vec3 ball = vec3(0.62, 0.60, 0.57);
			vec2 g = vec2(p.x < 0.0 ? -e.x : e.x, e.y) - vec2(0.0015 * sin(TIME * 0.31 + odd * 9.0), 0.0004);
			float r = length(g);
			ball = mix(ball, eyes.rgb * (0.6 + 0.8 * smoothstep(0.002, 0.006, r)), ink(r - 0.0063));
			ball = mix(ball, vec3(0.006), ink(r - 0.0026));
			ball *= 0.55 + 0.45 * smoothstep(0.007, 0.001, e.y);
			col = mix(col, ball, in_);
			col = mix(col, vec3(0.03, 0.018, 0.014), ink(abs(lid) - 0.0009) * step(-0.001, e.y + (1.0 - open) * 0.008) * 0.85);
			rough = mix(rough, 0.12, in_);
			rough = mix(rough, 0.38, ink(mouth));
		}
#ifdef LIVING_SKIN
		SSS_STRENGTH = detail > 1.5 ? 0.12 : 0.0;
#endif
	} else if (k == 2) {
		int cut = int(under.a + 0.5);
		// A sleeve has the cloth of the top but nothing of its front.
		if (UV2.y > 0.5 && cut > 2) cut = 0;
		float a = abs(p.x);
		float seam = 0.0;
		if (cut == 1) col = mix(col, under.rgb, step(0.5, fract(p.y / 0.052)));                                   // stripes
		else if (cut == 2) {                                                                                  // plaid
			vec2 s = abs(fract(p / 0.075) - 0.5);
			col = mix(col, under.rgb, 0.5 * step(s.x, 0.15) + 0.5 * step(s.y, 0.15));
			col = mix(col, vec3(0.02), 0.5 * (step(abs(s.x - 0.32), 0.03) + step(abs(s.y - 0.32), 0.03)));
		}
		if (UV2.y < 0.5 && (cut == 2 || cut == 3 || cut == 7)) {
			// A front that buttons.
			seam = ln(a - 0.016, 0.0012);
			col = mix(col, vec3(0.7, 0.68, 0.62) * (cut == 7 ? 0.3 : 1.0), ink(length(vec2(a, (fract(p.y / 0.085) - 0.5) * 0.085)) - 0.0048));
		}
		if (cut == 4) {
			// A jacket open on a shirt, with lapels.
			float v = a - 0.40 * max(0.0, p.y - 1.17);
			col = mix(col, col * 0.72, ink(abs(v - 0.022) - 0.022) * step(1.17, p.y));
			seam = ln(v, 0.0016) * step(1.17, p.y) + ln(a - 0.003, 0.0015) * step(p.y, 1.17);
			vec3 shirt = under.rgb * (1.0 - 0.3 * ln(a - 0.013, 0.0008));
			shirt = mix(shirt, tie.rgb, tie.a * ink(a - 0.017 - 0.10 * max(0.0, 1.42 - p.y) + 0.012));
			col = mix(col, shirt, ink(v));
		} else if (cut == 5) {
			// A zip and two pockets.
			seam = ln(a - 0.004, 0.0016) + ln(abs(a - 0.085 - (1.12 - p.y) * 0.3), 0.0016) * step(abs(p.y - 1.05), 0.07);
			col = mix(col, vec3(0.45), ln(a, 0.0022));
		} else if (cut == 6) {
			// A safety vest: two bands round it and one over each shoulder, silver edged in the other colour.
			float b = min(min(abs(p.y - 1.02), abs(p.y - 1.17)), abs(a - 0.085) + step(p.y, 1.17));
			col = mix(col, under.rgb, ink(b - 0.036));
			float s = ink(b - 0.024);
			col = mix(col, vec3(0.62, 0.63, 0.64), s);
			rough = mix(rough, 0.35, s);
			seam = ln(a - 0.003, 0.0020);
		} else if (cut == 7) {
			col = mix(col, vec3(0.75, 0.60, 0.25), ink(ell(p - vec2(-0.080, 1.31), vec2(0.018, 0.024))));
			col = mix(col, col * 0.6, ln(abs(a - 0.08) - 0.045, 0.0014) * step(abs(p.y - 1.27), 0.06));
		} else if (cut == 8) {
			// Something printed on the chest.
			vec2 q = (p - vec2(0.0, 1.29)) / 0.075;
			col = mix(col, under.rgb, step(length(q), 1.0) * step(0.42, fract(length(q) * 1.7 + 0.35 * sin(atan(q.x, q.y) * (3.0 + floor(odd * 5.0))))));
		}
		col *= 1.0 - 0.45 * clamp(seam, 0.0, 1.0);
	} else if (k == 3) {
		// Denim and cloth: a side seam, a fly and worn thighs.
		if (UV2.y > 0.5) col = mix(col, col * 1.7 + 0.02, 0.35 * smoothstep(0.45, 0.75, texture(noise_tex, p * vec2(1.6, 0.9) + odd).r));
	} else if (k == 4) {
		float strand = texture(noise_tex, vec2(p.x * 9.0, p.y * 1.2) + odd).a;
		col *= 0.55 + 0.95 * strand;
		rough = 0.48;
		spec = 0.45;
		if (near > 0.0) NORMAL = normalize(NORMAL + vec3((strand - 0.5) * 0.8, 0.0, 0.0) * near);
	} else if (k == 5) {
		rough = 0.45;
	}
	if ((k == 2 || k == 3) && near > 0.0) {
		// Folds and the grain of the weave.
		vec2 f = lumps(p * vec2(1.0, 0.45) * 0.55 + odd * 7.0, 0.62) * 0.16;
		float weave = texture(noise_tex, p * 14.0).g;
		col *= 0.94 + 0.12 * weave;
		NORMAL = normalize(NORMAL + vec3(f.x, f.y, 0.0) * near);
	}
	ALBEDO = col;
	ROUGHNESS = rough;
	SPECULAR = spec;
	if (k == 2 || k == 3) RIM = 0.12;
}
