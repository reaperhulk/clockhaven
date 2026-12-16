shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled, cull_disabled;
global uniform float world_time;
uniform float polar = 0.0;
uniform float twilight = 0.0;
uniform sampler2D curtains : repeat_enable, filter_linear;

// Cover the same screen as the star field, retaining the sky depth
// behind both the stars and the city at every orthographic size.
void vertex() {
	POSITION = PROJECTION_MATRIX * vec4(0.0,0.0,-67.0,1.0);
	POSITION.xy = vec2(UV.x*2.0-1.0,1.0-UV.y*2.0);
}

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
		if (polar > 0.0) {
			vec2 veil = vec2((1.0-p.x*1.55+world_time*0.021)/TAU,0.18+p.y*0.76);
			float ribbon = texture(curtains,veil).r;
			northern += polar*ribbon*mix(vec3(0.03,0.46,0.28),vec3(0.44,0.12,0.22),p.x);
		}
		ALBEDO = mix(blue,northern,twilight);
	}
}
