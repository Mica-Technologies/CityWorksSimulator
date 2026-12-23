shader_type spatial;
// Everything of the sanitation work: colour and roughness come with each corner (COLOR.rgb, COLOR.a), UV.x says how
// much it is metal and UV.y how much dirt it takes. A thing can be crushed along a line: it flattens, bulges and creases.
#include "dpw.gdshaderinc"
