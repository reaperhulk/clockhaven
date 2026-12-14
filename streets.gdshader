shader_type spatial;
render_mode shadows_disabled, fog_disabled;
uniform vec2 origin;
uniform float reach = -2.0;
uniform bool lantern = false;
varying vec3 street;

void vertex() {
	street = VERTEX;
	// Recess foreground scenery when sighting along the workshop deck.
	float low = 1.0-smoothstep(0.38,0.74,VIEW_MATRIX[1].z);
	MODELVIEW_MATRIX[3].z -= low*19.0;
}
void fragment() {
	float distance_to_drive = length(street.xz-origin);
	float awake = smoothstep(distance_to_drive-0.65,distance_to_drive+0.65,reach);
	float height = smoothstep(-3.4,0.9,street.y);
	float occlusion = 0.46 + 0.54*height;
	vec3 finish = COLOR.rgb*occlusion;
	vec3 light = lantern ? vec3(1.0,0.66,0.21) : vec3(0.);
	float gray = (0.15+0.28*max(0.0,dot(NORMAL,normalize(vec3(-0.37,0.79,0.53)))))*(0.64+0.36*height);
	gray *= 0.55+0.9*dot(COLOR.rgb,vec3(0.30,0.59,0.11));
	ALBEDO = awake*(lantern ? vec3(0.) : finish);
	EMISSION = mix(vec3(gray),light,awake);
	ROUGHNESS = 0.73;
	SPECULAR = 0.11*awake;
}
