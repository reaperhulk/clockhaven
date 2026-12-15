// Match the fixed sun used by the skyline bake. Fragment normals
// arrive in camera space. Only the edge sheen follows the viewer.
float chalk_light(vec3 normal, mat4 camera_view) {
	return max(0.0,dot(normal,mat3(camera_view)*vec3(-0.3705,0.7986,0.4742)));
}

vec3 chalk_finish(vec3 normal, mat4 camera_view, vec3 tint_color, float amount) {
	float light = chalk_light(normal,camera_view);
	float bevel = pow(1.0-max(0.0,normal.z),3.);
	float value = 0.135+0.31*light+0.085*bevel;
	return mix(vec3(value),value*(0.48+1.3*tint_color),amount*0.78);
}
