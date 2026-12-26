shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Car paint: a metallic base with tilted flakes under a smooth clear coat.
// Patterns use the mesh's local position in meters, so no UVs are needed.

group_uniforms base;
uniform vec4 base_color : source_color = vec4(0.65, 0.02, 0.01, 1.0);
uniform float metallic : hint_range(0.0, 1.0) = 0.45;
uniform float roughness : hint_range(0.0, 1.0) = 0.27;

group_uniforms flakes;
uniform float flake_amount : hint_range(0.0, 1.0) = 1.0;
uniform float flakes_per_meter : hint_range(50.0, 2000.0) = 540.0;

group_uniforms color_shift;
/** Color seen at grazing angles. */
uniform vec4 shift_color : source_color = vec4(0.05, 0.6, 0.9, 1.0);
uniform float shift_amount : hint_range(0.0, 1.0) = 0.0;

group_uniforms clear_coat;
uniform float clear_coat : hint_range(0.0, 1.0) = 1.0;
uniform float clear_coat_roughness : hint_range(0.0, 1.0) = 0.03;

group_uniforms stripes;
/** Two stripes that run along Z, mirrored across the local X axis. */
uniform float stripe_amount : hint_range(0.0, 1.0) = 0.0;
uniform vec4 stripe_color : source_color = vec4(0.9, 0.9, 0.92, 1.0);
uniform float stripe_offset : hint_range(0.0, 2.0) = 0.16;
uniform float stripe_width : hint_range(0.0, 1.0) = 0.23;

group_uniforms rain;
uniform float rain_beads : hint_range(0.0, 1.0) = 0.0;

varying vec3 local;

void vertex() {
	local = VERTEX;
}

float hash(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.yzx + 31.32);
	return fract((p.x + p.y) * p.z);
}

void fragment() {
	vec3 n = normalize(NORMAL);
	float facing = clamp(dot(n, VIEW), 0.0, 1.0);
	float footprint = length(fwidth(local));

	vec3 color = mix(base_color.rgb, shift_color.rgb, shift_amount * smoothstep(0.1, 0.8, 1.0 - facing));
	float edge = max(fwidth(local.x), 0.0005);
	float stripe = abs(abs(local.x) - stripe_offset) - stripe_width * 0.5;
	color = mix(color, stripe_color.rgb, stripe_amount * (1.0 - smoothstep(-edge, edge, stripe)));

	// Flakes fade out once they are smaller than a pixel.
	vec3 cell = floor(local * flakes_per_meter);
	float near = 1.0 - smoothstep(0.3, 1.2, footprint * flakes_per_meter);
	float sparkle = hash(cell);
	float flake = pow(sparkle, 9.0) * near * flake_amount;
	ALBEDO = color * (mix(1.0, 0.62 + 0.38 * facing, flake_amount) + 0.5 * flake);

	vec3 tilt = vec3(hash(cell + 3.0), hash(cell + 11.0), hash(cell + 23.0)) - 0.5;
	tilt = mat3(VIEW_MATRIX) * mat3(MODEL_MATRIX) * tilt;
	NORMAL = normalize(n + tilt * 0.11 * near * flake_amount * step(0.35, sparkle));

	METALLIC = metallic;
	ROUGHNESS = roughness;
	SPECULAR = 0.6;
	CLEARCOAT = clear_coat;
	CLEARCOAT_ROUGHNESS = clear_coat_roughness;

	if (rain_beads > 0.0) {
		vec3 drop_cell = floor(local * 92.0);
		vec3 shift = vec3(hash(drop_cell + 5.0), hash(drop_cell + 17.0), hash(drop_cell + 29.0)) - 0.5;
		float r = length(fract(local * 92.0) - 0.5 - shift * 0.5) * (1.1 + shift.x);
		float drop_near = 1.0 - smoothstep(0.25, 1.1, footprint * 92.0);
		float bead = smoothstep(1.0 - 0.2 * rain_beads, 1.12 - 0.2 * rain_beads, hash(drop_cell));
		bead *= (1.0 - smoothstep(0.14, 0.25, r)) * drop_near;
		ALBEDO = mix(ALBEDO, ALBEDO * 0.6 + vec3(0.12, 0.14, 0.17), bead);
		ROUGHNESS = mix(ROUGHNESS, 0.06, bead);
	}
}
