shader_type spatial;
// A bar of eight amber lamps behind the truck. COLOR.r says which lamp a corner is of, `on` which of them are lit, a bit each.
uniform int on = 0;
uniform float bright = 8.0;

void fragment() {
	int i = int(COLOR.r * 8.0 + 0.5);
	float lit = float((on >> i) & 1);
	// Six by two small lights in each.
	vec2 g = fract(UV * vec2(6.0, 2.0)) - 0.5;
	float dot_ = 1.0 - smoothstep(0.24, 0.44, length(g * vec2(1.0, 1.0)));
	ALBEDO = mix(vec3(0.03), vec3(0.45, 0.24, 0.07), dot_);
	ROUGHNESS = 0.18;
	EMISSION = vec3(1.0, 0.44, 0.04) * lit * bright * (0.25 + dot_);
}
