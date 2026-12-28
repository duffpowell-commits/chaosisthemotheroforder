shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;
#include "res://shaders/painted/paint.gdshaderinc"
// The painted yard's ground: gravel, sleepers' beds, puddles. Its lamp light is a baked picture, so shadows have clean edges.
uniform sampler2D brush : repeat_enable, filter_linear_mipmap;
uniform sampler2D lamps_tex : filter_linear, repeat_disable;   // square roots of: south lamp, north lamps, cold lamp
uniform sampler2D shade_tex : filter_linear, repeat_disable;   // square root of the moon, then how open the ground is
uniform vec4 patch_rect = vec4(-9.0, -24.0, 20.0, 32.0);
uniform vec3 ambient = vec3(0.30, 0.36, 0.47);
uniform vec3 moon_col = vec3(0.36, 0.47, 0.70);
uniform vec3 warm = vec3(1.45, 0.86, 0.42);
uniform vec3 cold = vec3(0.92, 1.12, 1.38);
uniform vec2 on = vec2(1.0);
uniform vec4 flash = vec4(0.0);
uniform float paving = 0.0;        // 0 gravel and two tracks, 1 cobbles, 2 a paved road through setts
uniform vec3 stone_a = vec3(0.11);
uniform vec3 stone_b = vec3(0.08);
uniform vec2 canal = vec2(0.0);     // water between these two z's, right across (0,0 none)
varying vec3 wp;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
// Rows of stones laid like bricks, their edges pushed about by the brush: x how dark the joint is, y this stone's own shade.
vec2 stones(vec2 p, vec2 size, vec2 wob) {
	p = p / size + wob;
	p.x += 0.5 * mod(floor(p.y), 2.0);
	vec2 c = floor(p);
	vec2 f = abs(fract(p) - 0.5);
	float e = max(f.x + 0.02 / size.x, f.y + 0.02 / size.y);
	return vec2(smoothstep(0.40, 0.50, e), hash(c));
}
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
vec3 shine(vec3 lamp, vec3 cam, vec3 col, float s) {   // a lamp seen in a puddle
	vec3 v = normalize(cam - wp);
	vec3 h = normalize(normalize(lamp - wp) + v);
	return col * pow(max(h.y, 0.0), s);
}
void fragment() {
	vec3 b1 = texture(brush, wp.xz * 0.16).rgb;
	vec3 b2 = texture(brush, wp.xz * 0.55).rgb;
	float big = texture(brush, wp.xz * 0.045).b;
	float t = max(1.0 - smoothstep(0.95, 1.08, abs(wp.x + 3.0)), 1.0 - smoothstep(0.95, 1.08, abs(wp.x - 4.0)));
	vec3 base = mix(vec3(0.098, 0.100, 0.103), vec3(0.105, 0.083, 0.066), t * smoothstep(0.3, 0.6, b2.r));
	if (paving > 0.5) {
		vec2 wob = (b2.rg - 0.5) * 0.16;
		vec2 st = stones(wp.xz, paving < 1.5 ? vec2(0.42, 0.30) : vec2(0.30, 0.22), wob);
		float road = paving < 1.5 ? 0.0 : 1.0 - smoothstep(1.17, 1.21, abs(wp.x + 0.5));
		t = 0.0;
		base = mix(stone_b, stone_a, st.y) * mix(1.0, 0.42, st.x);
		base = mix(base, vec3(0.072, 0.072, 0.080), road);
	}
	base *= mix(0.70, 1.36, b1.r) * mix(0.86, 1.14, b2.g);
	float wet = smoothstep(0.60, 0.66, big + 0.10 * (b2.r - 0.5)) * (1.0 - 0.6 * t);
	base = mix(base, base * 0.36 + vec3(0.004, 0.007, 0.012), wet);
	vec2 uv = (wp.xz - patch_rect.xy) / patch_rect.zw + (b2.rg - 0.5) * 0.006;   // brushy shadow edges
	vec3 l = texture(lamps_tex, uv).rgb;
	vec2 s = texture(shade_tex, uv).rg;
	l = l * l * 1.6;
	float inside = step(0.0, uv.x) * step(uv.x, 1.0) * step(0.0, uv.y) * step(uv.y, 1.0);
	l *= inside;
	float ao = mix(1.0, s.g, inside);
	vec3 light = ambient * mix(vec3(0.16, 0.17, 0.26), vec3(1.0), ao * ao * 0.5 + ao * 0.5) + moon_col * s.r * s.r * 1.6 * inside
		+ warm * (l.x * on.x + l.y * on.y) + cold * l.z * on.y;
	if (flash.w > 0.0) { vec3 d = flash.xyz - wp; light += vec3(1.6, 1.1, 0.6) * flash.w * normalize(d).y * max(1.0 - dot(d, d) / 25.0, 0.0); }
	vec3 c = base * light;
	c += wet * (shine(vec3(-5.2, 4.55, 1.2), CAMERA_POSITION_WORLD, warm, 260.0) * on.x + shine(vec3(-5.2, 4.55, -6.6), CAMERA_POSITION_WORLD, warm, 260.0) * on.y
		+ shine(vec3(5.4, 5.1, -4.4), CAMERA_POSITION_WORLD, cold, 260.0) * on.y) * 0.35;
	if (canal.x != canal.y && wp.z > canal.x && wp.z < canal.y) {
		// The far bank's wall down to the water, then the water: long dark strokes, and every lamp drawn out into a trembling streak.
		float wall = 1.0 - smoothstep(0.46, 0.50, wp.z - canal.x);
		vec2 st = stones(vec2(wp.x, (wp.z - canal.x) * 0.9), vec2(0.62, 0.17), (b2.rg - 0.5) * 0.12);
		vec3 brick = vec3(0.060, 0.052, 0.046) * mix(0.7, 1.3, st.y) * mix(1.0, 0.45, st.x) * mix(1.0, 0.35, smoothstep(0.1, 0.5, wp.z - canal.x));
		float r1 = texture(brush, vec2(wp.x * 0.10 + TIME * 0.006, wp.z * 0.70)).r;
		float r2 = texture(brush, vec2(wp.x * 0.23 - TIME * 0.009, wp.z * 1.60)).g;
		vec3 water = mix(vec3(0.006, 0.014, 0.022), vec3(0.030, 0.052, 0.064), smoothstep(0.42, 0.72, r1 * 0.6 + r2 * 0.4));
		vec3 glint = vec3(0.0);
		float wob = (r1 - 0.5) * 1.1 + (r2 - 0.5) * 0.7;
		glint += warm * on.x * exp(-pow((wp.x + 5.0 + wob) / 0.42, 2.0)) * 0.55;
		glint += warm * on.y * exp(-pow((wp.x + 1.9 + wob) / 0.50, 2.0)) * 0.42;
		glint += warm * on.y * exp(-pow((wp.x - 5.1 + wob) / 0.36, 2.0)) * 0.50;
		glint += cold * on.y * exp(-pow((wp.x - 6.4 + wob) / 0.45, 2.0)) * 0.55;
		glint *= smoothstep(0.40, 0.62, r2) * 0.62 + 0.10;
		c = mix(water * (light * 0.55 + 0.45) + glint * 0.34, brick * light * 1.3, wall);
	}
	ALBEDO = paint(c);
}
