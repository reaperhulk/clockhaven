shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
uniform vec4 tint : source_color;

varying float reach;

void vertex() {
	reach = clamp(.5-VERTEX.y*.1,0.,1.);
}

void fragment() {
	// Feather both edges of the light shaft. Each face contributes half.
	float across = clamp(abs(dot(NORMAL,VIEW)),0.,1.);
	float power = pow(across,3.) * pow(1.-reach,2.);
	ALBEDO = mix(tint.rgb,vec3(1.),.62*(1.-reach));
	ALPHA = .39 * power;
}
