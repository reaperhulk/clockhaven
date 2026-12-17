shader_type spatial;
render_mode unshaded;

uniform vec3 glass : source_color;
uniform float intensity = 1.0;

void fragment() {
	float height = 1.0 - abs(2.0 * UV.y - 1.0);
	float center = smoothstep(0.0, 1.0, height);
	float face = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float light = center * (0.46 + 0.54 * face);
	float edge = pow(1.0 - face, 3.0);
	vec3 color = glass * (0.44 + light * 1.45);
	ALBEDO = mix(vec3(0.025, 0.055, 0.07), mix(color, vec3(1.0, 0.87, 0.52), light * light * 0.76) + edge * 0.23, intensity);
}
