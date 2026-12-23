// The face of an exit sign, drawn from distance functions so its lettering, arrows and pictograms
// stay crisp from any distance. UV is the position on the face in metres from its middle, x to the
// viewer's right and y up. The legend is cut into the face like a stencil: it glows evenly, with
// its walls shaded and a little light leaking into the face round it.
// 0 EXIT, 1 EXIT and the accessible symbol, 2 running man and arrow, 3 glow-in-the-dark EXIT.
uniform int legend = 0;
// Lit chevrons, and blank knock-outs for them moulded in the face.
uniform bool chevron_left = false;
uniform bool chevron_right = false;
uniform bool knockouts = false;
// The running man's arrow, degrees anticlockwise from pointing right.
uniform float arrow_angle = 0.0;
uniform vec3 face_color : source_color = vec3(0.92, 0.91, 0.87);
uniform vec3 lit_color : source_color = vec3(1.0, 0.03, 0.01);
uniform float energy = 1.0;
uniform float metal = 0.0;
uniform float face_roughness = 0.55;
// How far light leaks into the face around the legend, and how strongly.
uniform float leak = 0.12;

const float CAP = 0.076;      // half the letters' height: 152 mm (6 in) capitals
const float PEN = 0.0115;     // half the stroke

float box(vec2 p, vec2 c, vec2 h) {
	vec2 d = abs(p - c) - h;
	return length(max(d, 0.0)) + min(max(d.x, d.y), 0.0);
}

float seg(vec2 p, vec2 a, vec2 b) {
	vec2 pa = p - a;
	vec2 ba = b - a;
	return length(pa - ba * clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0));
}

// A limb tapering from radius ra at a to rb at b.
float limb(vec2 p, vec2 a, vec2 b, float ra, float rb) {
	vec2 pa = p - a;
	vec2 ba = b - a;
	float t = clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0);
	return length(pa - ba * t) - mix(ra, rb, t);
}

// A square-ended stroke from a to b.
float bar(vec2 p, vec2 a, vec2 b, float half_width) {
	vec2 along = normalize(b - a);
	vec2 q = p - (a + b) * 0.5;
	q = vec2(dot(q, along), dot(q, vec2(-along.y, along.x)));
	return box(q, vec2(0.0), vec2(length(b - a) * 0.5, half_width));
}

float exit_word(vec2 p) {
	float d = box(p, vec2(-0.1105, 0.0), vec2(PEN, CAP));                       // E
	d = min(d, box(p, vec2(-0.092, CAP - PEN), vec2(0.029, PEN)));
	d = min(d, box(p, vec2(-0.092, -CAP + PEN), vec2(0.029, PEN)));
	d = min(d, box(p, vec2(-0.0955, 0.0), vec2(0.0255, PEN)));
	vec2 x = vec2(abs(p.x + 0.0155), abs(p.y));                                 // X
	float slope = 0.0235 / CAP;
	d = min(d, max(abs(x.x - slope * x.y) * inversesqrt(1.0 + slope * slope) - PEN, x.y - CAP));
	d = min(d, box(p, vec2(0.0425, 0.0), vec2(PEN, CAP)));                      // I
	d = min(d, box(p, vec2(0.0925, CAP - PEN), vec2(0.0295, PEN)));             // T
	d = min(d, box(p, vec2(0.0925, 0.0), vec2(PEN, CAP)));
	return d;
}

// A chevron 70 mm tall pointing to +x, its tip at the origin.
float chevron(vec2 p) {
	p.y = abs(p.y);
	return max(bar(p, vec2(-0.0046, -0.0087), vec2(-0.0235, 0.031), 0.0075), -p.y - 0.02);
}

