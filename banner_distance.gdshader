shader_type spatial;

// Each channel carries one row of seven loom keys. The unit box is
// stretched by the instance transform, so the pattern stays on the cloth.
varying flat vec4 bands;
varying vec2 weave;
varying flat float front;

void vertex() {
	bands = round(INSTANCE_CUSTOM * 127.0);
	weave = (vec2(VERTEX.x,-VERTEX.y)+0.5)*vec2(7.,4.);
	front = step(0.9,NORMAL.z);
}

void fragment() {
	vec2 cell = clamp(floor(weave),vec2(0.),vec2(6.,3.));
	float key = mod(floor(bands[int(cell.y)] * exp2(-cell.x)),2.);
	vec2 p = abs(weave-cell-0.5);
	float diamond = p.x*3.90625+p.y;
	float aa = max(0.02,0.5*fwidth(diamond));
	float jewel = 1.-smoothstep(0.42-aa,0.42+aa,diamond);
	float thread = 1.-smoothstep(0.04,0.04+max(0.01,fwidth(weave.y)),p.y);
	float seam = smoothstep(0.43,0.5,p.x);
	float fold = 0.82+0.13*cos(weave.x*6.2831853)+0.05*cos(weave.y*1.5707963);
	vec3 dye = COLOR.rgb*fold;
	vec3 stitch = mix(vec3(0.33,0.93,0.88),vec3(1.,0.77,0.41),key);
	float silk = front*max(jewel,thread*0.15+seam*0.14);
	ALBEDO = mix(dye,stitch,silk);
	EMISSION = stitch*silk*0.18;
	ROUGHNESS = 0.65;
	METALLIC = 0.12;
}
