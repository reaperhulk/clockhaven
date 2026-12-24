global uniform bool surface_detail;
global uniform sampler2D studio_light : filter_linear, repeat_disable;
global uniform sampler2D lamp_light : filter_linear_mipmap, repeat_disable;
uniform bool deck_light = false;

// Octahedral reflection lookup. The four soft panels are convolved offline.
vec2 studio_uv(vec3 r) {
	r /= dot(abs(r),vec3(1.));
	vec2 uv = 0.5+0.5*(r.z<0.0 ? (1.0-abs(r.yx))*mix(vec2(-1.),vec2(1.),step(vec2(0.),r.xy)) : r.xy);
	// Half-texel inset keeps bilinear reads inside each atlas tile.
	return (uv*127.0+0.5)/vec2(128.0,256.0);
}

// Local coordinates keep the grain attached to the moving and rotating parts.
uniform vec3 pigment : source_color = vec3(1.);
uniform bool use_mesh_color = false;
uniform bool painted_batch = false;
uniform float polish = 0.32;
uniform float saturation = 1.0;
uniform float bounce = 0.0;
varying vec3 local_point;
#ifdef TERRACE
varying float window_heat;
uniform bool paint_by_rise = false;
varying float roof_paint;
#endif

#ifdef BRIDGE_TRACE
uniform vec2 bridge_axis;
uniform vec2 return_front;
uniform vec2 return_fork;
uniform vec2 east_dock;
varying vec3 return_path;
varying float edge_light;
#endif

void vertex() {
#ifdef BRIDGE_TRACE
	// The hub, pinion and both deck leaves share a radial axis. Select
	// the correct instance even when several bridges share one draw.
	vec2 axis = normalize(MODEL_MATRIX[3].xz);
	float edge = painted_batch ? smoothstep(0.30,0.38,abs(VERTEX.x)) : smoothstep(0.37,0.51,length(VERTEX.xz));
	edge_light = step(0.999,dot(axis,bridge_axis))*edge;
	// Only the southern two bridges run a reward back to the Bell.
	// Test the instance origin so spokes stay on the selected side.
	float east = step(0.,axis.x);
	float front = mix(return_front.x,return_front.y,east);
	float radius = length((MODEL_MATRIX*vec4(VERTEX,1.)).xz);
	// The two reductions can instance the same casting on opposite
	// forks. Test the spindle against the centerline, never a tooth.
	vec2 lateral = vec2(-east_dock.y,east_dock.x*(2.*east-1.));
	float lane = dot(MODEL_MATRIX[3].xz,lateral);
	float seated = step(-.25,lane*mix(return_fork.x,return_fork.y,east));
	return_path = vec3(radius-front,seated*step(0.,axis.y)*mix(.48,1.,edge),east);
#endif
#ifdef TERRACE
	// The cam stretches each house along local Y. Divide out the
	// common dock scale. A combined, seated row always reads one.
	float rise = length(MODEL_MATRIX[1].xyz) / max(0.0001, length(MODEL_MATRIX[0].xyz));
	// Spires open over an already lit socket. Their glass stays lit.
	window_heat = COLOR.a > 0.01 ? 1.0 : smoothstep(0.92,1.0,rise);
	// Fully seated houses regain their colors ahead of the rest of the row.
	roof_paint = paint_by_rise ? smoothstep(0.72,1.0,rise) : 0.0;
#endif
	local_point = VERTEX;
#ifdef HANDWHEEL
	cap = NORMAL.y;
#endif
}

// Oblique projection keeps texture variation on horizontal and upright
// faces without UV seams. Select mips explicitly inside the detail branch.
global uniform sampler2D metal_grain : filter_linear_mipmap, repeat_enable;

#ifdef RESTORING
#include "res://chalk.gdshaderinc"
uniform float starting_warmth;
// A bridge's two pickups warm independently of the stonework.
instance uniform float gear_finish = -1.0;
uniform bool lamp = false;
uniform vec3 glow : source_color;
#endif

#ifdef PANEL_FEED
uniform float feed;
#endif

#ifdef FUNDING_RIM
uniform vec2 funding;
#endif

