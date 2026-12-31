shader_type spatial;
render_mode cull_back, specular_schlick_ggx, shadows_disabled;
// A glowing gas tube: hottest through the middle, deep colour at the edge.

uniform vec3 glow : source_color = vec3(1.0, 0.08, 0.04);
uniform vec3 core : source_color = vec3(1.0, 0.45, 0.30);
uniform float energy = 9.0;
instance uniform float level = 1.0;

void fragment() {
	float f = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	ALBEDO = mix(vec3(0.42, 0.40, 0.38), vec3(0.02), level);
	ROUGHNESS = 0.12;
	EMISSION = mix(glow * 0.55, core, pow(f, 2.2)) * energy * level;
}
