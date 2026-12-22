shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
#include "res://shaders/painted/paint.gdshaderinc"
// Chalk on the ground: where you can go, cover, rings under feet. It lies in the yard, so people and crates stand on it.
uniform sampler2D brush : repeat_enable, filter_linear_mipmap;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float w = texture(brush, wp.xz * 0.9).g;
	ALBEDO = paint(COLOR.rgb * COLOR.rgb);
	ALPHA = wash(COLOR.a) * mix(1.0, smoothstep(0.15, 0.42, w), step(0.5, COLOR.a) * 0.75);
}
