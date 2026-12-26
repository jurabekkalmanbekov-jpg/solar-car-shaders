shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Asphalt with adjustable wetness, puddles and raindrop ripples.
// Mapped from world X and Z in meters, so it suits roads and ground that are close to level.
// Textures are optional.

uniform vec4 base_color : source_color = vec4(0.27, 0.275, 0.29, 1.0);

group_uniforms textures;
uniform sampler2D albedo_texture : source_color, hint_default_white, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_texture : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D roughness_texture : hint_default_white, repeat_enable, filter_linear_mipmap_anisotropic;
/** Texture repeats per meter. */
uniform float texture_scale : hint_range(0.01, 5.0) = 0.3;

group_uniforms surface;
/** Built-in aggregate pattern. Set to 0 when using detailed textures. */
uniform float aggregate : hint_range(0.0, 1.0) = 1.0;
uniform float dry_roughness : hint_range(0.0, 1.0) = 0.82;

group_uniforms water;
uniform float wetness : hint_range(0.0, 1.0) = 0.0;
/** Share of the ground covered by puddles. They appear as wetness rises. */
uniform float puddles : hint_range(0.0, 1.0) = 0.45;
/** Average puddle size in meters. */
uniform float puddle_size : hint_range(0.2, 20.0) = 3.0;
uniform float rain_ripples : hint_range(0.0, 1.0) = 0.0;

varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float hash(vec2 v) {
	vec3 h = fract(v.xyx * vec3(0.1031, 0.103, 0.0973));
	h += dot(h, h.yzx + 33.33);
	return fract((h.x + h.y) * h.z);
}

float noise(vec2 v) {
	vec2 i = floor(v);
	vec2 f = fract(v);
	f *= f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

// Each drop has its own place and time.
vec2 ripple(vec2 st) {
	vec2 cell = floor(st);
	vec3 random = vec3(hash(cell), hash(cell + 19.7), hash(cell + 47.3));
	vec2 d = fract(st) - 0.5 - (random.xy - 0.5) * 0.29;
	float t = fract(TIME * 1.9 + random.z);
	float r = length(d);
	float ring = (r - t * 0.32) * 63.0;
	return d / max(r, 0.001) * sin(ring) * exp(-0.088 * ring * ring) * (1.0 - t);
}

void fragment() {
	vec2 p = world.xz;
	vec2 uv = p * texture_scale;
	float footprint = length(fwidth(p));
	float near = 1.0 - smoothstep(0.003, 0.02, footprint);

	float stones = noise(p * 110.0);
	float patches = noise(p * 0.9) * 0.6 + noise(p * 3.7) * 0.4;
	vec3 color = base_color.rgb * texture(albedo_texture, uv).rgb;
	color *= mix(1.0, 0.75 + 0.35 * patches + mix(0.0, 0.8 * (stones - 0.5), near), aggregate);

	float low = noise(p / puddle_size) * 0.65 + noise(p / puddle_size * 2.3 + 7.1) * 0.25 + patches * 0.10;
	float level = 0.85 - 0.7 * puddles;
	float puddle = smoothstep(level, level + 0.09, low) * step(0.001, puddles) * smoothstep(0.15, 0.85, wetness);
	float film = max(wetness * 0.62, puddle);

	vec2 slope = texture(normal_texture, uv).xy * 2.0 - 1.0;
	vec2 bumps = vec2(stones - noise(p * 110.0 + vec2(0.35, 0.0)), noise(p * 110.0 + vec2(0.0, 0.35)) - stones);
	slope += bumps * near * aggregate * 0.9;
	// Water levels out the surface.
	slope *= 1.0 - 0.55 * wetness;
	slope *= 1.0 - puddle;
	if (rain_ripples > 0.0) {
		float close = 1.0 - smoothstep(0.006, 0.04, footprint);
		slope += (ripple(p * 2.87) + ripple(p * 4.1 + 3.3)) * close * rain_ripples * (0.03 + 0.12 * puddle) * smoothstep(0.0, 0.4, wetness);
	}

	vec3 base = normalize(mat3(INV_VIEW_MATRIX) * NORMAL);
	vec3 right = normalize(vec3(1.0, 0.0, 0.0) - base * base.x);
	vec3 along = cross(base, right);
	NORMAL = normalize(mat3(VIEW_MATRIX) * normalize(base + right * slope.x + along * slope.y));

	ALBEDO = color * (1.0 - 0.55 * film);
	float dry = dry_roughness * texture(roughness_texture, uv).r;
	ROUGHNESS = mix(mix(dry, 0.28, wetness * 0.85), 0.03, puddle);
	METALLIC = 0.0;
	SPECULAR = 0.5;
}
