shader_type spatial;
render_mode cull_disabled, depth_draw_never, blend_mix, specular_schlick_ggx, shadows_disabled;
// Security glass over the counter: twenty years of hands, breath and tape.

uniform sampler2D smear_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D scratch_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec2 pane_size = vec2(1.0);
uniform vec2 offset_metres = vec2(0.0);
uniform float dirt = 1.0;
uniform vec3 glass_tint : source_color = vec3(0.72, 0.86, 0.80);

void fragment() {
	vec2 p = UV * pane_size + offset_metres;
	vec3 smear = texture(smear_tex, p / 1.25).rgb;
	vec3 smear2 = texture(smear_tex, p.yx / 1.9 + 0.43).rgb;
	float scratch = texture(scratch_tex, p / 0.9).r;
	// people touch the glass near the counter, not at the top
	float hands = smoothstep(0.15, 0.95, UV.y);
	float dirt_here = (smear.r * (0.05 + 0.34 * hands) + smear2.g * 0.05 + smear.b * 0.16 + scratch * 0.25) * dirt;
	vec2 edge = min(UV, 1.0 - UV) * pane_size;
	dirt_here += exp(-min(edge.x, edge.y) / 0.018) * 0.30 * dirt * smoothstep(0.25, 0.8, smear2.b + smear.g + 0.25);
	float facing = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
	float fresnel = 0.04 + 0.96 * pow(1.0 - facing, 5.0);
	ALBEDO = mix(glass_tint * 0.25, vec3(0.80, 0.80, 0.76), clamp(dirt_here * 1.6, 0.0, 1.0));
	ROUGHNESS = clamp(0.035 + dirt_here * 0.55, 0.0, 1.0);
	SPECULAR = 0.55;
	ALPHA = clamp(0.045 + dirt_here * 0.24 + fresnel * 0.55, 0.0, 0.95);
}
