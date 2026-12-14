shader_type spatial;
// The bridge is already a single casting. Highlight its outside edges
// in place so the idlers and anything crossing in front still occlude it.
varying vec2 local;
void vertex() {
	local = VERTEX.xy;
}
void fragment() {
	float rim = smoothstep(0.72, 0.98, abs(local.x)) * smoothstep(-0.78, -0.39, local.y);
	ALBEDO = mix(COLOR.rgb, vec3(0.04,0.45,0.52), rim);
	EMISSION = vec3(0.12,0.94,0.83) * rim;
	METALLIC = 0.16;
	ROUGHNESS = 0.48;
}
