shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;
#include "res://shaders/painted/paint.gdshaderinc"
// The painted look: everything that stands in the yard. Matte, no outlines, no engine lights. Lamp light and shade were
// baked into the vertices by tools/painted/yard.py, one number per group of lamps, so the game can still turn them off.
uniform sampler2D brush : repeat_enable, filter_linear_mipmap;
uniform vec3 ambient = vec3(0.30, 0.36, 0.47);
uniform vec3 moon_col = vec3(0.36, 0.47, 0.70);
uniform vec3 warm = vec3(1.45, 0.86, 0.42);
uniform vec3 cold = vec3(0.92, 1.12, 1.38);
uniform vec2 on = vec2(1.0);       // south lamp, north lamps (Lights out)
uniform vec4 flash = vec4(0.0);    // a shot: where, how bright
varying vec3 wp;
varying vec3 wn;
varying vec4 bake;                 // ambient shade, worn edge, grime, moon
varying vec3 lamps;
vec3 lin(vec3 c) { return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c)); }
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	bake = CUSTOM0;
	lamps = vec3(UV, UV2.x);
}
void fragment() {
	vec3 a = abs(wn);
	vec2 p = a.y > max(a.x, a.z) ? wp.xz : (a.x > a.z ? wp.zy : wp.xy);
	vec3 b1 = texture(brush, p * 0.16).rgb;
	vec3 b2 = texture(brush, p * 0.55).rgb;
	vec3 base = lin(COLOR.rgb) * mix(0.74, 1.28, b1.r) * mix(0.88, 1.12, b2.g);
	base = mix(vec3(dot(base, vec3(0.3, 0.59, 0.11))), base, 0.80);
	base = mix(base, base * vec3(0.75, 0.95, 1.18), smoothstep(0.55, 0.9, b1.b) * 0.6);
	base = mix(base, base * vec3(1.2, 0.97, 0.78), smoothstep(0.5, 0.12, b1.b) * 0.6);
	float dirt = (1.0 - smoothstep(0.0, 0.75, wp.y)) * smoothstep(0.25, 0.7, b2.r + 0.25 * (1.0 - wp.y));
	base = mix(base, vec3(0.035, 0.027, 0.022), dirt * 0.72 * bake.b);
	base = mix(base, min(base * 2.0 + vec3(0.03, 0.028, 0.024), vec3(0.8)), bake.g * smoothstep(0.32, 0.62, b2.g) * 0.8);
	float ao = bake.r * bake.r * 0.5 + bake.r * 0.5;
	// Light lands in strokes: push each lamp's edge about with the brush, then a short painted ramp.
	vec3 l = max(lamps + (b2.r - 0.5) * 0.28 * step(0.02, lamps), 0.0);
	vec3 light = ambient * mix(vec3(0.20, 0.21, 0.30), vec3(1.0), ao) + moon_col * bake.a * mix(0.8, 1.2, b2.g)
		+ vec3(0.20, 0.19, 0.20) * max(dot(wn, normalize(vec3(-0.25, 0.35, 0.90))), 0.0) * ao
		+ warm * (l.x * on.x + l.y * on.y) + cold * l.z * on.y;
	light += vec3(0.10, 0.12, 0.17) * max(wn.x, 0.0) * ao;   // the west wall gets a little of the sky, or it is one black shape
	if (flash.w > 0.0) {
		vec3 d = flash.xyz - wp;
		light += vec3(1.6, 1.1, 0.6) * flash.w * max(dot(normalize(d), wn), 0.0) * max(1.0 - dot(d, d) / 25.0, 0.0);
	}
	float glow = COLOR.a;
	ALBEDO = paint(base * light * step(glow, 0.01) + lin(COLOR.rgb) * mix(0.75, 1.15, b2.g) * glow * 2.4 * mix(0.05, 1.0, wp.z > -2.0 ? on.x : on.y));
}
