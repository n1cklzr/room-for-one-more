shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
// The browser renderer fades reflections wherever baked light is dim, which
// would turn every piece of metal in this room black.
render_mode specular_occlusion_disabled;
#endif
// Rain-soaked asphalt: damp everywhere, standing water in the low spots,
// and rings where drops land.

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
// browsers have room for four textures per surface, so the height map goes there
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
uniform sampler2D height_tex : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
#endif
uniform sampler2D puddle_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D macro_tex : filter_linear_mipmap, repeat_enable;
uniform float tile_metres = 3.0;
uniform vec3 tint : source_color = vec3(1.0);
uniform float puddle_metres = 11.0;
uniform float puddle_level = 0.52;
uniform float damp_roughness = 0.34;
uniform float rain = 0.65;
uniform float fixed_time = -1.0;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

vec3 hash3(vec2 p) {
	vec3 q = vec3(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)), dot(p, vec2(419.2, 371.9)));
	return fract(sin(q) * 43758.5453);
}

// slope of expanding rings, one drop per cell
vec2 ripples(vec2 p, float t) {
	vec2 slope = vec2(0.0);
	for (int layer = 0; layer < 2; layer++) {
		vec2 q = p * (layer == 0 ? 5.0 : 8.3) + float(layer) * 17.3;
		vec2 cell = floor(q);
		for (int y = -1; y <= 1; y++) {
			for (int x = -1; x <= 1; x++) {
				vec2 c = cell + vec2(float(x), float(y));
				vec3 h = hash3(c);
				float life = fract(t * (0.9 + h.z * 0.6) + h.x * 7.0);
				h = hash3(c + floor(t * (0.9 + h.z * 0.6) + h.x * 7.0) * 3.1);
				if (h.z > rain) {
					continue;
				}
				vec2 d = q - (c + 0.2 + 0.6 * h.xy);
				float r = length(d);
				float ring = life * 1.1;
				float w = sin((r - ring) * 34.0) * exp(-abs(r - ring) * 13.0) * (1.0 - life) * (1.0 - life);
				slope += d / max(r, 0.001) * w;
			}
		}
	}
	return slope;
}

void fragment() {
	vec2 uv = world_pos.xz / tile_metres;
	vec3 macro = texture(macro_tex, world_pos.xz / 9.0).rgb;
	vec3 col = texture(albedo_tex, uv).rgb * tint * (0.75 + macro.r * 0.5);
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	float height = texture(height_tex, uv).r;
#else
	float height = 0.35 + col.g * 0.9;
#endif
	float pool = texture(puddle_tex, world_pos.xz / puddle_metres).r;
	// water fills the texture's own low points first
	float water = smoothstep(puddle_level - 0.015, puddle_level + 0.05, pool + (0.5 - height) * 0.10);
	float film = smoothstep(puddle_level - 0.20, puddle_level, pool);

	float t = fixed_time >= 0.0 ? fixed_time : TIME;
	float dist = length(VERTEX);
	vec2 s = ripples(world_pos.xz, t) * (1.0 - smoothstep(6.0, 22.0, dist));
	// compressed normal maps only store x and y
	vec3 base_n = vec3(texture(normal_tex, uv).rg * 2.0 - 1.0, 0.0);
	base_n.z = sqrt(max(1.0 - dot(base_n.xy, base_n.xy), 0.0));
	vec2 slope = mix(base_n.xy, base_n.xy * 0.45, film);
	slope = mix(slope, s * 0.22, water);

	ALBEDO = col * mix(0.62, 0.36, max(film * 0.6, water));
	ROUGHNESS = mix(mix(damp_roughness, damp_roughness * 0.62, film), 0.025, water);
	SPECULAR = mix(0.5, 0.35, water);
	METALLIC = 0.0;
	NORMAL_MAP = vec3(slope * 0.5 + 0.5, 1.0);
	NORMAL_MAP_DEPTH = 1.0;
}
