shader_type spatial;

// Local coordinates keep the grain attached to the moving and rotating parts.
uniform vec3 pigment : source_color = vec3(1.);
uniform bool use_mesh_color = false;
uniform float polish = 0.32;
varying vec3 local_point;

void vertex() {
	local_point = VERTEX;
}

float grain(vec3 p) {
	p = fract(p * vec3(.1031,.1030,.0973));
	p += dot(p,p.yzx + 33.33);
	return fract((p.x+p.y)*p.z);
}

void fragment() {
	vec3 base = use_mesh_color ? COLOR.rgb : pigment;
	float wear = grain(floor(local_point*42.0));
	float fleck = grain(floor(local_point*130.0));
	float bands = sin(local_point.y*73.0+sin(local_point.z*9.0));
	ALBEDO = base*(0.806 + 0.14*wear + 0.08*fleck + 0.035*bands);
	ROUGHNESS = 0.56 - 0.24*polish + 0.16*wear;
	SPECULAR = 0.13 + polish*0.47;
	METALLIC = polish*0.21;
}
