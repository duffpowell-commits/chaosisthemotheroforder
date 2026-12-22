shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
#include "res://shaders/painted/paint.gdshaderinc"
// The painted cast. The lamps that reach this person, and from where, come from the baked probes (scripts/painted/painted_yard.gd),
// so a face turns toward its light and nobody costs a shadow map. Highlights are held down: a face never goes white.
uniform sampler2D tex : filter_linear_mipmap;
uniform sampler2D nrm : hint_normal, filter_linear_mipmap;
uniform sampler2D brush : repeat_enable, filter_linear_mipmap;
uniform bool use_nrm = false;
uniform vec3 tint = vec3(1.0);
uniform float desat = 0.0;
uniform float edge = 0.55;           // the sky on their shoulders; a guard gets a hard cold edge so he never sinks into the night
uniform vec3 ambient = vec3(0.235, 0.285, 0.375);
uniform vec3 moon_col = vec3(0.32, 0.42, 0.63);
uniform vec3 warm = vec3(1.45, 0.86, 0.42);
uniform vec3 cold = vec3(0.92, 1.12, 1.38);
uniform vec3 dir_ws = vec3(0.0, 1.0, 0.0);
uniform vec3 dir_wn = vec3(0.0, 1.0, 0.0);
uniform vec3 dir_c = vec3(0.0, 1.0, 0.0);
uniform vec4 reach = vec4(0.0);    // south lamp, north lamps, cold lamp, moon (0..1 each, what gets past the cover)
uniform vec4 flash = vec4(0.0);
varying vec3 wp;
const vec3 MOON = vec3(0.45, 0.78, 0.43);
const vec3 FILL = vec3(-0.55, 0.45, 0.70);   // the hand light: from the camera's left, so whoever faces us has a face
float ramp(vec3 n, vec3 d) { float x = smoothstep(-0.08, 0.46, dot(n, d)); return mix(x, floor(x * 3.0 + 0.5) / 3.0, 0.3); }
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec3 n = NORMAL;
	if (use_nrm) {
		vec3 m = texture(nrm, UV).rgb * 2.0 - 1.0;
		n = normalize(TANGENT * m.x * 0.7 + BINORMAL * m.y * 0.7 + NORMAL * max(m.z, 0.3));
	}
	if (!FRONT_FACING) { n = -n; }
	n = normalize((INV_VIEW_MATRIX * vec4(n, 0.0)).xyz);
	vec3 base = texture(tex, UV).rgb * tint;
	base = mix(base, vec3(dot(base, vec3(0.3, 0.59, 0.11))), desat) * mix(0.9, 1.1, texture(brush, UV * 5.0).g);
	vec3 light = warm * (reach.x * ramp(n, dir_ws) + reach.y * ramp(n, dir_wn)) + cold * reach.z * ramp(n, dir_c)
		+ moon_col * reach.w * ramp(n, MOON) * 1.3 + vec3(0.62, 0.50, 0.40) * ramp(n, normalize(FILL)) * 0.95;
	light = light / (1.0 + 0.62 * max(light.r, max(light.g, light.b)));
	light += ambient * mix(0.55, 1.25, n.y * 0.5 + 0.5) * 1.25;
	vec3 v = normalize(CAMERA_POSITION_WORLD - wp);
	light += vec3(0.30, 0.42, 0.62) * pow(1.0 - max(dot(n, v), 0.0), 3.0) * max(n.y + 0.45, 0.0) * edge;   // sky on the shoulders
	if (flash.w > 0.0) { vec3 d = flash.xyz - wp; light += vec3(1.6, 1.1, 0.6) * flash.w * max(dot(normalize(d), n), 0.0) * max(1.0 - dot(d, d) / 25.0, 0.0); }
	ALBEDO = paint(base * light);
}
