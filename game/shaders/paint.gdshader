shader_type spatial;
render_mode depth_draw_opaque;
// Thermoplastic road markings. New ones are whole, and old ones lose flakes a few centimeters wide, never a whole stroke, up to
// about a quarter of the paint. Glass beads shine back at night.
#include "common.gdshaderinc"
uniform vec3 color : source_color = vec3(0.86, 0.86, 0.83);
varying vec3 wp;
void vertex() {
	wp = VERTEX;
	VERTEX.y += 0.0007 * distance(CAMERA_POSITION_WORLD, VERTEX);   // clear of the road at a distance
}
void fragment() {
	vec2 p = wp.xz;
	float n = texture(noise_tex, p * 0.9).g * 0.35 + texture(noise_tex, p * 2.3).r * 0.65 + (texture(noise_tex, p * 0.16).r - 0.5) * 0.25;
	float worn = 0.20 + 0.20 * UV2.x;
	// Where a pixel is wider than a flake there is only how much of the paint is left.
	float wide = max(length(dFdx(p)), length(dFdy(p)));
	float keep = mix(smoothstep(worn - 0.05, worn + 0.05, n), 1.0 - 0.27 * UV2.x * UV2.x, smoothstep(0.05, 0.35, wide));
	vec3 col = color * (0.80 + 0.2 * texture(noise_tex, p * 0.4).r);
	float rough = 0.7;
	wetten(p, col, rough, 0.6);
	ALBEDO = clamp(col, 0.0, 1.0);
	ROUGHNESS = clamp(rough, 0.02, 1.0);
	ALPHA = keep * 0.95;
}

#define SENT_BACK 0.6
#include "sheeting.gdshaderinc"
