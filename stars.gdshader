shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, fog_disabled, shadows_disabled, cull_disabled;
global uniform float world_time;
uniform float twilight = 0.0;
varying vec3 light_color;

void vertex() {
	POSITION = PROJECTION_MATRIX * vec4(0.0,0.0,-54.0,1.0);
	POSITION.xy = vec2(VERTEX.x*2.0-1.0,1.0-VERTEX.y*2.0);
	float pulse = 0.78+0.22*sin(world_time*COLOR.g*1.6+COLOR.r*6.28);
	light_color = mix(vec3(0.62,0.8,1.0),vec3(1.0,0.88,0.58),COLOR.b)*pulse*twilight;
}

void fragment() {
	float r = length(UV);
	ALBEDO = light_color;
	ALPHA = 0.78*max(0.0,1.0-r*2.2)+0.22*pow(max(0.0,1.0-r),2.0);
}