void fragment() {
#ifdef PANEL_FEED
	// The travelling head exposes the folded bay at its true dimensions.
	if (local_point.x > feed) discard;
#endif
	float finish = painted_batch ? (COLOR.a > 0.99 ? 0.79 : COLOR.a) : polish;
	vec3 base = (use_mesh_color || painted_batch) ? COLOR.rgb : pigment;
#ifdef RESTORING
	vec3 sleeping = chalk_finish(NORMAL,VIEW_MATRIX,base,starting_warmth);
#else
	float tint = saturation;
#ifdef TERRACE
	tint = max(tint,roof_paint);
#endif
#ifdef TIMING_INDEX
	// The cyan spoke remains a fixed reference during engagement.
	if (base.g > base.r + 0.25 && base.b > base.r + 0.25) tint = 1.0;
#endif
	base = mix(vec3(dot(base,vec3(0.299,0.587,0.114))),base,tint);
#endif
	// Fade unresolved tool marks before they shimmer during camera moves.
	// Measure both axes independently. Componentwise fwidth would pulse
	// each quarter turn as a spoke crosses a screen diagonal.
	vec3 dx = dFdx(local_point);
	vec3 dy = dFdy(local_point);
	float footprint = sqrt(dot(dx,dx)+dot(dy,dy));
#ifdef HANDWHEEL
	if (surface_detail) {
		vec2 tilt;
		base = engrave(base,local_point,footprint,saturation,tilt);
		if (any(notEqual(tilt,vec2(0.)))) {
			vec3 local = vec3(tilt.x,0.,tilt.y);
			NORMAL = normalize(NORMAL + mat3(VIEW_MATRIX)*MODEL_NORMAL_MATRIX*local);
		}
	}
#endif
#ifdef BENCH_PLATE
	vec2 tilt = vec2(0.);
	if (abs(local_point.y + .02) < .0005) {
		base = plate_finish(base,local_point.xz,footprint,surface_detail,finish,tilt);
	} else if (surface_detail && abs(local_point.y - .06) < .0005) {
		tilt = socket_bevel(local_point.xz,footprint);
	}
	if (relief && any(notEqual(tilt,vec2(0.)))) {
		vec3 local = vec3(tilt.x,0.,tilt.y);
		NORMAL = normalize(NORMAL + mat3(VIEW_MATRIX)*MODEL_NORMAL_MATRIX*local);
	}
#endif
	float wear = 0.5;
	float fleck = 0.5;
	float bands = 0.0;
	if (surface_detail && footprint < 0.055) {
		vec2 uv = (local_point.xz + local_point.y*vec2(.61,-.79))/256.;
		float lod = log2(max(1.,footprint*130.));
		float brushed = textureLod(metal_grain,uv*42.,max(0.,lod-log2(130./42.))).r;
		wear = mix(brushed,0.5,smoothstep(0.012,0.055,footprint));
		if (footprint < 0.02) {
			fleck = mix(textureLod(metal_grain,uv.yx*130.,lod).r,0.5,smoothstep(0.004,0.02,footprint));
		}
		bands = sin(local_point.y*73.0+sin(local_point.z*9.0))*(1.0-smoothstep(0.018,0.05,footprint));
	}
	ALBEDO = base*(0.858 + 0.085*wear + 0.05*fleck + 0.023*bands);
	EMISSION = ALBEDO*bounce;
	vec3 reflected = mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
	vec2 uv_studio = studio_uv(reflected);
	// Bright grains expose polished metal. Keep the original finish on paint.
	float metal = smoothstep(0.30,0.78,finish);
	float rough = mix(0.59 - 0.27*finish + 0.06*wear,0.78 - 0.39*finish - 0.20*wear,metal);
	vec3 sharp = texture(studio_light,uv_studio).rgb;
	vec3 broad = texture(studio_light,uv_studio+vec2(0.0,0.5)).rgb;
	vec3 softbox = mix(sharp,broad,clamp((rough-0.25)/0.30,0.0,1.0));
	float grazing = 1.0-clamp(dot(NORMAL,VIEW),0.0,1.0);
	vec3 conductor = mix(ALBEDO,vec3(1.),0.12+0.88*grazing*grazing*grazing*grazing*grazing);
	EMISSION += softbox*conductor*metal*(0.92-0.45*rough);
	if (deck_light && abs(local_point.y-0.021)<0.0005) {
		vec3 pool = texture(lamp_light,local_point.xz/10.24+0.5).rgb;
		ALBEDO = mix(ALBEDO,vec3(.72,.43,.16),pool.b*.82)*(1.0-pool.g*.64);
		EMISSION += vec3(.37,.21,.048)*pool.r*(1.0-pool.g);
	}
#ifdef BRIDGE_TRACE
	ALBEDO = mix(ALBEDO, vec3(0.02,0.25,0.26), edge_light);
	EMISSION += vec3(0.08,0.94,0.79)*edge_light;
	float arc = return_path.x;
	float wave = smoothstep(-.52,.02,arc)*(1.-smoothstep(.06,1.2,arc))*return_path.y;
	vec3 signal_color = mix(vec3(.02,1.,.84),vec3(1.,.54,.035),return_path.z);
	ALBEDO = mix(ALBEDO,.24*signal_color,wave);
	EMISSION += wave*(1.85*signal_color+vec3(.40)*wave*wave);
#endif
#ifdef FUNDING_RIM
	// Sweep clockwise from the back of the ring. The line is continuous,
	// while each raised mark lights only when the sweep reaches it.
	float phase = fract(atan(local_point.x, -local_point.z) / 6.2831853 + 1.);
	float step_width = min(.004, footprint * .12);
	float mask = 1. - smoothstep(funding.x-step_width, funding.x+step_width+.00001, phase);
	vec3 gold = vec3(1., .49, .055);
	vec3 charge = mix(gold, vec3(.04, .93, .91), funding.y);
	float head = 1. - smoothstep(.002, .011, abs(phase-funding.x));
	vec3 enamel = mix(vec3(.008,.048,.080),charge,mask);
	ALBEDO = mix(ALBEDO,enamel,.82);
	EMISSION = .13*EMISSION + enamel*.69 + head*vec3(1., .93, .58);
#endif
	ROUGHNESS = rough;
	SPECULAR = 0.12 + finish*0.31;
	METALLIC = finish*(0.57+0.21*metal);
#ifdef TERRACE
	// The two lowest polish tags identify window and spire glass.
	if (COLOR.a < 0.02) {
		vec3 light_color = COLOR.b > COLOR.r ? vec3(0.13,0.84,1.24) : vec3(1.3,0.79,0.24);
		ROUGHNESS = 0.36;
		ALBEDO = vec3(0.04,0.095,0.14);
		EMISSION = vec3(0.028,0.066,0.10) + 0.16*softbox + window_heat*light_color;
		METALLIC = 0.0;
	}
#endif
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
	float contact = gear_finish < 0.0 ? saturation : gear_finish;
	float lit = contact;
	float chalk = 1.0-lit;
	if (OUTPUT_IS_SRGB) {
		lit = pow(lit,1.0/2.2);
		chalk = pow(chalk,1.0/2.2);
	}
	ALBEDO *= lit;
	EMISSION = EMISSION*lit + sleeping*chalk;
	SPECULAR *= contact;
	METALLIC *= contact;
#endif
}
