shader_type spatial;
render_mode unshaded;

// Use sphere coordinates so the light does not jump when the completed
// core is batched into the deck and the mesh origin moves.
uniform float ignition : hint_range(0.,1.) = 1.;

uniform float saturation = 1.0;

void fragment() {
	float limb = clamp(dot(NORMAL, VIEW), 0., 1.);
	vec3 light = mix(vec3(1.,.38,.075),vec3(1.,.93,.56),smoothstep(0.,.92,limb));
	float phi = 6.2831853 * UV.x;
	float lat = 3.14159265 * UV.y;
	float envelope = sin(lat);
	float strata = 23.*lat+envelope*(3.2*sin(5.*phi+8.*lat)+1.25*sin(11.*phi-13.*lat));
	float bands = sin(strata)*envelope*(1.-smoothstep(.7,2.6,fwidth(strata)));
	// Let the bright front travel from the spindle to the crown.
	// Surface detail breaks up the edge without a wall-clock animation.
	float heat = smoothstep(0.,.24,1.32*ignition-(1.-UV.y)+.065*bands);
	vec3 ember = mix(vec3(.30,.055,.026),vec3(.95,.32,.075),limb);
	ember += vec3(.18,.105,.018)*smoothstep(.35,.94,bands);
	ALBEDO = mix(ember,light+vec3(.0,.039,.06)*bands,heat);
	ALBEDO = mix(vec3(dot(ALBEDO,vec3(0.299,0.587,0.114))),ALBEDO,saturation);
}