// The accessible symbol: someone leaning into the push of a wheelchair, unit height.
float accessible(vec2 p) {
	float d = length(p - vec2(0.10, 0.39)) - 0.085;
	vec2 hub = vec2(-0.06, -0.20);
	float wheel = abs(length(p - hub) - 0.235) - 0.044;
	float a = atan(p.y - hub.y, p.x - hub.x);
	wheel = max(wheel, -min(abs(a - 1.0) - 0.62, 1.0) * 0.235);                  // open under the body
	d = min(d, wheel);
	d = min(d, limb(p, vec2(0.05, 0.225), vec2(-0.02, -0.03), 0.062, 0.060));
	d = min(d, min(seg(p, vec2(0.05, 0.23), vec2(-0.16, 0.20)), seg(p, vec2(-0.16, 0.20), vec2(-0.215, 0.07))) - 0.042);
	d = min(d, min(seg(p, vec2(-0.02, -0.03), vec2(0.23, -0.02)), seg(p, vec2(0.23, -0.02), vec2(0.27, -0.33))) - 0.052);
	return d;
}

// A person running to the right, unit height.
float runner(vec2 p) {
	float d = length(p - vec2(0.125, 0.335)) - 0.078;
	d = min(d, limb(p, vec2(0.055, 0.175), vec2(-0.035, -0.055), 0.066, 0.056));
	d = min(d, min(limb(p, vec2(0.085, 0.195), vec2(0.195, 0.065), 0.034, 0.029), limb(p, vec2(0.195, 0.065), vec2(0.305, 0.135), 0.029, 0.025)));
	d = min(d, min(limb(p, vec2(0.02, 0.20), vec2(-0.145, 0.155), 0.034, 0.029), limb(p, vec2(-0.145, 0.155), vec2(-0.20, 0.02), 0.029, 0.025)));
	d = min(d, min(limb(p, vec2(-0.01, -0.07), vec2(0.155, -0.135), 0.048, 0.041), limb(p, vec2(0.155, -0.135), vec2(0.115, -0.36), 0.041, 0.031)));
	d = min(d, limb(p, vec2(0.115, -0.365), vec2(0.185, -0.375), 0.029, 0.022));
	d = min(d, min(limb(p, vec2(-0.05, -0.075), vec2(-0.105, -0.235), 0.048, 0.040), limb(p, vec2(-0.105, -0.235), vec2(-0.30, -0.275), 0.040, 0.030)));
	d = min(d, limb(p, vec2(-0.30, -0.275), vec2(-0.325, -0.215), 0.029, 0.022));
	return d;
}

// A broad arrow pointing to +x, unit length.
float arrow(vec2 p) {
	p.y = abs(p.y);
	float d = box(p, vec2(-0.09, 0.0), vec2(0.36, 0.085));
	return min(d, bar(p, vec2(0.44, -0.08), vec2(0.02, 0.34), 0.085));
}

// Distance to the glowing legend: below zero inside it.
float legend_at(vec2 p) {
	float d;
	if (legend == 1) {
		vec2 q = p + vec2(0.088, 0.0);
		d = min(exit_word(q), accessible((p - vec2(0.140, 0.0)) / 0.158) * 0.158);
		if (chevron_left) d = min(d, chevron(vec2(-(q.x + 0.153), q.y)));
		if (chevron_right) d = min(d, chevron(vec2(p.x - 0.247, p.y)));
		return d;
	}
	d = exit_word(p);
	if (chevron_left) d = min(d, chevron(vec2(-p.x - 0.164, p.y)));
	if (chevron_right) d = min(d, chevron(vec2(p.x - 0.164, p.y)));
	return d;
}

float knockout_at(vec2 p) {
	return min(chevron(vec2(-p.x - 0.164, p.y)), chevron(vec2(p.x - 0.164, p.y)));
}

float cover(float d, float w) {
	return clamp(0.5 - d / w, 0.0, 1.0);
}

