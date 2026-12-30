// Paint on the hardware of a signal and what the weather does to it, for the shaders that include this. The colour of a corner
// says how: its alpha below 1 how old the paint is, its green below 1 how much of it has come off there. Red and blue say
// how far across a flat face and how far up it a point is: paint goes along edges and seams first, and from the top down.
// Everything that is white, which is all the rest, is new.
uniform vec3 color : source_color = vec3(0.86, 0.56, 0.035);
uniform vec3 chalk : source_color = vec3(0.8, 0.66, 0.35);
uniform vec3 primer : source_color = vec3(0.6, 0.6, 0.58);
varying vec3 at;

#ifdef HUNG
#include "wind.gdshaderinc"
#endif

void vertex() {
	at = VERTEX;
#ifdef HUNG
	blow(VERTEX, NORMAL, CUSTOM1, CUSTOM2, MODEL_MATRIX);
#endif
}

float rough(vec3 p) {
	// Heads on a span wire are far from the middle of their mesh, where a sine is no longer exact.
	vec3 i = mod(floor(p), 61.0);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	vec4 a = vec4(0.0, 57.0, 113.0, 170.0) + dot(i, vec3(1.0, 57.0, 113.0));
	vec4 lo = fract(sin(a) * 43758.55);
	vec4 hi = fract(sin(a + 1.0) * 43758.55);
	vec4 x = mix(lo, hi, f.x);
	vec2 y = mix(x.xz, x.yw, f.y);
	return mix(y.x, y.y, f.z);
}

// x: how rough it is, from 0 to 1, over what it is when it is new.
vec4 weathered(vec4 how) {
	float age = 1.0 - how.a;
	if (age < 0.01) return vec4(color, 0.0);
	float cloud = rough(at * 8.0);
	vec3 c = mix(color, chalk, age * (0.45 + 0.45 * cloud));
	// Rain leaves its dirt in streaks.
	c *= 1.0 - 0.24 * age * smoothstep(0.35, 0.9, rough(at * vec3(31.0, 5.0, 31.0)) * 0.6 + cloud * 0.4);
	float gone = 1.0 - how.g;
	if (gone < 0.01) return vec4(c, age);
	vec2 off = pow(abs(how.rb - 0.5) * 2.0, vec2(5.0));
	float chance = gone * clamp(max(off.x, off.y) * 0.85 + 0.25 * how.b * how.b, 0.0, 1.0);
	// A few broad patches with ragged edges, and small chips beside them.
	float n = rough(at * 15.0) * 0.60 + rough(at * 47.0) * 0.27 + rough(at * 140.0) * 0.13;
	float by = chance * 0.73 - n;
	float soft = 0.004 + fwidth(by) * 0.5;
	vec3 metal = vec3(0.25, 0.255, 0.26) * (0.62 + 0.62 * rough(at * 85.0));
	c = mix(c, primer, smoothstep(-0.018 - soft, -0.018 + soft, by));
	return vec4(mix(c, metal, smoothstep(-soft, soft, by)), 1.0);
}
