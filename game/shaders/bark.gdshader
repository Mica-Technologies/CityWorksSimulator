shader_type spatial;
// Bark: ridges that run along the wood, with cracks between them. The colour comes from the points as in
// flat.gdshader (uv = red, green; uv2 = blue, roughness), or is `color` for a limb made in the game.
#include "common.gdshaderinc"
uniform bool painted = true;
uniform vec3 color : source_color = vec3(0.4, 0.35, 0.3);
uniform vec3 grain = vec3(0.0, 1.0, 0.0);          // the way it grew, in the model's own space
varying vec3 at;                                   // along two sides and the grain, in metres
varying vec3 side_a;
varying vec3 side_b;
varying vec3 along;
varying vec2 facing;
void vertex() {
	vec3 g = normalize(grain);
	vec3 a = normalize(cross(g, abs(g.x) < 0.9 ? vec3(1.0, 0.0, 0.0) : vec3(0.0, 0.0, 1.0)));
	vec3 b = cross(g, a);
	at = vec3(dot(VERTEX, a), dot(VERTEX, b), dot(VERTEX, g));
	facing = vec2(dot(NORMAL, a), dot(NORMAL, b));
	side_a = (MODEL_MATRIX * vec4(a, 0.0)).xyz;
	side_b = (MODEL_MATRIX * vec4(b, 0.0)).xyz;
	along = (MODEL_MATRIX * vec4(g, 0.0)).xyz;
}
void fragment() {
	vec3 col = painted ? vec3(UV, UV2.x) : color;
	float near = 1.0 - smoothstep(9.0, 26.0, -VERTEX.z);
	// Drawn from two sides and mixed by which one the surface looks to.
	vec2 w = facing * facing;
	w /= max(w.x + w.y, 0.001);
	vec2 pa = vec2(at.y, at.z * 0.24), pb = vec2(at.x, at.z * 0.24);
	float ridge = texture(noise_tex, pa * 2.6).b * w.x + texture(noise_tex, pb * 2.6).b * w.y;
	float broad = texture(noise_tex, pa * 0.55).r * w.x + texture(noise_tex, pb * 0.55).r * w.y;
	float crack = 1.0 - smoothstep(0.02, 0.22, ridge);
	col *= 0.82 + 0.36 * broad;
	col *= mix(1.0, 1.10 - 0.55 * crack, near);
	if (near > 0.0 && detail > 0.5) {
		vec2 da = lumps(pa, 0.34), db = lumps(pb, 0.34);
		vec3 push = (normalize(side_b) * da.x + normalize(along) * da.y * 0.35) * w.x + (normalize(side_a) * db.x + normalize(along) * db.y * 0.35) * w.y;
		NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(push, 0.0)).xyz * 0.55 * near);
	}
	ALBEDO = clamp(col * 0.82, 0.0, 1.0);
	ROUGHNESS = 0.95;
	SPECULAR = 0.2;
}
