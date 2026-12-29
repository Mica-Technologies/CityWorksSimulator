// Yellow sheeting that throws light back to where it came from. By day, and under a street light, it is a dull yellow like
// other paint. For whoever looks along his own headlights or torch at night it lights up, and for nobody else.
uniform vec3 color : source_color = vec3(0.78, 0.49, 0.03);

#ifdef HUNG
#include "wind.gdshaderinc"
void vertex() {
	blow(VERTEX, NORMAL, CUSTOM1, CUSTOM2, MODEL_MATRIX);
}
#endif

void fragment() {
	ALBEDO = color;
	ROUGHNESS = 0.85;
	SPECULAR = 0.2;
}

#define OWN_LIGHT
#include "soft_sun.gdshaderinc"
#define SUN(light) softened(light, true)
#define SENT_BACK 2.2
#include "sheeting.gdshaderinc"
