shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;
global uniform float world_time;
uniform vec3 tint : source_color;
uniform float front_offset = 0.58;

void vertex() {
	vec3 center = (MODELVIEW_MATRIX * vec4(0.,0.,0.,1.)).xyz;
	POSITION = PROJECTION_MATRIX * vec4(center + vec3(VERTEX.xy,front_offset) * length(MODELVIEW_MATRIX[0].xyz),1.);
}
uniform float saturation = 1.0;

void fragment() {
	float k = max(0.0,1.0-length(UV*2.0-1.0));
	ALBEDO = tint;
	ALPHA = saturation * k*k*k * (0.58 + 0.09*sin(world_time*2.0));
}
