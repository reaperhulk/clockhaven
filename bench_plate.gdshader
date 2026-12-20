shader_type spatial;
#define BENCH_PLATE
uniform float boss_z;

// Socket and rose centres mirror about the plate's centreline. Only
// fixed fittings cast a recess here. The removable gear can leave.
vec3 plate_finish(vec3 base, vec2 point, float footprint, bool detail) {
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
		float cut = min(abs(socket - .063), abs(rose - .048));
		float mask = 1. - smoothstep(.006,.025,footprint);
		mask *= 1. - smoothstep(2.48, 2.55, rim);
		float line = 1. - smoothstep(.003, .006 + .45 * footprint, cut);
		base = mix(base, vec3(.53,.27,.075), line * mask * .68);
	}
	return base;
}

#include "res://patina.gdshaderinc"
