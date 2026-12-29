shader_type spatial;
// The windows of a vehicle. They are not see-through: what is behind them is worked out along the line of sight, in a box
// with rows of seats, a driver when somebody is at the wheel, and the light of the far windows. So a street full of cars
// has nothing to sort and nothing is drawn twice. All of it is lit as the pane is: at night it is as dark as the street.
// UV: the back of the first row of seats and that of the last, metres along the vehicle; not beyond the first when there
// is a wall behind it. UV2: how high the driver's eyes are, and half how wide it is inside: 0 for a mirror or a dark pane.
#include "car.gdshaderinc"
global uniform float detail;
global uniform float night;
const float ROW = 0.85;
varying vec3 at;
varying flat vec3 eye;
varying flat vec4 room;
varying flat vec4 who;           // the paint, and whether somebody drives

void vertex() {
	at = VERTEX;
	eye = eye_from(MODEL_MATRIX, CAMERA_POSITION_WORLD);
	room = vec4(UV, UV2);
	who = COLOR;
}

float box(vec2 p, vec2 half_, float r) {
	vec2 q = abs(p) - half_ + r;
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

// How far along a line a rounded body is, or a very long way. `n` gets which way it looks there.
float meets(vec3 p, vec3 d, vec3 mid, vec3 r, out vec3 n) {
	vec3 o = (p - mid) / r;
	vec3 e = d / r;
	float a = dot(e, e);
	float b = dot(o, e);
	float under = b * b - a * (dot(o, o) - 1.0);
	n = vec3(0.0, 1.0, 0.0);
	if (under < 0.0) return 1e6;
	float t = (-b - sqrt(under)) / a;
	n = normalize((o + e * t) / r);
	return t > 0.0 ? t : 1e6;
}

vec3 inside(vec3 p, vec3 d, float far) {
	float first = room.x;
	bool wall = room.y <= room.x;
	float high = room.z;
	float w = room.w;
	float head = room.y - first > 4.0 ? 1.15 : 0.30;       // over the eyes: one stands in a bus
	d += vec3(lessThan(abs(d), vec3(0.0005))) * 0.001;
	float ends = d.z > 0.0 ? (wall ? first + 0.22 : room.y + 0.35) : first - 1.35;
	vec3 t3 = max((vec3(sign(d.x) * w, d.y > 0.0 ? high + head : high - 1.0, ends) - p) / d, 0.0);
	float t = min(t3.x, min(t3.y, t3.z));
	vec3 h = p + d * t;
	// The far side: its doors, and over them its windows with the street in them.
	vec3 day = mix(vec3(0.115, 0.118, 0.112), vec3(0.20, 0.225, 0.245), smoothstep(-0.10, 0.22, d.y));
	vec3 col = mix(vec3(0.016), day, smoothstep(high - 0.36, high - 0.31, h.y) * (1.0 - smoothstep(high + head - 0.13, high + head - 0.09, h.y)));
	if (t3.y <= t) col = d.y > 0.0 ? vec3(0.075, 0.073, 0.068) : vec3(0.012);
	else if (wall && d.z > 0.0 && t3.z <= t) col = vec3(0.022);
	float cx = w * 0.47;
	bool fine = detail > 0.5;
	// Whoever drives sits on the left.
	float td = 1e6;
	vec3 body = vec3(0.0);
	if (who.a >= 1.5) {
		vec3 n;
		float a = meets(p, d, vec3(-cx, high, first - 0.17), vec3(0.082, 0.122, 0.102), n);
		if (a < td) {
			td = a;
			float hair = step(0.35, n.y * 0.9 + n.z * 0.8);
			body = mix(vec3(0.105, 0.072, 0.056), vec3(0.018, 0.015, 0.013), hair) * (0.75 + 0.35 * n.y);
		}
		a = meets(p, d, vec3(-cx, high - 0.45, first - 0.15), vec3(0.235, 0.345, 0.145), n);
		if (a < td) {
			td = a;
			float pick = fract(dot(who.rgb, vec3(37.1, 91.7, 53.3)));
			body = (pick < 0.35 ? vec3(0.030, 0.040, 0.062) : (pick < 0.7 ? vec3(0.085, 0.082, 0.078) : vec3(0.060, 0.030, 0.026))) * (0.7 + 0.45 * n.y);
		}
	}
	// The rows of seats along the line, the nearest first.
	float last = wall ? 0.0 : floor((room.y - first) / ROW + 0.5);
	float way = sign(d.z);
	float k = d.z > 0.0 ? ceil((p.z - first) / ROW) : floor((p.z - first) / ROW);
	k = d.z > 0.0 ? max(k, 0.0) : min(k, last);
	float open = 1.0;                // how much of what is behind still shows
	vec3 sum = vec3(0.0);
	float soft = 0.004 + far * 0.0011;
	for (int i = 0; i < (fine ? 3 : 1); i++) {
		if (k < 0.0 || k > last) break;
		float ts = (first + k * ROW - p.z) / d.z;
		if (ts >= t || td < ts) break;
		vec3 s = p + d * ts;
		float u = abs(abs(s.x) - cx);
		float v = s.y - high;
		float e = min(box(vec2(u, v + 0.62), vec2(0.235, 0.42), 0.09), box(vec2(u, v + 0.055), vec2(0.125, 0.078), 0.05));
		e = min(e, box(vec2(abs(u - 0.05), v + 0.17), vec2(0.010, 0.06), 0.005));
		float m = 1.0 - smoothstep(-soft, soft, e);
		sum += open * m * vec3(0.040, 0.039, 0.038) * (0.65 + 0.5 * smoothstep(-0.5, 0.05, v) + 0.35 * smoothstep(-0.05, 0.0, e));
		open *= 1.0 - m;
		k += way;
	}
	return sum + open * (td < t ? body : col);
}

void fragment() {
	vec3 d = at - eye;
	float far = length(d);
	vec3 col = vec3(0.022, 0.028, 0.032);
	if (room.w > 0.0 && at.y < room.z + (room.y - room.x > 4.0 ? 1.12 : 0.82)) {
		// From a distance it is the dark tone all that comes to, the one of car_far.
		col = vec3(0.050, 0.057, 0.061);
		float near = 1.0 - smoothstep(34.0, 62.0, far);
		if (near > 0.0) {
			// Behind the first row the glass is darker.
			float tint = mix(0.92, 0.62, smoothstep(room.x + 0.05, room.x + 0.25, at.z));
			col = mix(col, inside(at, d / far, far) * vec3(0.90, 1.0, 0.97) * tint + vec3(0.004, 0.006, 0.006), near);
		}
	}
	// The sun that lights the pane is brighter than what gets through it to the seats and back out again.
	ALBEDO = col * 0.42;
	// By night the moon and the lamps are a soft gleam in it, not a star.
	ROUGHNESS = mix(0.05, 0.24, night);
	SPECULAR = mix(0.62, 0.35, night);
}
