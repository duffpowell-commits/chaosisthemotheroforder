shader_type canvas_item;
// A district you took by force: the same guards, fences and banners as before, printed in your red instead of their slate.
void fragment() {
	vec3 c = texture(TEXTURE, UV).rgb;
	float hi = max(c.r, max(c.g, c.b));
	float lo = min(c.r, min(c.g, c.b));
	// Slate: blue leads, green next, not too bright and not grey.
	float s = smoothstep(0.10, 0.22, (hi - lo) / max(hi, 0.02)) * step(c.r, c.g) * step(c.g, c.b) * smoothstep(0.70, 0.58, hi);
	COLOR = vec4(mix(c, vec3(0.784, 0.149, 0.110) * clamp(hi * 1.7, 0.15, 1.0), s), 1.0);
}
