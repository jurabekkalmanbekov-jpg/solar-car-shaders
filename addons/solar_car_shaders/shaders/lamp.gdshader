shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
// A lamp traced behind flat cover glass: chrome bowls, projector lenses or bulbs,
// a halo ring and an optional light guide. Works on a plain quad.
// All positions are in the mesh's local space, in meters.

group_uniforms layout;
/** Off: the glass faces local +Z, like QuadMesh. On: it faces -Z, like a car's nose. */
uniform bool faces_negative_z = false;
/** Repeat the lamps on the other side of the local X axis. */
uniform bool mirror_x = false;
/** Radius of the single centered lamp used while lamp_count is 0. */
uniform float radius : hint_range(0.005, 0.5) = 0.08;
/** Number of entries used from lamps. */
uniform int lamp_count : hint_range(0, 4) = 0;
/** xyz is the center of each lamp, w its radius. */
uniform vec4 lamps[4];
/** Distance from the glass to the housing. */
uniform float housing_depth : hint_range(0.01, 0.3) = 0.055;
/** Slope of glass that leans back. 0 is upright. */
uniform float lean = 0.0;

group_uniforms light;
uniform vec3 light_color : source_color = vec3(0.95, 0.975, 1.0);
/** Tint of the cover glass. Use red for tail lamps. */
uniform vec3 glass_color : source_color = vec3(1.0);
uniform float power : hint_range(0.0, 20.0) = 5.0;
/** Brightness of the halo ring and the light guide. */
uniform float running_power : hint_range(0.0, 10.0) = 1.5;
uniform float halo : hint_range(0.0, 1.0) = 0.0;

group_uniforms style;
/** On: a bare bulb in a reflector. Off: a projector lens. */
uniform bool bulb = false;
/** Prisms per meter in fluted glass. 0 is clear glass, 400 to 900 suits older cars. */
uniform float fluting : hint_range(0.0, 1500.0) = 0.0;

group_uniforms light_guide;
uniform bool light_guide = false;
/** Four points of the glowing strip. */
uniform vec3 guide_points[4];

varying vec3 local;
varying vec3 eye;

void vertex() {
	local = VERTEX;
	eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
}

float ray_point(vec3 o, vec3 d, vec3 q) {
	return length(cross(q - o, d));
}

// Closest distance from a ray to a segment.
float ray_segment(vec3 o, vec3 d, vec3 a, vec3 b) {
	vec3 u = b - a;
	vec3 w = o - a;
	float e = dot(u, u);
	float f = dot(d, u);
	float s = clamp((dot(u, w) - f * dot(d, w)) / max(e - f * f, 1e-7), 0.0, 1.0);
	return length(cross(a + u * s - o, d));
}

