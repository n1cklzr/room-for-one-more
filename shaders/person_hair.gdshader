shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
// Hair, brows and lashes are strips with a see-through edge. The grain of the
// cut-out averages into soft strands over a few frames.

uniform sampler2D hair_tex : source_color, filter_linear_mipmap_anisotropic;
uniform vec3 tint : source_color = vec3(1.0);
uniform float wetness : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec4 hair = texture(hair_tex, UV);
	ALBEDO = hair.rgb * tint * mix(1.0, 0.55, wetness);
	ROUGHNESS = mix(0.78, 0.50, wetness);
	SPECULAR = mix(0.18, 0.28, wetness);
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	ALPHA = hair.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
#else
	ALPHA = hair.a;
	ALPHA_HASH_SCALE = 1.0;
#endif
}
