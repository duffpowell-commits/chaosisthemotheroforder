shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
#include "res://shaders/painted/paint.gdshaderinc"
// Chain link, drawn instead of modelled.
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = vec2(wp.z + wp.y, wp.z - wp.y) * 3.2;
	vec2 f = fwidth(p);
	vec2 d = abs(fract(p) - 0.5);
	float w = max(smoothstep(0.5 - 0.05 - f.x, 0.5, d.x), smoothstep(0.5 - 0.05 - f.y, 0.5, d.y));
	ALBEDO = paint(vec3(0.075, 0.095, 0.13));
	ALPHA = w * 0.75;
}
