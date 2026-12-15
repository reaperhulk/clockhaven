shader_type spatial;
#include "res://chalk.gdshaderinc"
instance uniform float warmth : instance_index(0) = 0.0;
instance uniform float upstream : instance_index(1) = 0.0;
render_mode unshaded, shadows_disabled, fog_disabled;

// A frozen model behind the working train. Orthographic projection keeps
// every inactive tooth in register while the live surfaces win depth tests.
void vertex() {
	MODELVIEW_MATRIX[3].z -= 0.18;
}

void fragment() {
	ALBEDO = chalk_finish(NORMAL,VIEW_MATRIX,COLOR.rgb,warmth)*mix(0.49+0.74*COLOR.a,1.0,max(warmth,upstream));
}
