render_mode cull_back, diffuse_burley, specular_schlick_ggx;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
// The browser renderer fades reflections wherever baked light is dim, which
// would turn every piece of metal in this room black.
render_mode specular_occlusion_disabled;
#endif
// The base for every wall, floor and piece of furniture we build.
// A clean library texture plus blotches, scratches, grime and old layers
// underneath, all in world space so neighbouring pieces line up.
//
// Included by four small shaders, each with only the parts it needs:
//   surface         library texture
//   surface_plain   bare metal, paint and plastic, no library texture
//   surface_layered an older layer shows through (PEELING)
//   surface_floor   a worn, wet and dirty floor map (FLOOR_MAP)
// Browsers only leave room for about four textures per surface, so there each
// variant also drops its least important ones (LEAN).

#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
#define LEAN
#endif
#if !defined(PLAIN)
#define LIBRARY
#endif
#if !defined(LEAN) || !(defined(PEELING) || defined(FLOOR_MAP) || defined(PLAIN))
#define ARM_MAP
#endif
#if !defined(LEAN) || defined(PLAIN)
#define SCRATCHES
#endif

group_uniforms base;
#ifdef LIBRARY
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
#ifdef ARM_MAP
uniform sampler2D arm_tex : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
#endif
#endif
uniform float tile_metres = 2.0;
uniform vec3 tint : source_color = vec3(1.0);
uniform float saturation = 1.0;
uniform float normal_depth = 1.0;
uniform float roughness_scale = 1.0;
uniform float roughness_add = 0.0;
uniform float specular = 0.5;
// without an ARM texture the surface is bare metal; set this to 0 for paint and plastic
uniform float metallic_scale = 1.0;
uniform bool world_uv = false;
uniform bool world_uv_rotated = false;

#ifdef PEELING
group_uniforms under_layer;
uniform sampler2D under_albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
#ifndef LEAN
uniform sampler2D under_normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D under_arm_tex : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
#endif
uniform float under_tile_metres = 2.5;
uniform vec3 under_tint : source_color = vec3(1.0);
// xyz = centre of the damaged area in world space, w = radius. 0 = off
uniform vec4 under_spot_a = vec4(0.0);
uniform vec4 under_spot_b = vec4(0.0);
#endif

group_uniforms wear;
uniform sampler2D macro_tex : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_black;
#ifdef SCRATCHES
uniform sampler2D scratch_tex : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_black;
#endif
uniform float macro_strength = 0.18;
uniform float scratch_strength = 0.25;
uniform vec3 scratch_colour : source_color = vec3(0.5, 0.45, 0.4);
uniform float polish_strength = 0.12;
uniform float floor_dirt = 0.0;
uniform float floor_dirt_height = 0.22;
uniform float ceiling_stain = 0.0;
uniform float ceiling_height = 2.6;
uniform vec3 dirt_colour : source_color = vec3(0.16, 0.12, 0.08);

#ifdef FLOOR_MAP
group_uniforms floor_map;
// R worn, G wet, B grime. Mapped onto a world-space rectangle (x, z, width, depth)
uniform sampler2D floor_map_tex : filter_linear_mipmap, repeat_disable, hint_default_black;
uniform vec4 floor_map_rect = vec4(0.0);
uniform float floor_worn_roughness = 0.0;
uniform vec3 floor_worn_tint : source_color = vec3(1.0);
#endif

varying vec3 world_pos;
varying vec3 world_nrm;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

vec2 planar(vec3 p, vec3 n) {
	vec3 a = abs(n);
	if (a.y > a.x && a.y > a.z) {
		return vec2(p.x, p.z * sign(n.y));
	}
	if (a.x > a.z) {
		return vec2(-p.z * sign(n.x), -p.y);
	}
	return vec2(p.x * sign(n.z), -p.y);
}

#ifdef PEELING
float spot(vec4 s, vec3 noise) {
	if (s.w <= 0.0) {
		return 0.0;
	}
	float d = distance(world_pos, s.xyz) / s.w;
	return smoothstep(0.50, 0.58, (1.0 - d) * 0.95 + (noise.r - 0.5) * 0.75 + (noise.g - 0.5) * 0.45);
}
#endif

