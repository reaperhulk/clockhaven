shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled, depth_draw_always;

// The first transparent pass writes only the nearest depth. The second
// blends that surface once, even through many stacked roofs and teeth.
uniform float opacity = 0.0;
void vertex() {
	MODELVIEW_MATRIX[3].z -= 0.18;
}
void fragment() {
	float light = max(0.0, dot(NORMAL,normalize(vec3(-0.37,0.79,0.53))));
	float bevel = pow(1.0-max(0.0,NORMAL.z),3.);
	ALBEDO = vec3(0.135+0.31*light+0.085*bevel);
	ALPHA = opacity;
}
