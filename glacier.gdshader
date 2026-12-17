shader_type spatial;
varying vec3 local;

void vertex() {
	local = VERTEX;
}

void fragment() {
	vec2 p = local.xz + vec2(0.0, 8.0);
	float r = length(p * vec2(.078,.092));
	vec2 q = p * mat2(vec2(.826,.564),vec2(-.564,.826));
	vec2 grain = sin(q * 4.3 + sin(q.yx * 1.7));
	float seam = abs(sin(q.x * 2.27 + grain.y*.22) + .7*sin(q.y*1.18 + grain.x*.12));
	float vein = 1.0-smoothstep(.008,.025+fwidth(seam),seam);
	float rim = smoothstep(.70,1.02,r);
	float depth = clamp(1.35 + local.y,-1.,0.) + 1.;
	vec3 lake = mix(vec3(.032,.115,.175),vec3(.14,.49,.62),rim);
	lake += vec3(.01,.02,.026)*(grain.x+grain.y);
	lake += vec3(.1,.22,.24)*vein*(.2+.7*rim);
	ALBEDO = mix(COLOR.rgb,lake,step(-1.351,local.y));
	EMISSION = .09*ALBEDO + vec3(.011,.075,.10)*rim*depth;
	METALLIC = .19;
	ROUGHNESS = .34;
}
