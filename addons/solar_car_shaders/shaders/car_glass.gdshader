shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;
// Tinted car glass that turns more reflective and opaque at grazing angles.

uniform vec4 tint : source_color = vec4(0.09, 0.14, 0.18, 1.0);
/** Opacity when looking straight through the glass. */
uniform float opacity : hint_range(0.0, 1.0) = 0.44;
uniform float roughness : hint_range(0.0, 1.0) = 0.056;

group_uniforms rain;
uniform float rain_beads : hint_range(0.0, 1.0) = 0.0;
uniform float beads_per_meter : hint_range(10.0, 300.0) = 72.0;

group_uniforms heater;
/** Heater wires of a rear window. Needs UVs that cover the glass from 0 to 1. */
uniform bool heater_wires = false;
uniform float heater_wire_count : hint_range(1.0, 40.0, 1.0) = 12.0;

varying vec3 local;
varying vec3 local_normal;

void vertex() {
	local = VERTEX;
	local_normal = NORMAL;
}

vec2 hash(vec2 v) {
	vec3 h = fract(v.xyx * vec3(0.1031, 0.1030, 0.0973));
	h += dot(h, h.yzx + 33.33);
	return fract((h.xx + h.yz) * h.zy);
}

void fragment() {
	vec3 n = normalize(NORMAL);
	float edge = pow(1.0 - clamp(abs(dot(n, VIEW)), 0.0, 1.0), 3.0);

	float bead = 0.0;
	if (rain_beads > 0.0) {
		// Side windows use Z and Y, the others X and the slope of the glass.
		vec2 uv = vec2(local.x, local.z - 0.81 * local.y);
		if (abs(local_normal.x) > 0.6) {
			uv = local.zy;
		}
		uv *= beads_per_meter;
		vec2 random = hash(floor(uv));
		vec2 q = fract(uv) - 0.32 - 0.36 * random;
		float size = 0.21 * random.x;
		float near = 1.0 - smoothstep(0.49, 1.3, length(fwidth(uv)));
		bead = (1.0 - smoothstep(size * 0.6, size + 0.055, length(q))) * random.y * near * rain_beads;
		n = normalize(n + vec3(q, 0.0) * bead * 2.0);
	}

	float wire = 0.0;
	if (heater_wires) {
		float width = fwidth(UV.y * heater_wire_count);
		float line = abs(fract(UV.y * heater_wire_count) - 0.5);
		wire = (1.0 - smoothstep(0.02, 0.022 + width, line)) * (1.0 - smoothstep(0.1, 0.5, width));
		wire *= smoothstep(0.04, 0.08, UV.x) * (1.0 - smoothstep(0.92, 0.96, UV.x));
	}

	NORMAL = n;
	ALBEDO = tint.rgb + 0.014 * edge + vec3(0.10, 0.12, 0.15) * bead + vec3(0.12, 0.08, 0.05) * wire;
	ROUGHNESS = roughness;
	METALLIC = 0.0;
	SPECULAR = 0.66;
	CLEARCOAT = 1.0;
	CLEARCOAT_ROUGHNESS = 0.04;
	ALPHA = clamp(opacity + 0.44 * edge + 0.3 * bead + 0.35 * wire, opacity, 0.965);
}
