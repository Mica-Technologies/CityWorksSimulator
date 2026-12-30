// What hangs in the street and moves in the wind, for the shaders that include this: signal heads on a span wire, the wire
// itself, flashers. Each corner knows what it hangs from, so all of it is worked out here and no script touches it.
// The wind is one for the whole city and its time is the city's clock, so all players see the same. Wind.gd says how strong it
// is, and has the same sums (`Wind.tilt`): change both.
//
// CUSTOM1: what it hangs from, in the mesh, and how long the pendulum is.
// CUSTOM2: how much of the wire's own bounce it takes, how freely it swings, and where in its swing and in that of the wire
// it is, 0 to 1.
global uniform vec4 wind;                       // which way it blows on the map, how strong, and the time within ten minutes
instance uniform float held = 0.0;              // 1 while somebody works on it
instance uniform vec4 hang = vec4(0.0);         // for a mesh that hangs as one from its own origin: its length, its place in the swing, how freely, how much of a wire's bounce it takes

const float AGAIN = 600.0;

// So many times in ten minutes, that it goes on without a jump when they begin again.
float often(float times) {
	return TAU * times * wind.w / AGAIN;
}

void blow(inout vec3 v, inout vec3 n, vec4 from, vec4 how, mat4 model) {
	if (hang.z > 0.0) {
		from = vec4(0.0, 0.0, 0.0, hang.x);
		how = vec4(hang.w, hang.z, hang.y, hang.y);
	}
	mat3 back = transpose(mat3(model));
	vec3 way = back * vec3(wind.x, 0.0, wind.y);
	vec3 aside = back * vec3(-wind.y, 0.0, wind.x);
	float loose = 1.0 - held;
	// Gusts come across the city with the wind.
	float far = dot((model * vec4(from.xyz, 1.0)).xz, wind.xy);
	float gust = clamp(0.45 + 0.30 * sin(often(29.0) - far * 0.021) + 0.20 * sin(often(67.0) - far * 0.043 + 1.7) + 0.15 * sin(often(131.0) - far * 0.08 + 0.6), 0.0, 1.0);
	float force = wind.z;
	float swing = 0.012 + 0.075 * force * (0.4 + 0.6 * gust);
	float beat = floor(AGAIN / (TAU * sqrt(max(from.w, 0.3) / 9.81)) + 0.5);
	float lean = force * (0.02 + 0.16 * gust * force) + swing * sin(often(beat) + TAU * how.z);
	float roll = 0.6 * swing * sin(often(beat + 7.0) + TAU * how.z * 3.0);
	vec3 push = (way * lean + aside * roll) * how.y * loose;
	float a = length(push);
	if (a > 0.00001) {
		// About the level line across the push, so that what hangs down goes with it.
		vec3 axis = cross(push / a, vec3(0.0, 1.0, 0.0));
		float c = cos(a), s = sin(a);
		vec3 q = v - from.xyz;
		v = from.xyz + q * c + cross(axis, q) * s + axis * dot(axis, q) * (1.0 - c);
		n = n * c + cross(axis, n) * s + axis * dot(axis, n) * (1.0 - c);
	}
	v += (way * force * (0.02 + 0.10 * gust) + vec3(0.0, (0.004 + 0.035 * force * (0.4 + 0.6 * gust)) * sin(often(437.0) + TAU * how.w), 0.0)) * how.x * loose;
}
