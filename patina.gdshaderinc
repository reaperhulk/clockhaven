global uniform bool surface_detail;

// Local coordinates keep the grain attached to the moving and rotating parts.
uniform vec3 pigment : source_color = vec3(1.);
uniform bool use_mesh_color = false;
uniform bool painted_batch = false;
uniform float polish = 0.32;
uniform float saturation = 1.0;
uniform float bounce = 0.0;
varying vec3 local_point;

void vertex() {
	local_point = VERTEX;
}

float grain(vec3 p) {
	p = fract(p * vec3(.1031,.1030,.0973));
	p += dot(p,p.yzx + 33.33);
	return fract((p.x+p.y)*p.z);
}

#ifdef RESTORING
#include "res://chalk.gdshaderinc"
uniform float starting_warmth;
uniform bool lamp = false;
uniform vec3 glow : source_color;
#endif

void fragment() {
	float finish = painted_batch ? (COLOR.a > 0.99 ? 0.79 : COLOR.a) : polish;
	vec3 base = (use_mesh_color || painted_batch) ? COLOR.rgb : pigment;
#ifdef RESTORING
	vec3 sleeping = chalk_finish(NORMAL,base,starting_warmth);
#else
	float tint = saturation;
#ifdef TIMING_INDEX
	// The cyan spoke remains a fixed reference during engagement.
	if (base.g > base.r + 0.25 && base.b > base.r + 0.25) tint = 1.0;
#endif
	base = mix(vec3(dot(base,vec3(0.299,0.587,0.114))),base,tint);
#endif
	// Fade unresolved tool marks before they shimmer during camera moves.
	float footprint = length(fwidth(local_point));
	float wear = 0.5;
	float fleck = 0.5;
	float bands = 0.0;
	if (surface_detail && footprint < 0.055) {
		wear = mix(grain(floor(local_point*42.0)),0.5,smoothstep(0.012,0.055,footprint));
		if (footprint < 0.02) {
			fleck = mix(grain(floor(local_point*130.0)),0.5,smoothstep(0.004,0.02,footprint));
		}
		bands = sin(local_point.y*73.0+sin(local_point.z*9.0))*(1.0-smoothstep(0.018,0.05,footprint));
	}
	ALBEDO = base*(0.858 + 0.085*wear + 0.05*fleck + 0.023*bands);
	EMISSION = ALBEDO*bounce;
	ROUGHNESS = 0.60 - 0.23*finish + 0.06*wear;
	SPECULAR = 0.12 + finish*0.31;
	METALLIC = finish*0.25;
#ifdef RESTORING
	if (lamp) {
		ALBEDO = base;
		EMISSION = glow;
		ROUGHNESS = 1.0;
		METALLIC = 0.0;
		SPECULAR = 0.5;
	}
	// Compatibility combines emission and direct light in linear space.
	// Keep the first live pose as bright as the unlit preview.
	float lit = saturation;
	float chalk = 1.0-lit;
	if (OUTPUT_IS_SRGB) {
		lit = pow(lit,1.0/2.2);
		chalk = pow(chalk,1.0/2.2);
	}
	ALBEDO *= lit;
	EMISSION = EMISSION*lit + sleeping*chalk;
	SPECULAR *= saturation;
	METALLIC *= saturation;
#endif
}
