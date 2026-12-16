shader_type spatial;
#include "res://chalk.gdshaderinc"
render_mode shadows_disabled, fog_disabled;
uniform float link_progress = 0.0;
uniform int bank = -1;
uniform float reading;
uniform bool lantern = false;
varying vec3 street;
uniform vec4 bed;
uniform vec3 work_table;
uniform float stages;
varying flat float engraving_px;

// Recessed enamel and brass are flush with the existing casting.
// The stroke widths include a pixel footprint for the kingdom view.
float stripe(float d, float width, float px) {
	return clamp((width+px-abs(d))/(2.0*px),0.0,min(1.0,width/px));
}

vec3 engraving(vec2 p, float px) {
	float r = length(p);
	float table = length(p-work_table.xy);
	float edge = min(r-1.82,table-work_table.z);
	vec2 rail = vec2(dot(p,bed.wz*vec2(1.,-1.)),dot(p,bed.zw));
	float channel = max(abs(rail.x)-1.02,-rail.y);
	float trim = min(edge,channel);
	float wire = stripe(trim-.19,.042,px)+stripe(trim-.34,.019,px);
	float casing = stripe(trim-.19,.21,px);
	float shadow = stripe(trim-.5,.07,px);
	float angle = atan(-rail.x,rail.y);
	// Count clockwise from the back of the incoming shaft. Each
	// link, tower and beacon contributes twelve divisions.
	float mark = (angle+PI)*36.0/TAU;
	float division = abs(fract(mark)-.5)*r*TAU/36.0;
	float cut = stripe(division,.023,px)*stripe(edge-.89,.41,px);
	float ticks = stripe(division,.052,px)*stripe(r-2.52,.15,px);
	float scale = stripe(r-2.52,.17,px);
	float lit = clamp(stages*12.-floor(mark),0.,1.);
	float outer = stripe(trim-1.45,.038,px)+stripe(trim-1.55,.02,px);
	float joints = stripe(division,.025,px)*smoothstep(.5-px,.5+px,trim);
	float ribs = stripe(division,.063,px)*stripe(trim-1.01,.23,px);
	vec3 metal = mix(vec3(.13,.29,.36),vec3(.21,.36,.40),stripe(trim-.95,.42,px));
	metal = mix(metal,vec3(.04,.09,.14),max(max(casing,shadow),joints));
	metal = mix(metal,vec3(.79,.55,.27),clamp(wire+.77*outer+.63*ribs,0.,1.));
	metal = mix(metal,vec3(.055,.11,.14),max(cut,scale));
	metal = mix(metal,mix(vec3(.36,.28,.19),vec3(.98,.63,.19),lit),ticks);
	// Scribe the spindle seats, visible before the machinery is fitted.
	float seat = min(r,table);
	float pin = max(abs(rail.x),abs(rail.y));
	float bore = stripe(seat-.27,.04,px)+stripe(seat-.48,.028,px);
	float score = stripe(edge+.22,.04,px)+stripe(edge+.35,.02,px);
	float crosshair = stripe(min(abs(rail.x),abs(rail.y)),.025,px)*stripe(pin-.87,.29,px);
	return mix(metal,vec3(.59,.42,.25),clamp(bore+score+crosshair,0.,1.));
}

// Twenty-four ribs divide the foundation. Each spans four tooth pitches.
vec3 foundation(vec2 p, float px, vec3 base) {
	float r = length(p);
	float turn = atan(p.x,p.y)/TAU;
	float tick = abs(fract(turn*96.+.5)-.5)*r*TAU/96.;
	float spoke = abs(fract(turn*24.+.5)-.5)*r*TAU/24.;
	float track = stripe(r-4.04,.245,px);
	float wire = stripe(abs(r-4.04)-.245,.018,px)+stripe(r-3.67,.012,px);
	float divisions = stripe(tick,.022,px)*stripe(r-4.12,.103,px);
	float bevel = stripe(spoke-.105,.014,px)*stripe(r-3.02,.61,px);
	vec3 enamel = mix(base,vec3(.026,.07,.096),track);
	return mix(enamel,vec3(.76,.50,.24),clamp(wire+divisions+bevel,0.,1.));
}

