shader_type spatial;
render_mode cull_disabled;
uniform float travel;
varying vec2 water;
void vertex() {
	water = VERTEX.xz;
}
void fragment() {
	// Angular displacement, never elapsed time, carries the ripples.
	float along = water.x - travel*.31;
	float edge = abs(water.y);
	float crest = sin(along*5.2+water.y*3.6+sin(along*2.3-water.y*7.))
		+.62*cos(along*3.-water.y*6.5);
	float foam = smoothstep(.91,1.52,crest)*(1.-smoothstep(.5,1.65,fwidth(crest)));
	vec3 color = mix(vec3(.005,.09,.18),vec3(.015,.42,.46),.45+.24*crest);
	color += vec3(.1,.46,.42)*(foam+.41*smoothstep(.45,.63,edge));
	ALBEDO = color;
	EMISSION = color*.34;
	METALLIC = .23;
	ROUGHNESS = .21;
}
