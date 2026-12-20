shader_type spatial;
#define HANDWHEEL
#define TIMING_INDEX

// The winding train carries its finish through pickup, travel and backlash.
uniform bool relief = true;
uniform float pitch;
uniform float thickness;
uniform float teeth;
uniform vec3 flank_widths;
varying float cap;

float ink(float d, float width, float aa) {
	return 1.0-smoothstep(width-aa,width+aa,abs(d));
}

vec3 engrave(vec3 base, vec3 point, float footprint, float warmth, out vec2 tilt) {
	tilt = vec2(0.);
	float fade = 1.0-smoothstep(.006,.017,footprint/pitch);
	if (fade<=0.0 || cap<.8 || base.g>base.r+.25) return base;
	float aa = max(.0002,footprint*.34/pitch);
	float y = point.y/thickness;
	vec2 p = point.xz/pitch;
	float r = length(p);
	vec3 gilding = mix(vec3(.8),vec3(1.,.78,.36),warmth);
	vec3 face = base;
	float rim = 1.-3.5/teeth;
	bool small = teeth<24.;
	if (abs(y-.5)<.001) {
		// Interpolate the same root, pitch and tip samples as the cutter.
		float tooth = fract(atan(p.x,p.y)*teeth/TAU+.5)-.5;
		float phase = abs(tooth)*TAU/teeth;
		float width = mix(flank_widths.x,flank_widths.y,clamp(1.+(r-1.)*teeth/2.5,0.,1.));
		width = mix(width,flank_widths.z,clamp((r-1.)*teeth*.5,0.,1.));
		float flank = (width-phase)*r;
		float tip = 1.+2./teeth-r;
		float edge = min(flank,tip);
		float lip = (1.-smoothstep(.002,.016+aa,edge))*smoothstep(.914,.945,r);
		vec2 radial = p/r;
		vec2 side = sign(tooth)*vec2(radial.y,-radial.x);
		tilt = .39*lip*mix(side,radial,smoothstep(-aa,aa,flank-tip));
		face = mix(base*(.70+.30*smoothstep(.89,.97,r)),gilding,lip*.56);
	} else if (abs(y-.4)<.001 || abs(y-1.1)<.001) {
		// Resolve the nearest spoke in the same radial frame as Metalwork.bar.
		float sector = TAU/(small ? 5. : 8.);
		float angle = floor(atan(p.x,p.y)/sector+.5)*sector;
		vec2 axis = vec2(sin(angle),cos(angle));
		vec2 tangent = vec2(axis.y,-axis.x);
		vec2 q = vec2(dot(p,axis),dot(p,tangent));
		tangent *= sign(q.y);
		q.y = abs(q.y);
		if (y<.5) {
			float slope = .115/(.95*rim-.14);
			float crossbar = q.y-slope*(q.x-.14);
			vec2 cut = vec2(q.x-clamp(q.x,.38,.84*rim),crossbar);
			float channel = length(cut);
			vec2 gradient = vec2(cut.x-slope*cut.y,cut.y);
			tilt = -.38*ink(channel-.012,.005,aa)*gradient/max(.001,channel);
			face *= 1.-.60*ink(channel,.012,aa);
			face = mix(face,gilding,.8*ink(channel-.017,.003,aa));
		} else {
			vec2 offset = q-vec2(.925*rim,0.);
			float pin = length(offset);
			face = mix(face,gilding,ink(pin,.021,aa));
			tilt = -.28*ink(pin-.009,.004,aa)*offset/max(.001,pin);
			face *= 1.-.55*ink(pin,.009,aa);
		}
		tilt = axis*tilt.x+tangent*tilt.y;
	} else if (abs(y-.9)<.001) {
		// Crown the turned outer band between the eight fasteners.
		float band = r/rim;
		tilt = .32*clamp((band-.954)*42.,-1.,1.)*p/r;
	} else if (abs(y-1.07)<.001) {
		float a = atan(p.x,p.y);
		float rosette = .188+.014*cos((small ? 10. : 16.)*a);
		float line = max(ink(r-.217,.003,aa),ink(r-rosette,.0035,aa));
		face = mix(face,gilding,line);
	}
	tilt *= relief ? fade : 0.;
	return mix(base,face,fade);
}
#include "res://patina.gdshaderinc"