void vertex() {
	street = VERTEX;
	// The orthographic lens has one pixel scale across the whole
	// horizontal face. Other faces skip the inlay entirely.
	engraving_px = 0.;
	bool dial = dot(bed.zw,bed.zw)>.5 && abs(VERTEX.y+2.45)<.0002;
	bool plate = bank==0 && abs(VERTEX.y+2.53)<.0002;
	if (!lantern && (dial || plate) && NORMAL.y>.999) {
		float tilt = max(.1,VIEW_MATRIX[1].z);
		float units = 2.0/(PROJECTION_MATRIX[1].y*VIEWPORT_SIZE.y);
		engraving_px = clamp(.43*units*length(vec2(1.,1./tilt)),.002,.25);
	}
	// Recess foreground scenery when sighting along the workshop deck.
	float low = 1.0-smoothstep(0.38,0.62,VIEW_MATRIX[1].z);
	MODELVIEW_MATRIX[3].z -= low*19.0;
}
void fragment() {
	float awake = smoothstep(0.0,1.0,link_progress);
	float height = smoothstep(-3.4,0.9,street.y);
	float occlusion = 0.76 + 0.24*height;
	vec3 surface = COLOR.rgb;
	bool engraved = engraving_px>0. && bank!=0;
	if (bank==0 && engraving_px>0.) {
		surface = foundation(street.xz,engraving_px,surface);
	}
	if (engraved) {
		surface = engraving(street.xz-bed.xy,engraving_px);
	}
	float exposure = COLOR.a;
	vec3 finish = surface*occlusion*(engraved ? 1. : .43+.77*exposure);
	vec3 light = vec3(0.);
	if (lantern) {
		vec2 a = bank==1 ? vec2(-10.,-30.) : (bank==2 ? vec2(13.,-24.2) : vec2(0.));
		float arc = atan(street.x-a.x,street.z-a.y);
		if (bank==1 && arc<0.) arc += 6.283185;
		float position = bank==0 ? (arc+.685)/1.37 : (bank==1 ? (arc-2.66159)/1.33 : (arc-.78)/1.76);
		if (bank==0 && abs(street.x)>6.6) {
			float side = sign(street.x);
			vec3 v = street-vec3(7.78*side,-3.14,7.22);
			vec2 plane = vec2(cos(.2)*v.x-side*sin(.2)*v.z,v.y-2.48);
			position = (atan(plane.x,plane.y)+1.98)/3.96;
		}
		float power = bank>0 ? clamp(reading*4.-floor(position*4.),0.,1.) : float(position<reading);
		light = mix(vec3(.11,.17,.22),bank==1 ? vec3(1.,.43,.13) : vec3(.21,1.,.96),power);
		if (bank>0) awake = max(awake,power);
	}
	float gray = (0.15+0.28*chalk_light(NORMAL,VIEW_MATRIX))*(0.64+0.36*height);
	float value = dot(surface,vec3(0.30,0.59,0.11));
	gray *= engraved ? .30+2.05*value : .55+.9*value;
	if (!lantern && !engraved) {
		gray *= (.25+1.19*exposure)*(.69+1.42*value);
	}
	// Compatibility combines lit pigment and emission in linear light.
	// Weighting both in display space makes the midpoint go dark.
	float pigment = awake;
	float chalk = 1.0-awake;
	if (OUTPUT_IS_SRGB && !lantern && awake>0.0 && awake<1.0) {
		pigment = pow(pigment,1.0/2.2);
		chalk = pow(chalk,1.0/2.2);
	}
	ALBEDO = lantern ? vec3(0.) : pigment*finish;
	EMISSION = lantern ? mix(vec3(gray),light,awake) : vec3(chalk*gray);
	ROUGHNESS = 0.73;
	SPECULAR = 0.11*awake;
}
