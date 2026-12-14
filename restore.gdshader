shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled, depth_draw_never;

uniform float progress : hint_range(0.,1.);

void fragment() {
	float light = max(0.0, dot(NORMAL,normalize(vec3(-0.37,0.79,0.53))));
	float bevel = pow(1.0-max(0.0,NORMAL.z),3.);
	ALBEDO = vec3(0.135+0.31*light+0.085*bevel);
	ALPHA = 1.0 - smoothstep(0.0, 1.0, progress);
}
