shader_type spatial;
// Panel lamps: a round lens with its number in UV2.x, lit from a list.
render_mode cull_disabled;
uniform float on[160];
varying flat int n;
void vertex() { n = int(UV2.x + 0.5); }
void fragment() {
	float r = length(UV);
	if (r > 1.0) discard;
	float v = on[n];
	ALBEDO = COLOR.rgb * 0.10 + 0.01;
	ROUGHNESS = 0.2;
	EMISSION = COLOR.rgb * v * mix(1.7, 0.8, r);
}
