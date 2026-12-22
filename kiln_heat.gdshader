shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

uniform float phase;
varying float height;
varying vec2 radial;

void vertex() {
	height = clamp(.5 - VERTEX.y * .1, 0., 1.);
	radial = VERTEX.xz;
}

void fragment() {
	float angle = atan(radial.y, radial.x);
	float pulse = sin(7. * angle + 2. * phase - height * 5.);
	float flame = .38 + .13 * pulse + .08 * sin(angle * 13. - 3. * phase);
	float fringe = 1. - smoothstep(.02, flame, height);
	float band = 1. - smoothstep(.025, .085, height);
	float body = .55 + .45 * abs(dot(NORMAL, VIEW));
	ALBEDO = mix(vec3(1., .12, .014), vec3(1., .74, .21), band);
	ALPHA = body * (.6 * fringe + .5 * band + .14 * (1. - height));
}
