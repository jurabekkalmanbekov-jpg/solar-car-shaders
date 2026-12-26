shader_type spatial;
render_mode cull_disabled;
// Honeycomb grille on a flat surface. The pattern follows local axes, so no UVs are needed.
// Cells blend into an even tone once they are smaller than a pixel.

uniform vec4 frame_color : source_color = vec4(0.45, 0.48, 0.52, 1.0);
uniform vec4 hole_color : source_color = vec4(0.02, 0.025, 0.03, 1.0);
uniform float cells_per_meter : hint_range(5.0, 300.0) = 46.0;
uniform float frame_width : hint_range(0.02, 0.9) = 0.2;
uniform float metallic : hint_range(0.0, 1.0) = 0.42;
uniform float roughness : hint_range(0.0, 1.0) = 0.43;

varying vec3 local;
varying vec3 local_normal;

void vertex() {
	local = VERTEX;
	local_normal = NORMAL;
}

void fragment() {
	// Project along the axis the surface faces most.
	vec3 facing = abs(local_normal);
	vec2 p = local.xy;
	if (facing.x > facing.y && facing.x > facing.z) {
		p = local.zy;
	} else if (facing.y > facing.z) {
		p = local.xz;
	}
	p *= cells_per_meter;

	// Nearest center in two interleaved lattices.
	vec2 pitch = vec2(1.0, 1.7320508);
	vec2 a = mod(p, pitch) - pitch * 0.5;
	vec2 b = mod(p + pitch * 0.5, pitch) - pitch * 0.5;
	vec2 cell = dot(a, a) < dot(b, b) ? a : b;
	vec2 q = abs(cell);
	float hex = max(q.x, dot(q, vec2(0.5, 0.8660254)));

	float footprint = max(length(dFdx(p)), length(dFdy(p)));
	float resolve = 1.0 - smoothstep(0.6, 1.85, footprint);
	float start = 0.5 * (1.0 - frame_width);
	float blur = clamp(footprint * 0.5, 0.015, 0.34);
	float coverage = 1.0 - (1.0 - frame_width) * (1.0 - frame_width);
	float frame = mix(coverage, smoothstep(start - blur, start + blur, hex), resolve);
	// The upper edge of each hole catches more light.
	float bevel = mix(0.75, 0.55 + 0.9 * clamp(-cell.y * 2.0, 0.0, 1.0), resolve);

	ALBEDO = mix(hole_color.rgb, frame_color.rgb * bevel, frame);
	METALLIC = metallic * frame;
	ROUGHNESS = mix(0.9, roughness, frame);
	SPECULAR = mix(0.05, 0.4, frame);
	AO = mix(0.25, 1.0, frame);
	AO_LIGHT_AFFECT = 1.0;
}
