shader_type spatial;
render_mode cull_disabled;
// Blades of grass near the player, coloured by the same lawn they grow from. uv.y runs up the blade.
#include "common.gdshaderinc"
uniform float reach = 30.0;
varying vec3 col;
varying float up;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 p = w.xz;
	up = UV.y;
	float broad = textureLod(noise_tex, o.xz * 0.013, 0.0).r;
	float mid = 0.5 * (textureLod(noise_tex, o.xz * 0.11, 1.0).r + textureLod(noise_tex, mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * o.xz * 0.037, 0.0).r);
	col = mix(vec3(0.046, 0.072, 0.020), vec3(0.082, 0.104, 0.034), mid);
	col = mix(col, vec3(0.135, 0.122, 0.062), smoothstep(0.52, 0.85, broad) * 0.55);
	col = mix(col, vec3(0.036, 0.078, 0.026), smoothstep(0.60, 0.72, textureLod(noise_tex, o.xz * 0.071 + 0.4, 0.0).r) * 0.5);
	col *= 0.85 + 0.5 * hash(o.xz * 97.0) ;
	// They sink away at the edge of where they are drawn, not vanish.
	float far = distance(CAMERA_POSITION_WORLD.xz, o.xz);
	VERTEX.y *= (1.0 - smoothstep(reach * 0.6, reach, far)) * (1.0 - smoothstep(0.15, 0.7, snow));
	float s = sin(TIME * 1.7 + p.x * 0.8 + p.y * 0.6) + 0.5 * sin(TIME * 4.3 + p.x * 3.0);
	VERTEX.xz += vec2(0.012, 0.007) * s * UV.y * UV.y;
	NORMAL = normalize(mix(NORMAL, vec3(0.0, 1.0, 0.0), 0.72));
}
void fragment() {
	vec3 c = col * mix(0.40, 1.45, up);
	c = mix(c, c * vec3(1.35, 1.2, 0.9), up * up * 0.4);
	ALBEDO = clamp(c * mix(1.0, 0.8, wet), 0.0, 1.0);
	ROUGHNESS = mix(0.75, 0.35, wet);
	SPECULAR = 0.2;
	BACKLIGHT = clamp(c * vec3(0.7, 0.8, 0.3) * up, 0.0, 1.0);
	if (!FRONT_FACING) NORMAL = -NORMAL;
}
