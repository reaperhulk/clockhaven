shader_type spatial;
uniform vec4 profile;

void vertex() {
	float u = VERTEX.x;
	float angle = TAU * profile.z * (1.0-u);
	vec2 radial = vec2(cos(angle),sin(angle));
	float r = profile.x + profile.y * (u-profile.w*u*(1.0-u)) + VERTEX.z;
	VERTEX = vec3(radial.x*r,0.061+VERTEX.y,radial.y*r);
	NORMAL = vec3(radial.x*NORMAL.z,NORMAL.y,radial.y*NORMAL.z);
}

void fragment() {
	float wind = profile.z-3.5;
	ALBEDO = mix(vec3(0.20,0.32,0.49), vec3(0.5,0.72,0.99),wind);
	METALLIC = 0.33;
	ROUGHNESS = 0.38;
	EMISSION = ALBEDO * (0.08 + wind * 0.24);
}
