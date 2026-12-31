shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx, sss_mode_skin;
// Heads and hands. Light enters skin and leaves it again a little further on;
// eyes stay sharp and wet, beards stay satin.
// The mask holds red = roughness, green = skin, and blue = cloth that can get
// wet (body) or eyeballs (head).

uniform sampler2D colour_tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D mask_tex : filter_linear_mipmap_anisotropic, hint_default_white;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable, hint_default_white;
uniform vec3 tint : source_color = vec3(1.0);
uniform float saturation = 0.9;
uniform float normal_depth = 1.0;
uniform float scattering = 0.45;
uniform bool head = false;
/// dark leather over the hands, 0 or 1
uniform float gloves : hint_range(0.0, 1.0) = 0.0;
/// 0 = dry, 1 = just walked in from the rain
uniform float wetness : hint_range(0.0, 1.0) = 0.0;

varying vec3 world_normal;

void vertex() {
	world_normal = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
}

void fragment() {
	vec3 mask = texture(mask_tex, UV).rgb;
	vec3 colour = texture(colour_tex, UV).rgb;
	colour = mix(vec3(dot(colour, vec3(0.2126, 0.7152, 0.0722))), colour, saturation) * tint;
	float rough = mask.r;
	// pores and oil break up the highlight
	float grain = texture(noise_tex, UV * 23.0).g;
	rough += (grain - 0.5) * 0.12 * mask.g;

	float leather = head ? 0.0 : gloves * smoothstep(0.2, 0.5, mask.g);
	colour = mix(colour, vec3(0.030, 0.022, 0.017) * (0.6 + grain * 0.8), leather);
	rough = mix(rough, 0.46, leather);

	// rain soaks shoulders and chest first and runs down in patches
	float patches = texture(noise_tex, UV * 2.3).r * 0.6 + texture(noise_tex, UV * 7.1).g * 0.4;
	float exposed = clamp(world_normal.y * 0.9 + 0.35, 0.0, 1.0);
	float soak = smoothstep(0.55, 0.95, wetness * (0.55 + exposed * 0.65) + (patches - 0.5) * 0.7) * (head ? 0.0 : mask.b);
	// lids and lashes shade the upper half of an eye
	float eye = head ? mask.b : 0.0;
	float lid = mix(1.0, mix(0.30, 1.0, smoothstep(0.55, -0.15, normalize(world_normal).y)), eye);
	colour *= lid * mix(1.0, 0.72, eye);
	colour *= mix(1.0, 0.45, soak);
	rough = mix(rough, 0.42, soak);
	rough = mix(rough, rough * 0.62, wetness * mask.g);

	ALBEDO = colour;
	ROUGHNESS = clamp(rough, 0.04, 1.0);
	SPECULAR = mix(0.5, 0.40, mask.g) * lid;
#if CURRENT_RENDERER == RENDERER_FORWARD_PLUS
	SSS_STRENGTH = scattering * mask.g * (1.0 - leather);
#endif
	NORMAL_MAP = texture(normal_tex, UV).rgb;
	NORMAL_MAP_DEPTH = normal_depth;
}
