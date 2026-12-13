shader_type canvas_item;
render_mode unshaded;
uniform float closure;

// A winding bezel closes over the old kingdom. The dial stays opaque
// through the actual reset, including the change of camera and daylight.
void fragment() {
	vec2 p = (UV-0.5)*vec2(1280.0,800.0);
	float r = length(p);
	float a = atan(p.y,p.x+0.0001)+closure*PI/3.0;
	float radius = 790.0*(1.0-closure);
	float d = r-radius;
	float aa = max(0.25,fwidth(r)*0.5);
	vec3 navy = vec3(0.025,0.067,0.12);
	vec3 gold = vec3(1.0,0.77,0.37);
	float sweep = a+0.0008*d;
	float blade = fract(sweep*12.0/TAU);
	vec3 paint = navy+vec3(0.04,0.11,0.15)*blade*exp(-max(d,0.0)/220.0);
	float mark = abs(fract(a*60.0/TAU+0.5)-0.5);
	float major = step(abs(fract(a*12.0/TAU+0.5)-0.5),0.09);
	float ticks = 1.0-smoothstep(0.0,0.08+major*0.04,mark);
	ticks *= smoothstep(8.0,9.0,d)*(1.0-smoothstep(15.0+major*12.0,16.0+major*12.0,d));
	float trim = 1.0-smoothstep(1.0,2.0,abs(d-4.0));
	trim += 1.0-smoothstep(0.3,1.2,abs(d-32.0));
	paint = mix(paint,gold,max(trim,ticks)*smoothstep(0.0,36.0,radius));
	float seal = 1.0-smoothstep(0.0,70.0,radius);
	float tooth = smoothstep(-0.2,0.2,cos(12.0*a));
	float gear = smoothstep(13.0,14.0,r)*(1.0-smoothstep(27.0+tooth*6.0,28.0+tooth*6.0,r));
	paint = mix(paint,gold,seal*gear);
	COLOR = vec4(paint,mix(smoothstep(-aa,aa,d),1.0,seal));
}
