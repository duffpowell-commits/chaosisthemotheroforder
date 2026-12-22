// The paint is mixed by eye, in screen colours. The browser build's renderer takes them as they are; the Android one
// (Mobile) thinks in linear light, so there the last line has to say what the numbers mean. Without it the same yard
// comes out washed-out grey on a phone (found Dec 22, 2026). Textures are read without source_color for the same reason.
vec3 paint(vec3 c) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	return c;
#else
	c = max(c, vec3(0.0));
	return mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045)));
#endif
}
// A thin wash over the night: blending in linear light shows it far stronger, so there it is thinned to match.
float wash(float a) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	return a;
#else
	return a < 0.5 ? pow(a, 1.45) : a;
#endif
}
// Light added on top. Adding in linear light looks weaker over a lit floor, so it is pushed a little there.
vec3 beam(vec3 c) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	return c;
#else
	return paint(c) * 1.9;
#endif
}
