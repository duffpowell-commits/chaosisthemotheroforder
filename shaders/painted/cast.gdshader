shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
#include "res://shaders/painted/paint.gdshaderinc"
// A person's solid painted shadow: the same body, laid flat on the ground away from the lamp that lights them most.
uniform vec3 dir = vec3(0.4, 0.8, 0.4);   // toward the lamp
uniform float ground = 0.0;
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float h = max(w.y - ground, 0.0);
	w -= dir / max(dir.y, 0.42) * h;
	w.y = ground + 0.012;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(w, 1.0);
}
void fragment() { ALBEDO = paint(vec3(0.0050, 0.0065, 0.0110)); }
