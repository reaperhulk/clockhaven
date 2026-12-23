shader_type spatial;
render_mode cull_disabled;
uniform vec3 first : source_color;
uniform vec3 second : source_color;
uniform vec3 third : source_color;
uniform float woven = 0.0;
uniform bool linked = false;
uniform float stitches = 0.0;
uniform float selvedge = 0.0;
uniform bool tricolour = false;
uniform float motif = 0.0;
uniform vec3 inlays = vec3(0.0);
varying vec2 coord;
void vertex() {
	coord = vec2(VERTEX.x*.5+.5, VERTEX.z);
}
void fragment() {
	vec2 p = coord;
	float row = p.y*3.;
	// Two tension tapes span the open warp between the reeds. Their
	// centre lines follow the sixth warp thread on each side. The reeds
	// cover the cut ends as they advance, even when one side is braked.
	float tape = abs(abs(p.x-.5)-1.02/2.584);
	float pixel = max(.001, fwidth(p.x));
	if (row > woven && (!linked || tape>.037)) { discard; }
	vec3 yarn = row<1. ? first : (row<2. ? second : third);
	// A mirrored jacquard repeat with a gold selvedge.
	vec2 q = abs(vec2(p.x-.5, p.y-1.)) * vec2(2.,1.);
	float diamond = q.x + q.y;
	float wave = abs(q.x - .18*cos(12.*q.y+motif));
	float edge = min(p.x,1.-p.x);
	float line = abs(fract(3.*diamond+.23*motif)-.5);
	// Limit the footprint of the gilt lines before they merge into
	// a solid sheet at map scale. Keep the average thread coverage.
	float footprint = max(.002, fwidth(diamond));
	float aa = min(.042,footprint);
	float distant = smoothstep(.045,.16,footprint);
	float filigree = 1.-smoothstep(.03,.03+aa*2.,line);
	float star = max(q.x,q.y)+.12*min(q.x,q.y);
	float crest = min(star, diamond*.71);
	float border = abs(edge-.063);
	float wire = 1.-smoothstep(.006,.006+aa, min(border,abs(crest-.39)));
	wire = max(wire,1.-smoothstep(.01,.01+aa,abs(wave-.49)));
	vec2 strands = vec2(190.,133.)*p;
	vec2 detail = (1.-smoothstep(vec2(.4),vec2(1.),fwidth(strands)))*sin(strands*6.283185);
	vec3 base = yarn*(.51+.19*step(.5,fract(diamond*3.))+.065*(detail.x+detail.y));
	base = mix(base,vec3(.027,.038,.106),.72*step(.88,q.x));
	// Both halves keep the same registration at the centre seam.
	vec2 emblem = abs(vec2(fract(p.x*5.)-.5, (p.y-.22)*4.));
	float seam = abs(emblem.x+emblem.y-.26);
	if (stitches>.5) {
		wire = max(wire,1.-smoothstep(.041,.041+aa*3.,seam));
	}
	if (stitches>1.5) {
		vec2 knot = abs(vec2(fract(p.x*3.)-.5,(p.y-.59)*3.));
		float starline = min(knot.y+.45*knot.x,knot.x+.45*knot.y);
		wire = max(wire,1.-smoothstep(.153,.153+aa*2.,starline));
	}
	// The two link directions leave different woven edges, with the
	// same repeat on either side of the centre seam.
	if (selvedge>.5) {
		float band = 1.-smoothstep(.137,.137+aa,edge);
		float braid = abs(fract(row*2.)-.5);
		float gold = 1.-smoothstep(.008,.008+aa,abs(edge-.113));
		vec3 trim = mix(vec3(.002,.049,.091),vec3(.021,.75,.72),smoothstep(.02,.085,edge));
		if (selvedge>1.5) {
			trim = vec3(.33,.075,.035);
			float knot = abs(edge-.069)+braid*.108;
			gold = max(1.-smoothstep(.054,.054+aa,knot),smoothstep(.10,.10+aa,edge));
		}
		base = mix(base,trim,band);
		wire = mix(wire,gold,band);
		filigree *= 1.-band;
	}
	// Paired enamel lozenges on both faces of each woven band.
	float dye = row<1. ? inlays.x : (row<2. ? inlays.y : inlays.z);
	if (dye>.5) {
		float jewel = abs(abs(p.x-.5)-.305)*2.8 + abs(fract(row)-.4);
		float rim = 1.-smoothstep(.245,.245+aa*2.,jewel);
		float core = 1.-smoothstep(.17,.17+aa*2.,jewel);
		vec3 stone = dye<1.5 ? vec3(1.,.07,.10) : (dye<2.5 ? vec3(.03,.88,.86) : vec3(.45,.12,1.));
		base = mix(base,stone*(1.15-jewel*3.),core);
		wire = mix(wire,1.,rim)*(1.-core);
		filigree *= 1.-core;
	}
	// The paired halves meet at a striped, gold-edged rosette.
	if (tricolour) {
		float cut = max(diamond*.71, max(q.x,q.y));
		float seal = 1.-smoothstep(.266,.266+aa,cut);
		float rays = min(min(q.x,q.y),abs(q.x-q.y)*.71);
		float gold = max(smoothstep(.205,.205+aa,cut),1.-smoothstep(.018,.018+aa,rays));
		base = mix(base,vec3(.007,.052,.105),seal);
		wire = mix(wire,gold,seal);
		filigree *= 1.-seal;
	}
	if (linked && row > woven) {
		float core = 1.-smoothstep(.020,.020+min(pixel,.015),tape);
		float chevron = abs(fract(p.y*5.+tape*8.)-.5);
		float braid = 1.-smoothstep(.055,.13+aa,chevron);
		vec3 silk = selvedge>1.5 ? vec3(1.,.39,.045) : vec3(.008,.81,.69);
		base = mix(vec3(.006,.05,.11),silk,core);
		wire = max(smoothstep(.027,.034,tape),braid*(1.-distant));
		filigree = 0.;
	}
	float metal = mix(max(.32*filigree,wire),.17,distant);
	ALBEDO = mix(base,vec3(.98,.65,.23),metal);
	METALLIC = metal*.55;
	ROUGHNESS = mix(.74,.31,metal);
	EMISSION = ALBEDO*.24;
}
