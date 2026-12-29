// What an instance of a vehicle says of itself besides its paint and its lamps: see rolling.gd, which writes it.

/// The headlamps, 0 or 1.
float headlamps(vec4 custom) { return floor(custom.r + 0.0001); }
/// The right blinker, 0 or 1.
float right_blinker(vec4 custom) { return floor(custom.a + 0.5); }
/// How the front wheels are steered, in radians to the left.
float steered(vec4 custom) { return (custom.a - right_blinker(custom)) * 2.0; }
/// How far the front wheels have come round, in turns.
float rolled(float a) { return a < 0.0 ? fract(-a) : (a <= 1.0 ? a : fract(a)); }
/// The same of the back wheels.
float rolled_back(float a, vec4 custom) { return rolled(a) + fract(custom.r + 0.0001) * 2.0; }
/// How much too fast they go for the eye, 0 to 1.
float too_fast(float a) { return clamp(a < 0.0 ? floor(-a) / 6.0 : floor(max(a - 2.0, 0.0)) / 6.0, 0.0, 1.0); }
/// Whether somebody is at the wheel.
bool driven(float a) { return a >= 1.5; }
/// Where the eye is, seen from the vehicle.
vec3 eye_from(mat4 model, vec3 eye) { return (eye - model[3].xyz) * mat3(model); }
