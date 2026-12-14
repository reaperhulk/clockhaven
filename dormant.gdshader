shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled;

// A frozen model behind the working train. Orthographic projection keeps
// every inactive tooth in register while the live surfaces win depth tests.
void vertex() {
	MODELVIEW_MATRIX[3].z -= 13.0;
}

void fragment() {
	float light = max(0.0, dot(NORMAL,normalize(vec3(-0.37,0.79,0.53))));
	float bevel = pow(1.0-max(0.0,NORMAL.z),3.);
	ALBEDO = vec3(0.135+0.31*light+0.085*bevel);
}
