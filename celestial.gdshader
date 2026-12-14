shader_type spatial;
render_mode unshaded;

// The globe stays fixed inside the orbit drives. Fade its graticule
// before adjacent meridians collapse to the same screen pixel.
uniform float saturation = 1.0;

void fragment() {
	float limb = clamp(dot(NORMAL, VIEW), 0., 1.);
	vec3 body = mix(vec3(.025,.15,.30),vec3(.05,.69,.75),limb*limb);
	body += vec3(.10,.47,.46)*pow(1.-limb,3.);
	vec2 divisions = UV*vec2(12.,6.);
	vec2 pixel = max(fwidth(divisions),vec2(.0001));
	vec2 dist = abs(fract(divisions+.5)-.5);
	vec2 lines = (1.-smoothstep(vec2(.005),.015+pixel,dist))*(1.-smoothstep(.09,.36,pixel));
	float equator = 1.-smoothstep(.018,.026+pixel.y,abs(divisions.y-3.));
	float grid = max(.54*max(lines.x,lines.y),equator*(1.-smoothstep(.09,.36,pixel.y)));
	ALBEDO = mix(body,vec3(.98,.83,.48),grid);
	ALBEDO = mix(vec3(dot(ALBEDO,vec3(0.299,0.587,0.114))),ALBEDO,saturation);
}
