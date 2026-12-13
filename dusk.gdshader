shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled;
global uniform float world_time;
uniform float twilight = 0.0;
uniform sampler2D curtains : repeat_enable, filter_linear;

void fragment() {
	vec2 p = SCREEN_UV;
	vec3 blue = mix(vec3(0.026,0.055,0.097),vec3(0.078,0.15,0.215),p.y);
	ALBEDO = blue;
	if (twilight > 0.0) {
		// The horizontal period is TAU. The vertical ends aren't periodic,
		// so keep the bilinear filter between the first and last texel centers.
		float h = float(textureSize(curtains,0).y);
		vec2 uv = vec2((p.x+world_time*0.012)/TAU,(p.y*(h-1.0)+0.5)/h);
		float glow = texture(curtains,uv).r;
		vec3 northern = mix(vec3(0.028,0.039,0.126),vec3(0.11,0.065,0.158),p.y);
		northern += glow * mix(vec3(0.008,0.36,0.34),vec3(0.25,0.11,0.42),smoothstep(0.12,0.58,p.x));
		ALBEDO = mix(blue,northern,twilight);
	}
}
