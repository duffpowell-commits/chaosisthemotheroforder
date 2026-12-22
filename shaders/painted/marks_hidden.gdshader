shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled;
// The same chalk, faint, where something stands in front of it: a tile behind a container is still a tile.
uniform sampler2D brush : repeat_enable, filter_linear_mipmap;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float w = texture(brush, wp.xz * 0.9).g;
	ALBEDO = COLOR.rgb * COLOR.rgb;
	ALPHA = 0.20 * COLOR.a * mix(1.0, smoothstep(0.15, 0.42, w), step(0.5, COLOR.a) * 0.75);
}
