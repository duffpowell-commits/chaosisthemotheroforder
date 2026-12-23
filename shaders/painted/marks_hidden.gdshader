shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, depth_test_inverted, shadows_disabled;
#include "res://shaders/painted/paint.gdshaderinc"
// The same chalk, faint, where something stands in front of it: a tile behind a container is still a tile.
uniform sampler2D brush : repeat_enable, filter_linear_mipmap;
uniform float through = 0.12;
varying vec3 wp;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// Drawn only where something hides it, and somebody standing in his own ring doesn't count (1.1 m nearer, like ghost.gdshader).
	vec3 v = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	POSITION = PROJECTION_MATRIX * vec4(v * (1.0 - 1.1 / length(v)), 1.0);
}
void fragment() {
	float w = texture(brush, wp.xz * 0.9).g;
	ALBEDO = paint(COLOR.rgb * COLOR.rgb);
	ALPHA = through * wash(COLOR.a) * mix(1.0, smoothstep(0.15, 0.42, w), step(0.5, COLOR.a) * 0.75);
}
