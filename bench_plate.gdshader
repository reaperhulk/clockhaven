shader_type spatial;
#define BENCH_PLATE
uniform float boss_z;
uniform bool relief = true;

// The two socket caps share a .06 top plane. Roll their shoulders
// into the enamel centre and the outer wall without adding a mesh.
vec2 socket_bevel(vec2 point, float footprint) {
	vec2 axis = point - vec2(sign(point.x)*1.88,0.);
	float radius = length(axis);
	if (radius < .666 || radius > .741) return vec2(0.);
	float shoulder = smoothstep(.715,.740,radius) - (1. - smoothstep(.670,.689,radius));
	return normalize(axis) * shoulder * .78 * (1. - smoothstep(.006,.024,footprint));
}

// Socket and rose centres mirror about the plate's centreline. Only
// fixed fittings cast a recess here. The removable gear can leave.
vec3 plate_finish(vec3 base, vec2 point, float footprint, bool detail, inout float finish, out vec2 tilt) {
	tilt = vec2(0.);
	vec2 p = vec2(abs(point.x), point.y);
	float rim = length(p);
	float socket = length(p - vec2(1.88, 0.0)) - 0.74;
	float rose = length(p - vec2(1.34, -1.32)) - 0.51;
	float rear = length(p - vec2(0.0, -2.1)) - 0.74;
	float boss = length(p - vec2(0., boss_z)) - 0.18;
	float gap = min(min(socket, rear), min(rose * 1.6, boss * 1.4));
	gap = min(gap, min(abs(rim - 2.60) - .02, abs(rim - 2.85) - .03) * 2.);
	float seat = 1. - smoothstep(0., .105, gap);
	base *= 1. - .64 * seat * seat;
	if (detail && rim < 2.58) {
		// Round the narrow brass wire in the existing recess. The signed
		// cross section directs each flank toward a different light panel.
		bool outer = abs(socket - .063) < abs(rose - .048);
		float offset = outer ? socket - .063 : rose - .048;
		float cut = abs(offset);
		float mask = 1. - smoothstep(.006,.025,footprint);
		mask *= 1. - smoothstep(2.48, 2.55, rim);
		float line = 1. - smoothstep(.003, .006 + .45 * footprint, cut);
		float coverage = line * mask;
		base = mix(base, vec3(.62,.33,.09), coverage * .90);
		finish = mix(finish, .88, coverage);
		if (coverage > 0.) {
			vec2 axis = (p - (outer ? vec2(1.88,0.) : vec2(1.34,-1.32))) * vec2(sign(point.x),1.);
			tilt = normalize(axis) * (offset / .006) * coverage * .52 * (1. - smoothstep(.003,.010,footprint));
		}
	}
	return base;
}

#include "res://patina.gdshaderinc"
