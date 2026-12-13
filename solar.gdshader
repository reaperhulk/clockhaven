shader_type spatial;
render_mode unshaded;

// Use sphere coordinates so the light does not jump when the completed
// core is batched into the deck and the mesh origin moves.
void fragment() {
	float limb = clamp(dot(NORMAL, VIEW), 0., 1.);
	vec3 light = mix(vec3(1.,.38,.075),vec3(1.,.93,.56),smoothstep(0.,.92,limb));
	float phi = 6.2831853 * UV.x;
	float lat = 3.14159265 * UV.y;
	float envelope = sin(lat);
	float strata = 23.*lat+envelope*(3.2*sin(5.*phi+8.*lat)+1.25*sin(11.*phi-13.*lat));
	float bands = sin(strata)*envelope*(1.-smoothstep(.7,2.6,fwidth(strata)));
	ALBEDO = light+vec3(.0,.039,.06)*bands;
}
