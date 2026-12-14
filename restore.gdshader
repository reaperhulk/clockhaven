shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled, depth_draw_never;

// Only the current operation receives this overlay. Depth testing against
// the live model keeps the moving teeth, cams and carriers in register.
uniform vec3 origin;
uniform vec3 direction;
uniform float progress;
varying float reach;

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	reach = dot(world - origin, direction);
}

void fragment() {
	float light = max(0.0, dot(NORMAL,normalize(vec3(-0.37,0.79,0.53))));
	float bevel = pow(1.0-max(0.0,NORMAL.z),3.);
	vec3 chalk = vec3(0.135+0.31*light+0.085*bevel);
	float delta = reach - progress;
	float edge = 1.0 - smoothstep(0.0,0.04,abs(delta));
	ALBEDO = mix(chalk,vec3(1.0,0.71,0.28),edge);
	ALPHA = max(edge, smoothstep(-0.045,0.045,delta));
}
