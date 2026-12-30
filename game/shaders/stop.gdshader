shader_type spatial;
// A bus shelter: the paint and steel of dpw.gdshader, with its own lamp. After dark a long lens under the roof and the map in its
// case shine, and what is under the roof gets their light, worked out here from where the lamp hangs. It costs no light of the game's,
// so a shelter down the street is lit as well as the nearest one. Where the power is out it is dark.
#define LAMP
#include "dpw.gdshaderinc"
