shader_type sky;
// Dusk gradient. The soft boxes appear only in reflections.

uniform vec3 zenith : source_color = vec3(0.10, 0.17, 0.32);
uniform vec3 horizon : source_color = vec3(0.86, 0.55, 0.38);
uniform vec3 ground : source_color = vec3(0.36, 0.33, 0.33);
uniform float soft_boxes = 14.0;

void sky() {
	float h = EYEDIR.y;
	vec3 color = mix(horizon, zenith, smoothstep(0.0, 0.45, h));
	color = mix(ground, color, smoothstep(-0.03, 0.01, h));
	if (AT_CUBEMAP_PASS && h > 0.05) {
		vec2 p = EYEDIR.xz / h;
		float strip = abs(abs(p.x) - 0.75);
		color += soft_boxes * (1.0 - smoothstep(0.10, 0.14, strip)) * (1.0 - smoothstep(1.6, 2.1, abs(p.y)));
	}
	COLOR = color;
}
