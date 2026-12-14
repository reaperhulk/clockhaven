instance uniform float warmth : instance_index(0) = 0.0;
vec3 chalk_finish(vec3 normal, vec3 pigment, float amount) {
	float light = max(0.0, dot(normal,normalize(vec3(-0.37,0.79,0.53))));
	float bevel = pow(1.0-max(0.0,normal.z),3.);
	float value = 0.135+0.31*light+0.085*bevel;
	return mix(vec3(value),value*(0.48+1.3*pigment),amount*0.78);
}
