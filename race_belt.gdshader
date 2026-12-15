shader_type spatial;
uniform float saturation = 1.0;
uniform float turn;
uniform float remaining;

void vertex() {
	VERTEX.z += UV2.x * remaining;
}

void fragment() {
	// UV.x measures length in pulley turns. Fade unresolved stitching.
	float phase = UV.x-turn;
	float px = max(fwidth(phase),0.00001);
	float index = abs(fract(phase+0.5)-0.5);
	float stitch = abs(fract(phase*8.0+0.5)-0.5)/8.0;
	float trim = 1.0-smoothstep(0.009,0.009+px,stitch);
	trim *= 1.0-smoothstep(0.02,0.07,px);
	float edge = abs(UV.y-0.5);
	float aa = min(fwidth(UV.y),0.45);
	float welt = smoothstep(0.37-aa*0.5,0.39+aa*0.5,edge);
	vec3 leather = mix(vec3(0.044,0.123,0.168),vec3(0.42,0.20,0.07),welt);
	vec3 brass = vec3(0.87,0.46,0.11);
	// Keep the sapphire timing key legible throughout engagement.
	vec3 surface = mix(leather,brass,trim);
	surface = mix(vec3(dot(surface,vec3(0.299,0.587,0.114))),surface,saturation);
	ALBEDO = mix(surface,vec3(0.12,0.45,1.0),trim*(1.0-smoothstep(0.025,0.045,index)));
	ROUGHNESS = 0.51;
	METALLIC = trim*0.32;
}
