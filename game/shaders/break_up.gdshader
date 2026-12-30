shader_type spatial;
// Pavement that comes apart piece by piece: a slab and the ground under it for each piece. UV is the middle of the piece,
// UV2.x when it breaks (0 to 1) and UV2.y a number of its own. COLOR.a is 1 on the slab and 0 on the ground it leaves bare.

instance uniform float broken = 0.0;
uniform vec3 stuff : source_color = vec3(0.20, 0.20, 0.205);
uniform float stones = 1.0;                   // how much gravel shows in it

varying vec3 at;
varying float slab;
varying float top;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	float b = smoothstep(UV2.x - 0.02, UV2.x + 0.012, broken);
	slab = COLOR.a;
	top = NORMAL.y;
	at = VERTEX;
	if (b <= 0.0) {
		VERTEX = vec3(UV.x, -0.6, UV.y);
	} else if (slab > 0.5) {
		// Thrown up a little, tipped, and turned.
		float h = UV2.y, tip = (0.06 + 0.24 * h) * b, way = h * 40.0, turn = (fract(h * 7.0) - 0.5) * 0.5 * b;
		vec3 d = VERTEX - vec3(UV.x, 0.0, UV.y), n = NORMAL;
		float c = cos(turn), s = sin(turn);
		d.xz = mat2(vec2(c, s), vec2(-s, c)) * d.xz;
		n.xz = mat2(vec2(c, s), vec2(-s, c)) * n.xz;
		vec3 axis = vec3(cos(way), 0.0, sin(way));
		c = cos(tip); s = sin(tip);
		d = d * c + cross(axis, d) * s + axis * dot(axis, d) * (1.0 - c);
		n = n * c + cross(axis, n) * s + axis * dot(axis, n) * (1.0 - c);
		VERTEX = vec3(UV.x, 0.0, UV.y) + d + vec3(0.0, (0.012 + 0.026 * fract(h * 13.0)) * b, 0.0);
		NORMAL = n;
	}
}

void fragment() {
	float near = 1.0 - smoothstep(3.0, 9.0, -VERTEX.z);
	float g = noise(at.xz * 60.0 + at.y * 90.0), f = noise(at.xz * 170.0 + at.y * 210.0);
	vec3 col;
	if (slab > 0.5) {
		col = stuff * (0.78 + 0.35 * g);
		// Where it broke it is fresh, with the stones cut through.
		float side = 1.0 - smoothstep(0.3, 0.8, top);
		col *= mix(1.0, 0.72, side);
		col = mix(col, vec3(0.17, 0.165, 0.155) * (0.6 + 0.8 * hash(floor(at.xz * 70.0 + at.y * 70.0))), step(0.70, f) * near * stones * mix(0.18, 0.7, side));
	} else {
		col = mix(vec3(0.085, 0.070, 0.052), vec3(0.125, 0.108, 0.088), step(0.62, f) * near) * (0.6 + 0.6 * g);
	}
	ALBEDO = col;
	ROUGHNESS = 0.96;
	SPECULAR = 0.2;
}
