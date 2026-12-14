shader_type spatial;
render_mode shadows_disabled, fog_disabled;
uniform float link_progress = 0.0;
uniform int bank = -1;
uniform float reading;
uniform bool lantern = false;
varying vec3 street;

void vertex() {
	street = VERTEX;
	// Recess foreground scenery when sighting along the workshop deck.
	float low = 1.0-smoothstep(0.38,0.62,VIEW_MATRIX[1].z);
	MODELVIEW_MATRIX[3].z -= low*19.0;
}
void fragment() {
	float awake = smoothstep(0.0,1.0,link_progress);
	float height = smoothstep(-3.4,0.9,street.y);
	float occlusion = 0.76 + 0.24*height;
	vec3 finish = COLOR.rgb*occlusion;
	vec3 light = vec3(0.);
	if (lantern) {
		vec2 a = bank==1 ? vec2(-10.,-30.) : (bank==2 ? vec2(13.,-24.2) : vec2(0.));
		float arc = atan(street.x-a.x,street.z-a.y);
		if (bank==1 && arc<0.) arc += 6.283185;
		float position = bank==0 ? (arc+.685)/1.37 : (bank==1 ? (arc-2.66159)/1.33 : (arc-.78)/1.76);
		if (bank==0 && abs(street.x)>6.6) {
			float side = sign(street.x);
			vec3 v = street-vec3(7.78*side,-3.14,7.22);
			vec2 plane = vec2(cos(.2)*v.x-side*sin(.2)*v.z,v.y-2.48);
			position = (atan(plane.x,plane.y)+1.98)/3.96;
		}
		if (bank>0) position = floor(position*4.)*.25+.125;
		bool lit = position < reading;
		light = lit ? (bank==1 ? vec3(1.,.43,.13) : vec3(.21,1.,.96)) : vec3(.11,.17,.22);
		if (bank>0 && lit) awake = 1.;
	}
	float gray = (0.15+0.28*max(0.0,dot(NORMAL,normalize(vec3(-0.37,0.79,0.53)))))*(0.64+0.36*height);
	gray *= 0.55+0.9*dot(COLOR.rgb,vec3(0.30,0.59,0.11));
	// Compatibility combines lit pigment and emission in linear light.
	// Weighting both in display space makes the midpoint go dark.
	float pigment = awake;
	float chalk = 1.0-awake;
	if (OUTPUT_IS_SRGB && !lantern && awake>0.0 && awake<1.0) {
		pigment = pow(pigment,1.0/2.2);
		chalk = pow(chalk,1.0/2.2);
	}
	ALBEDO = lantern ? vec3(0.) : pigment*finish;
	EMISSION = lantern ? mix(vec3(gray),light,awake) : vec3(chalk*gray);
	ROUGHNESS = 0.73;
	SPECULAR = 0.11*awake;
}
