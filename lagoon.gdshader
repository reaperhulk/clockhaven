shader_type spatial;
varying vec2 shore;
varying float tide;

void vertex() {
	shore = VERTEX.xz;
	tide = COLOR.r;
}

void fragment() {
	// Broad ripples stay readable in the regional view. Suppress thin
	// glints below a screen pixel, especially on the approach flight.
	vec2 p = shore;
	vec2 slow = vec2(.22, -.17)*TIME;
	vec2 swell = sin(p*.83 + sin(p.yx*.63 - slow) + slow);
	float c = sin(p.y*4.3 + swell.x*1.5 + TIME*.52)
		+ .68*sin(p.x*2.11 + p.y*3.24 + swell.y*1.6 - TIME*.36);
	float width = fwidth(c);
	float sun = smoothstep(1.43,1.68,c)*(1.-smoothstep(.35,1.1,width));
	float depth = clamp(.27+.12*(swell.x+swell.y)+.39*tide,0.,1.);
	vec3 ink = mix(vec3(.005,.041,.09),vec3(.012,.24,.285),depth);
	float foam = smoothstep(.85,.99,tide+.021*c);
	ALBEDO = ink+vec3(.06,.19,.20)*sun + vec3(.07,.20,.19)*foam;
	EMISSION = ALBEDO*.17;
	METALLIC = .12;
	ROUGHNESS = .57;
}
