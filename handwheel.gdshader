shader_type spatial;
#define HANDWHEEL

// Only the input wheel has this finish. Coordinates follow the keyed
// wheel through both forward travel and backlash.
uniform float pitch;
uniform float thickness;
uniform float teeth;
uniform vec3 flank_widths;
varying float cap;

float ink(float d, float width, float aa) {
	return 1.0-smoothstep(width-aa,width+aa,abs(d));
}

vec3 engrave(vec3 base, vec3 point, float footprint) {
	float fade = 1.0-smoothstep(.006,.017,footprint/pitch);
	if (fade<=0.0 || cap<.8 || base.g>base.r+.25) return base;
	float aa = max(.0002,footprint*.34/pitch);
	float y = point.y/thickness;
	vec2 p = point.xz/pitch;
	float r = length(p);
	vec3 gilding = vec3(1.,.78,.36);
	vec3 face = base;
	if (abs(y-.5)<.001) {
		// Interpolate the same root, pitch and tip samples as the cutter.
		float phase = abs(fract(atan(p.x,p.y)*teeth/TAU+.5)-.5)*TAU/teeth;
		float width = mix(flank_widths.x,flank_widths.y,clamp(1.+(r-1.)*teeth/2.5,0.,1.));
		width = mix(width,flank_widths.z,clamp((r-1.)*teeth*.5,0.,1.));
		float edge = min((width-phase)*r,1.+2./teeth-r);
		float lip = (1.-smoothstep(.002,.013+aa,edge))*smoothstep(.914,.945,r);
		face = mix(base*(.70+.30*smoothstep(.89,.97,r)),gilding,lip*.82);
	} else if (abs(y-.4)<.001 || abs(y-1.1)<.001) {
		// Fold the eight paired spokes onto a single half-sector.
		vec2 q = abs(p);
		q = vec2(max(q.x,q.y),min(q.x,q.y));
		if (q.y>q.x*.41421356) q = vec2(q.x+q.y,q.x-q.y)*.70710678;
		if (y<.5) {
			float crossbar = q.y-.115*(q.x-.14)/(.95*(1.-3.5/teeth)-.14);
			float channel = length(vec2(q.x-clamp(q.x,.38,.735),crossbar));
			face *= 1.-.60*ink(channel,.012,aa);
			face = mix(face,gilding,.8*ink(channel-.017,.003,aa));
		} else {
			float pin = length(q-vec2(.81,0.));
			face = mix(face,gilding,ink(pin,.021,aa));
			face *= 1.-.55*ink(pin,.009,aa);
		}
	} else if (abs(y-1.07)<.001) {
		float a = atan(p.x,p.y);
		float rosette = .188+.014*cos(16.*a);
		float line = max(ink(r-.217,.003,aa),ink(r-rosette,.0035,aa));
		face = mix(face,gilding,line);
	}
	return mix(base,face,fade);
}
#include "res://patina.gdshaderinc"
