shader_type spatial;
render_mode cull_disabled;
uniform vec3 first : source_color;
uniform vec3 second : source_color;
uniform vec3 third : source_color;
uniform float woven = 0.0;
uniform float stitches = 0.0;
uniform float motif = 0.0;
varying vec2 coord;
void vertex() {
	coord = vec2(VERTEX.x*.5+.5, VERTEX.z);
}
void fragment() {
	vec2 p = coord;
	float row = p.y*3.;
	if (row > woven) { discard; }
	vec3 yarn = row<1. ? first : (row<2. ? second : third);
	// A mirrored jacquard repeat with a gold selvedge.
	vec2 q = abs(vec2(p.x-.5, p.y-1.)) * vec2(2.,1.);
	float diamond = q.x + q.y;
	float wave = abs(q.x - .18*cos(12.*q.y+motif));
	float edge = min(p.x,1.-p.x);
	float line = abs(fract(3.*diamond+.23*motif)-.5);
	float aa = max(.002, fwidth(diamond));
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
	float metal = max(.32*filigree,wire);
	ALBEDO = mix(base,vec3(.98,.65,.23),metal);
	METALLIC = metal*.55;
	ROUGHNESS = mix(.74,.31,metal);
	EMISSION = ALBEDO*.24;
}
