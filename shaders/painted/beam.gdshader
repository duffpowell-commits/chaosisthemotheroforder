shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
#include "res://shaders/painted/paint.gdshaderinc"
// A guard's torch on the ground: cold light, strongest where he looks, with a brushed edge. Built by painted_yard.gd beam().
uniform sampler2D brush : repeat_enable, filter_linear_mipmap;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec3 b = texture(brush, wp.xz * 0.55).rgb;
	float a = COLOR.a * mix(0.72, 1.25, b.g);
	a = mix(a, floor(a * 4.0 + 0.5 + (b.r - 0.5) * 0.8) / 4.0, 0.45);   // it lands in a few strokes, not a smooth ramp
	ALBEDO = beam(COLOR.rgb * max(a, 0.0));
}
