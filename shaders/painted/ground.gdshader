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
uniform float paving = 0.0;        // 0 gravel and two tracks, 1 cobbles, 2 a paved road through setts, 3 polished tiles a metre square, 4 big concrete slabs
uniform vec3 stone_a = vec3(0.11);
uniform vec3 stone_b = vec3(0.08);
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
	float polish = 0.0;
	if (paving > 2.5) {
		bool tiles = paving < 3.5;
		vec2 p = (wp.xz + vec2(0.0, 0.5) + (b2.rg - 0.5) * 0.05) / (tiles ? 1.0 : 2.0);   // the joints run where one move ends and the next begins
		vec2 f = abs(fract(p) - 0.5);
		float shade = tiles ? mod(floor(p.x) + floor(p.y), 2.0) : hash(floor(p));
		base = mix(stone_b, stone_a, shade) * mix(1.0, 0.45, smoothstep(tiles ? 0.482 : 0.488, 0.497, max(f.x, f.y)));
		polish = tiles ? 1.0 : 0.0;
	}
	base *= mix(vec3(mix(0.70, 1.36, b1.r) * mix(0.86, 1.14, b2.g)), vec3(mix(0.86, 1.16, b1.r)), polish);
	float wet = smoothstep(0.60, 0.66, big + 0.10 * (b2.r - 0.5)) * (1.0 - 0.6 * t) * (1.0 - polish);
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
	ALBEDO = paint(c);
}
