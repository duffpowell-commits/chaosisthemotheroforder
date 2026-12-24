shader_type canvas_item;
// A photograph as a cheap press prints it: one ink, dots at 45 degrees.
uniform vec4 ink : source_color = vec4(0.1, 0.1, 0.09, 1.0);
uniform vec4 paper : source_color = vec4(0.9, 0.87, 0.8, 1.0);
uniform float cells = 120.0;
void fragment() {
	vec3 c = texture(TEXTURE, UV).rgb;
	float l = clamp(pow(dot(c, vec3(0.3, 0.59, 0.11)), 0.62) * 1.25, 0.0, 1.0);
	vec2 p = UV * vec2(cells, cells * 0.5625);
	p = mat2(vec2(0.7071, 0.7071), vec2(-0.7071, 0.7071)) * p;
	float d = length(fract(p) - 0.5) * 1.42;
	float on = smoothstep(-0.12, 0.12, sqrt(1.0 - l) - d);
	COLOR = mix(paper, ink, on);
}
