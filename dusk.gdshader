shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled;
global uniform float world_time;

uniform float twilight = 0.0;
float hash(vec2 p) {
	return fract(sin(dot(p,vec2(41.3,173.5)))*4378.1);
}

void fragment() {
	vec2 p = SCREEN_UV;
	float x = p.x + world_time*0.012;
	float crest = 0.45 + sin(x*7.0)*0.12 + sin(x*15.0)*0.024;
	float rays = 0.68 + 0.16*sin(x*97.0+p.y*11.0) + 0.13*sin(x*175.0+p.y*14.0);
	float glow = exp(-abs(p.y-crest)*5.7)*rays;
	vec3 blue = mix(vec3(0.026,0.055,0.097),vec3(0.078,0.15,0.215),p.y);
	vec3 northern = mix(vec3(0.028,0.039,0.126),vec3(0.11,0.065,0.158),p.y);
	northern += glow * mix(vec3(0.008,0.36,0.34),vec3(0.25,0.11,0.42),smoothstep(0.12,0.58,p.x));
	vec2 grid = p*vec2(48.,30.);
	float seed = hash(floor(grid));
	float star = max(0.,1.0-length(fract(grid)-0.5)*16.)*step(0.69,seed);
	northern += vec3(0.7,0.82,1.0)*star*(0.73+0.27*sin(world_time+seed*500.));
	ALBEDO = mix(blue,northern,twilight);
}
