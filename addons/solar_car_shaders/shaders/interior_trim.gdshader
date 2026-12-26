shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
// Interior finishes generated from the mesh's local position in meters, without textures.
// Only perforated leather uses UVs.

uniform int finish : hint_enum("Leather", "Perforated leather", "Fabric", "Carbon fiber", "Brushed metal", "Walnut") = 0;
uniform vec4 base_color : source_color = vec4(0.10, 0.095, 0.09, 1.0);
/** Multiply the color by the mesh's vertex colors. */
uniform bool use_vertex_color = false;
/** Size of the surface pattern. 2 makes it twice as large. */
uniform float pattern_size : hint_range(0.1, 10.0) = 1.0;
/** Rows and columns of holes across the UV range. */
uniform vec2 perforation = vec2(60.0, 60.0);

varying vec3 local;

void vertex() {
	local = VERTEX;
}

float hash(vec3 v) {
	v = fract(v * vec3(0.1031, 0.103, 0.0973));
	v += dot(v, v.yzx + 33.33);
	return fract((v.x + v.y) * v.z);
}

float noise(vec2 v) {
	vec2 f = fract(v);
	f *= f * (3.0 - 2.0 * f);
	vec3 q = vec3(floor(v), 0.37);
	return mix(
		mix(hash(q), hash(q + vec3(1.0, 0.0, 0.0)), f.x),
		mix(hash(q + vec3(0.0, 1.0, 0.0)), hash(q + vec3(1.0, 1.0, 0.0)), f.x), f.y);
}

void fragment() {
	vec3 p = local / pattern_size;
	vec3 color = base_color.rgb;
	if (use_vertex_color) {
		color *= COLOR.rgb;
	}
	vec3 n = normalize(NORMAL);
	vec2 uv = vec2(p.x + p.z * 0.67, p.y + p.z * 0.81) * 685.0;
	float grain = noise(uv) * 0.75 + 0.25 * noise(uv * 0.42);
	float grazing = pow(1.0 - clamp(dot(VIEW, n), 0.0, 1.0), 3.0);
	// Fine detail fades out before it can shimmer.
	float near = 1.0 - smoothstep(0.0008, 0.004, length(fwidth(p)));

	float relief = 0.022;
	if (finish <= 1) {
		relief = 0.102;
	} else if (finish == 2) {
		relief = 0.147;
	}
	vec3 micro = vec3(grain, noise(uv + 13.0), noise(uv.yx - 2.2)) - 0.5;
	NORMAL = normalize(n + mat3(VIEW_MATRIX) * mat3(MODEL_MATRIX) * micro * near * relief);

	float rough = 0.6;
	float metal = 0.0;
	float shine = 0.25;
	if (finish <= 1) {
		color *= 1.0 + (grain - 0.5) * 0.36 * near + 0.26 * grazing;
		rough = 0.53 + 0.14 * near * (grain - 0.5);
		RIM = 0.155;
		RIM_TINT = 0.47;
		if (finish == 1) {
			vec2 grid = UV * perforation;
			grid.x += 0.5 * mod(floor(grid.y), 2.0);
			float r = length(fract(grid) - 0.5);
			float fade = 1.0 - smoothstep(0.35, 0.9, length(fwidth(UV * perforation)));
			float hole = (1.0 - smoothstep(0.108, 0.217, r)) * fade;
			float lip = smoothstep(0.12, 0.2, r) * (1.0 - smoothstep(0.2, 0.29, r)) * fade;
			color *= 1.0 + 0.16 * lip - 0.74 * hole;
			rough += 0.26 * hole;
			shine *= 1.0 - 0.9 * hole;
		}
	} else if (finish == 2) {
		float thread = sin((p.x + p.z * 0.61) * 4900.0) * sin((p.y - p.z) * 5150.0);
		color *= 1.0 + near * (0.18 * thread + 0.39 * (grain - 0.5));
		rough = 0.86;
		shine = 0.12;
		RIM = 0.195;
		RIM_TINT = 0.6;
	} else if (finish == 3) {
		// 2x2 twill.
		vec2 q = vec2(p.x + p.z * 0.435, p.y + p.z * 0.78) * 342.0;
		vec2 weave = vec2(q.x - q.y, q.x + q.y);
		float phase = mod(floor(weave.x) + floor(weave.y), 4.0);
		float thread = phase < 2.0 ? fract(weave.y) : fract(weave.x);
		color *= mix(0.89, 0.41 + 0.71 * sin(thread * PI) + (phase < 2.0 ? 0.28 : 0.0), near);
		metal = 0.36;
		rough = 0.345;
		shine = 0.41;
		CLEARCOAT = 1.0;
		CLEARCOAT_ROUGHNESS = 0.08;
	} else if (finish == 4) {
		metal = 0.9;
		rough = 0.28 + 0.074 * sin(p.y * 5600.0) * near;
		color *= 0.89 + 0.16 * noise(uv * vec2(0.014, 1.8)) * near;
		shine = 0.5;
	} else if (finish == 5) {
		// Long wavering pores under lacquer.
		float band = p.y * 235.0 + noise(p.xy * 19.0) * 2.1 + sin(p.x * 40.0) * 0.46;
		color *= 0.5 + 0.47 * noise(vec2(p.x * 18.0, band * 3.0)) + 0.24 * sin(band * 5.0);
		rough = 0.31;
		shine = 0.42;
		CLEARCOAT = 1.0;
		CLEARCOAT_ROUGHNESS = 0.08;
	}
	ALBEDO = color;
	METALLIC = metal;
	SPECULAR = shine;
	ROUGHNESS = rough;
}
