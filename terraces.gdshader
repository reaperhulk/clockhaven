shader_type spatial;

// Each islet carries its station number in the alpha byte. Shared geometry
// keeps the landscape to a single draw even during a pumping stroke.
uniform float drained[36];
varying float progress;
varying float elevation;

void vertex() {
	progress = drained[int(round(COLOR.a*255.0))];
	elevation = VERTEX.y;
	VERTEX.y += .28 * progress;
}

void fragment() {
	vec3 stone = COLOR.rgb;
	float luma = dot(stone, vec3(.23,.65,.12));
	vec3 wet = vec3(.32,.56,.68) * luma;
	float exposed = smoothstep(-1.29,-.86,elevation + .28*progress);
	ALBEDO = mix(wet,stone,.21 + progress*.79)*(.67+.33*exposed);
	ROUGHNESS = .42+.44*exposed;
}