void fragment() {
	vec2 p = UV;
	float w = max(length(vec2(length(dFdx(p)), length(dFdy(p)))) * 0.75, 1e-5);
	vec3 right = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(-1.0, 0.0, 0.0, 0.0)).xyz);
	vec3 up = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);

	if (legend == 2) {
		// Lit from behind all over: a green panel with a white doorway, the runner and an arrow.
		float side = cos(radians(arrow_angle)) < -0.01 ? -1.0 : 1.0;   // which way the runner goes
		vec2 door_mid = vec2(-0.078 * side, 0.0);
		vec2 q = (p - door_mid) * vec2(side, 1.0);
		float doorway = box(q, vec2(0.0, -0.002), vec2(0.056, 0.066));
		float man = runner(q / 0.128) * 0.128;
		float a = radians(arrow_angle);
		vec2 r = p - vec2(0.078 * side, 0.0);
		r = vec2(cos(a) * r.x + sin(a) * r.y, -sin(a) * r.x + cos(a) * r.y);
		float white = max(cover(doorway, w) * (1.0 - cover(man, w)), cover(arrow(r / 0.118) * 0.118, w));
		vec3 c = mix(lit_color, vec3(0.93, 1.0, 0.95), white);
		// A shade brighter in the middle, where the lamps are.
		float even = 1.0 - 0.18 * smoothstep(0.06, 0.18, length(p * vec2(0.8, 1.2)));
		ALBEDO = c * 0.25;
		ROUGHNESS = 0.35;
		SPECULAR = 0.3;
		EMISSION = c * energy * even * mix(1.0, 0.8, white);
	} else {
		float d = legend_at(p);
		float lit = cover(d, w);
		vec3 face = face_color;
		float rough = face_roughness;
		if (metal > 0.5) {
			// Brushed along the sign.
			float streak = fract(sin(floor(p.y * 2600.0) * 12.9898) * 43758.5453);
			streak = mix(streak, 0.5, smoothstep(0.0002, 0.0008, w));
			face *= 0.93 + 0.14 * streak;
			rough += 0.10 * (streak - 0.5);
		}
		// The stencil's walls: the face bends into the cut, so its top edge shades and its lower
		// edge catches the light. Fades out once the cut is thinner than a pixel.
		float e = 0.0004;
		float near = d;
		if (knockouts) near = min(near, abs(knockout_at(p) + 0.0008) - 0.0004);
		if (near < 0.004 && w < 0.004) {
			vec2 g = vec2(legend_at(p + vec2(e, 0.0)) - d, legend_at(p + vec2(0.0, e)) - d) / e;
			float rim = smoothstep(0.0022, 0.0, d) * (1.0 - lit) * smoothstep(0.004, 0.001, w);
			if (knockouts) {
				float k = knockout_at(p);
				float line = smoothstep(0.0014, 0.0004, abs(k)) * smoothstep(0.004, 0.0008, w);
				face *= 1.0 - 0.32 * line;
			}
			NORMAL = normalize(NORMAL - (right * g.x + up * g.y) * 0.55 * rim);
		}
		if (legend == 3) {
			// Glow-in-the-dark: the plate gives off a faint green light and the letters do not.
			ALBEDO = mix(face, lit_color, lit);
			ROUGHNESS = 0.7;
			SPECULAR = 0.2;
			EMISSION = face_color * vec3(0.45, 1.0, 0.5) * energy * (1.0 - lit);
		} else {
			// The diffuser behind the cut is brightest away from its walls.
			float core = mix(0.80, 1.0, smoothstep(0.0, 0.006, -d));
			float halo = leak * exp(-max(d, 0.0) / 0.010);
			ALBEDO = mix(face, lit_color * 0.10, lit);
			METALLIC = metal * (1.0 - lit);
			ROUGHNESS = mix(rough, 0.6, lit);
			SPECULAR = mix(0.35, 0.1, lit);
			EMISSION = lit_color * energy * mix(halo, core, lit);
#ifdef CLEAR
			// Etched in clear acrylic: only the legend and the light round it show.
			ALPHA = clamp(max(lit, halo * 2.0), 0.0, 1.0);
#endif
		}
	}
}
