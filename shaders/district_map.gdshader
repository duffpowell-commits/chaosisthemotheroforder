shader_type canvas_item;
// The city map: four pictures of the same city. TEXTURE has every district open (cream), `theirs` has them all held
// (slate), `free` has them all ours (red), and `ids` says which district a pixel belongs to (its number times 20).
uniform sampler2D theirs : filter_linear;
uniform sampler2D free : filter_linear;
uniform sampler2D ids : filter_nearest;
uniform float state[16];   // per district: 0 open, 1 theirs, 2 free, 3 held by force
void fragment() {
	int d = int(texture(ids, UV).r * 255.0 / 20.0 + 0.5);
	float k = state[clamp(d, 0, 15)];
	vec3 c = texture(TEXTURE, UV).rgb;
	if (k > 1.5) {
		c = texture(free, UV).rgb;
		if (k > 2.5) {
			c = mix(c, c * vec3(0.42, 0.28, 0.28), 0.85);
		}
	} else if (k > 0.5) {
		c = texture(theirs, UV).rgb;
	}
	COLOR = vec4(c, 1.0);
}