void fragment() {
	// Trace in a space where the glass faces -Z and the lamp is on the +X side.
	vec3 flip = vec3((mirror_x && local.x < 0.0) ? -1.0 : 1.0, 1.0, faces_negative_z ? 1.0 : -1.0);
	vec4 units[4];
	int count = lamp_count;
	for (int i = 0; i < 4; i++) {
		units[i] = vec4(lamps[i].xy, lamps[i].z * flip.z, lamps[i].w);
	}
	if (count == 0) {
		units[0] = vec4(0.0, 0.0, 0.0, radius);
		count = 1;
	}
	vec3 o = local * flip;
	vec3 d = normalize(local - eye) * flip;
	o.z -= (o.y - units[0].y) * lean;
	d = normalize(vec3(d.xy, d.z - d.y * lean));
	if (d.z < 0.02) {
		d = normalize(vec3(d.xy, 0.02));
	}
	if (fluting > 0.0) {
		// Prisms and ribs flatten out once they are smaller than a pixel.
		float flutes = 1.0 - smoothstep(0.6, 2.2, length(fwidth(local)) * fluting);
		d = normalize(d + vec3(sin(o.x * fluting) * 0.11, sin(o.y * fluting * 0.31) * 0.03, 0.0) * flutes);
	}

	// Ribbed housing.
	vec3 hit = o + d * (housing_depth / d.z);
	float ribs = 1.0 - smoothstep(0.3, 1.4, length(fwidth(local)) * 760.0);
	vec3 n = normalize(vec3(0.0, 0.38 * ribs * sin(hit.y * 760.0), -1.0));
	vec3 color = vec3(0.018, 0.019, 0.021);
	float metal = 0.2;
	float rough = 0.5;
	vec3 lit = vec3(0.0);

	for (int i = 0; i < count; i++) {
		vec3 c = units[i].xyz + vec3(0.0, 0.0, 0.008);
		float size = units[i].w;
		if (size <= 0.0) {
			continue;
		}
		vec3 aperture = o + d * max((c.z - o.z) / d.z, 0.0);
		vec2 q = aperture.xy - c.xy;
		float r = length(q);
		if (r > size * 1.09) {
			continue;
		}
		if (r > size) {
			// Dark satin bezel.
			n = normalize(vec3(q / r * 0.55, -1.0));
			color = vec3(0.05);
			metal = 0.7;
			rough = 0.24;
			continue;
		}
		// Chrome bowl.
		vec3 bowl = c - vec3(0.0, 0.0, size * 0.32);
		float bowl_radius = size * 1.05;
		vec3 w = o - bowl;
		float k = dot(w, d);
		hit = o + d * (-k + sqrt(max(k * k - dot(w, w) + bowl_radius * bowl_radius, 0.0)));
		n = normalize(bowl - hit);
		color = vec3(0.80, 0.81, 0.83);
		metal = 1.0;
		rough = bulb ? 0.2 : 0.09;
		vec3 focus = c + vec3(0.0, 0.0, size * 0.2);
		float miss = ray_point(hit, reflect(d, n), focus) / size;
		lit += light_color * power * (bulb ? 0.20 : 0.10) * exp(-miss * miss * (bulb ? 9.0 : 16.0));
		if (bulb) {
			float core = ray_point(o, d, focus) / size;
			lit += light_color * power * (1.3 * exp(-core * core * 70.0) + 0.10 * exp(-core * core * 6.0));
		} else {
			// Projector lens. Each color bends slightly differently.
			vec3 lens = c + vec3(0.0, 0.0, size * 0.16);
			float lens_radius = size * 0.63;
			w = o - lens;
			k = dot(w, d);
			float disc = k * k - dot(w, w) + lens_radius * lens_radius;
			if (disc > 0.0) {
				hit = o + d * (-k - sqrt(disc));
				n = normalize(hit - lens);
				vec3 hot;
				for (int j = 0; j < 3; j++) {
					vec3 bent = refract(d, n, 1.0 / (1.47 + 0.035 * float(j)));
					vec3 at = hit + bent * ((lens.z + lens_radius * 2.0 - hit.z) / max(bent.z, 0.05)) - lens;
					hot[j] = exp(-dot(at.xy, at.xy) / (size * size * 0.15));
				}
				float rim = smoothstep(0.0, 0.45, sqrt(disc) / lens_radius);
				lit = light_color * power * 1.5 * hot * rim;
				lit += vec3(0.05, 0.07, 0.12) * (1.0 - rim) * running_power;
				color = vec3(0.012, 0.014, 0.018);
				metal = 0.0;
				rough = 0.045;
			}
		}
		if (halo > 0.0) {
			float ring = abs(r / size - 0.93);
			lit += light_color * running_power * halo * (smoothstep(0.055, 0.02, ring) + 0.10 * exp(-ring * 13.0));
		}
	}

	if (light_guide) {
		vec3 side = vec3(1.0, 1.0, flip.z);
		float dist = 1.0;
		for (int i = 0; i < 3; i++) {
			dist = min(dist, ray_segment(o, d, guide_points[i] * side, guide_points[i + 1] * side));
		}
		float pipe = smoothstep(0.0052, 0.0030, dist);
		lit = mix(lit, light_color * running_power * (0.62 + 0.38 * smoothstep(0.003, 0.0, dist)), pipe);
		lit += light_color * running_power * 0.055 * exp(-dist * 75.0);
		metal *= 1.0 - pipe;
		rough = mix(rough, 0.4, pipe);
		color = mix(color, vec3(0.55), pipe);
	}

	ALBEDO = color * glass_color;
	METALLIC = metal;
	ROUGHNESS = rough;
	SPECULAR = 0.5;
	EMISSION = min(lit * glass_color, vec3(9.0));
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(n * flip, 0.0)).xyz);
	// The clear coat keeps the mesh normal, so it reads as the cover glass.
	CLEARCOAT = 1.0;
	CLEARCOAT_ROUGHNESS = 0.02;
}
