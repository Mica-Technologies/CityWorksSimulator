shader_type spatial;
render_mode depth_draw_opaque;
// Thermoplastic road markings, worn through where the tyres run. Glass beads shine back at night.
#include "common.gdshaderinc"
uniform vec3 color : source_color = vec3(0.86, 0.86, 0.83);
varying vec3 wp;
void vertex() {
	wp = VERTEX;
	VERTEX.y += 0.0007 * distance(CAMERA_POSITION_WORLD, VERTEX);   // clear of the road at a distance
}
void fragment() {
	vec2 p = wp.xz;
	float n = texture(noise_tex, p * 0.9).g * 0.65 + texture(noise_tex, p * 0.16).r * 0.6;
	float worn = 0.22 + 0.42 * UV2.x;
	float near = 1.0 - smoothstep(20.0, 90.0, -VERTEX.z);
	float keep = smoothstep(worn - 0.08, worn + 0.10, n);
	keep = mix(1.0 - worn * 0.35, keep, near);
	vec3 col = color * (0.80 + 0.2 * texture(noise_tex, p * 0.4).r);
	float rough = 0.7;
	wetten(p, col, rough, 0.6);
	ALBEDO = clamp(col, 0.0, 1.0);
	ROUGHNESS = clamp(rough, 0.02, 1.0);
	ALPHA = keep * 0.95;
}

#define SENT_BACK 0.6
#include "sheeting.gdshaderinc"
