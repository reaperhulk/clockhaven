shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
uniform vec4 ink : source_color;
uniform float progress = 1.0;
uniform bool guide = false;

void fragment() {
	if (UV.x > progress || (guide && fract(UV.x * 132.0) > 0.49)) {
		discard;
	}
	ALBEDO = ink.rgb;
}
