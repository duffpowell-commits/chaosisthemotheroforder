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