void fragment() {
	vec2 metres = UV;
	if (world_uv) {
		metres = planar(world_pos, world_nrm);
		if (world_uv_rotated) {
			metres = metres.yx;
		}
	}
	vec2 uv = metres / tile_metres;
	vec2 wall = planar(world_pos, world_nrm);
	vec3 macro = texture(macro_tex, wall / 3.7).rgb;
	vec3 macro_fine = texture(macro_tex, wall / 0.83 + 0.37).rgb;
#ifdef SCRATCHES
	vec3 scratch = texture(scratch_tex, wall / 1.15).rgb;
#else
	vec3 scratch = vec3(0.0);
#endif

#ifdef LIBRARY
	vec3 col = texture(albedo_tex, uv).rgb;
	col = mix(vec3(dot(col, vec3(0.2126, 0.7152, 0.0722))), col, saturation) * tint;
	vec3 nrm = texture(normal_tex, uv).rgb;
#else
	vec3 col = tint;
	vec3 nrm = vec3(0.5, 0.5, 1.0);
#endif
#if defined(LIBRARY) && defined(ARM_MAP)
	vec3 arm = texture(arm_tex, uv).rgb;
#elif defined(LIBRARY)
	vec3 arm = vec3(1.0, 0.72, 0.0);
#else
	vec3 arm = vec3(1.0);
#endif
	float depth = normal_depth;

#ifdef PEELING
	float under = max(spot(under_spot_a, macro), spot(under_spot_b, macro.gbr));
	if (under > 0.001) {
		vec2 uuv = metres / under_tile_metres;
		// dark lip where the top layer has lifted
		float lip = smoothstep(0.0, 0.5, under) * (1.0 - smoothstep(0.5, 1.0, under));
		col = mix(col, texture(under_albedo_tex, uuv).rgb * under_tint, under) * (1.0 - lip * 0.55);
#ifndef LEAN
		arm = mix(arm, texture(under_arm_tex, uuv).rgb, under);
		nrm = mix(nrm, texture(under_normal_tex, uuv).rgb, under);
		depth = mix(depth, 1.3, under);
#endif
	}
#endif

	float rough = clamp(arm.g * roughness_scale + roughness_add, 0.03, 1.0);
	// large blotches, faded and greasy areas
	col *= 1.0 + (macro.r - 0.5) * macro_strength * 1.6 + (macro_fine.g - 0.5) * macro_strength * 0.7;
	rough = clamp(rough + (macro.g - 0.5) * macro_strength * 0.8 - scratch.b * polish_strength, 0.03, 1.0);
	// scratches and scuffs
	float scr = max(scratch.r * 0.75, scratch.g) * scratch_strength;
	col = mix(col, scratch_colour, scr);
	rough = mix(rough, 0.75, scr * 0.6);

	// dirt creeping up from the floor, smoke stain creeping down from the ceiling
	if (floor_dirt > 0.0) {
		float g = exp(-max(world_pos.y, 0.0) / (floor_dirt_height * (0.45 + macro_fine.r * 1.2))) * floor_dirt;
		col = mix(col, dirt_colour * col * 1.7, clamp(g, 0.0, 0.92));
		rough = mix(rough, 0.92, g * 0.5);
	}
	if (ceiling_stain > 0.0) {
		float g = exp(-max(ceiling_height - world_pos.y, 0.0) / (0.45 + macro.g * 0.6)) * ceiling_stain;
		col *= mix(vec3(1.0), vec3(0.80, 0.66, 0.42), clamp(g, 0.0, 1.0));
	}

#ifdef FLOOR_MAP
	if (floor_map_rect.z > 0.0 && world_nrm.y > 0.5) {
		vec3 f = texture(floor_map_tex, (world_pos.xz - floor_map_rect.xy) / floor_map_rect.zw).rgb;
		col = mix(col, col * floor_worn_tint, f.r);
		rough = clamp(rough + f.r * floor_worn_roughness, 0.03, 1.0);
		col = mix(col, dirt_colour * (0.4 + col), f.b * 0.55);
		rough = mix(rough, 0.9, f.b * 0.4);
		// tracked-in rain
		float wet = f.g * smoothstep(0.25, 0.75, macro_fine.r * 0.6 + f.g * 0.6);
		col *= 1.0 - wet * 0.35;
		rough = mix(rough, 0.05, wet);
		depth *= 1.0 - wet * 0.8;
	}
#endif

	ALBEDO = col;
	ROUGHNESS = rough;
	METALLIC = arm.b * metallic_scale;
	AO = arm.r;
	AO_LIGHT_AFFECT = 0.25;
	SPECULAR = specular;
	NORMAL_MAP = nrm;
	NORMAL_MAP_DEPTH = depth;
}
