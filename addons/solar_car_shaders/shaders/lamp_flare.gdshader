shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
// Glare around a lamp, visible only from inside its beam.
// Use on a 2 x 2 m QuadMesh at the lamp. The beam points along the node's -Z axis.
// The quad always turns to the camera, so give the node an extra cull margin.

uniform vec3 light_color : source_color = vec3(0.93, 0.97, 1.0);
uniform float strength : hint_range(0.0, 5.0) = 1.0;
uniform float size : hint_range(0.1, 5.0) = 1.0;
/** Higher values make the glare visible in a narrower beam. */
uniform float focus : hint_range(1.0, 64.0) = 22.0;

varying float glare;

void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	vec3 to_camera = CAMERA_POSITION_WORLD - at;
	float dist = max(length(to_camera), 0.001);
	to_camera /= dist;
	float aligned = max(dot(to_camera, normalize(-MODEL_MATRIX[2].xyz)), 0.0);
	glare = strength * (pow(aligned, focus) + 0.10 * pow(aligned, 4.0)) * smoothstep(1.2, 3.5, dist);
	float extent = size * (0.34 + 0.020 * dist) * (0.55 + 0.45 * pow(aligned, 8.0));
	// Pull the quad towards the camera so the car body doesn't cut into it.
	vec3 view = (VIEW_MATRIX * vec4(at + to_camera * min(0.3, dist * 0.2), 1.0)).xyz;
	POSITION = PROJECTION_MATRIX * vec4(view + vec3(VERTEX.xy * extent, 0.0), 1.0);
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float r = length(q);
	float core = 1.7 * exp(-r * r * 70.0);
	float veil = 0.10 * exp(-r * 5.2);
	float streak = 0.10 * exp(-abs(q.y) * 46.0) * exp(-abs(q.x) * 3.4);
	ALBEDO = light_color * (core + veil + streak) * glare * smoothstep(1.0, 0.55, r);
}
