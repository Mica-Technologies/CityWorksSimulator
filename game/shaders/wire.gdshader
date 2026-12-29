shader_type spatial;
render_mode cull_disabled, shadows_disabled, skip_vertex_transform;
// Overhead wire: a strip that always turns to the eye, lit as if it were round. NORMAL is the way the wire goes, and
// uv = 4 times what it is (PowerGrid.BARE and on) plus 1 or 3 for its edge, and half its thickness. It covers as much of a
// pixel as it is thick, however far away, so that it fades with distance and does not break up into dots.
varying vec3 side;
varying vec3 front;
varying float across;     // from its middle, in pixels
varying float thick;      // half of it, in pixels
varying float along;
varying flat int kind;
void vertex() {
	kind = int(UV.x * 0.25);
	float edge = UV.x - float(kind) * 4.0 - 2.0;
	vec3 p = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 d = normalize((MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 s = cross(d, p);
	float l = length(s);
	side = l > 0.0001 ? s / l : vec3(1.0, 0.0, 0.0);
	front = cross(side, d);
	front *= dot(front, p) > 0.0 ? -1.0 : 1.0;
	float px = abs(2.0 * max(-p.z, 0.05) / (VIEWPORT_SIZE.y * PROJECTION_MATRIX[1][1]));
	thick = max(UV.y / px, 0.11);
	float w = thick + 0.75;
	across = edge * w;
	along = dot(VERTEX, abs(NORMAL)) + VERTEX.y * 0.3;
	VERTEX = p + side * edge * w * px;
	NORMAL = front;
}
void fragment() {
	float x = clamp(across / max(thick, 0.6), -1.0, 1.0);
	NORMAL = normalize(normalize(side) * x + normalize(front) * sqrt(max(0.0, 1.0 - x * x)));
	vec3 c = vec3(0.022, 0.022, 0.025);
	ROUGHNESS = 0.75;
	if (kind == 0) { c = vec3(0.17, 0.175, 0.18); ROUGHNESS = 0.55; }
	else if (kind == 2) {
		// Two black ones wound round a bare one.
		float turn = fract(along * 3.2 + x * 0.22);
		c = mix(c, mix(c, vec3(0.16, 0.165, 0.17), smoothstep(0.62, 0.70, turn) * smoothstep(1.0, 0.92, turn)), clamp(thick * 0.6 - 1.2, 0.0, 1.0));
	}
	else if (kind == 3) { ROUGHNESS = 0.6; }
	else if (kind == 4) { c = vec3(0.36, 0.37, 0.38); }
	else if (kind == 6) { c = vec3(0.165, 0.173, 0.182); }
	else if (kind == 7) { c = vec3(0.085, 0.066, 0.052); ROUGHNESS = 0.85; }
	else if (kind == 5) { c = vec3(0.13, 0.085, 0.055); }
	ALBEDO = c;
	SPECULAR = 0.35;
	ALPHA = clamp(thick - abs(across) + 0.5, 0.0, 1.0) - clamp(-thick - abs(across) + 0.5, 0.0, 1.0);
}
