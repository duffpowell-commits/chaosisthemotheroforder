shader_type spatial;
render_mode unshaded, blend_mix, cull_back, depth_draw_never, depth_test_inverted, shadows_disabled;
#include "res://shaders/painted/paint.gdshaderinc"
// Someone behind a container or a crate, as a flat shape in their side's colour. Only drawn where something stands in
// front of them. Moved 0.7 m toward the camera along the line of sight, so their own arm in front of them doesn't count.
uniform vec3 side = vec3(0.42, 0.68, 1.0);
void vertex() {
	vec3 v = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	POSITION = PROJECTION_MATRIX * vec4(v * (1.0 - 0.7 / length(v)), 1.0);
}
void fragment() {
	ALBEDO = paint(side * side);
	ALPHA = 0.55;
}
