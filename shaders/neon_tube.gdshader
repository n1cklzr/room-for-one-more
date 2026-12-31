shader_type spatial;
render_mode cull_back, specular_schlick_ggx, shadows_disabled;
// A glowing gas tube: hottest through the middle, deep colour at the edge.

uniform vec3 glow : source_color = vec3(1.0, 0.08, 0.04);
uniform vec3 core : source_color = vec3(1.0, 0.45, 0.30);
uniform float energy = 9.0;
instance uniform float level = 1.0;
uniform float radius = 0.010;
varying float thin;

// Far away the tube is thinner than a pixel and would break into dashes, so it
// is widened to stay just visible and dimmed by the same amount.
void vertex() {
	float dist = -(MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).z;
	float pixel = max(dist, 0.0) * 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
	float wanted = max(radius, pixel * 0.95);
	VERTEX += NORMAL * (wanted - radius);
	thin = radius / wanted;
}

void fragment() {
	float f = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	ALBEDO = mix(vec3(0.42, 0.40, 0.38), vec3(0.02), level);
	ROUGHNESS = 0.12;
	EMISSION = mix(glow * 0.55, core, pow(f, 2.2)) * energy * level * thin;
}
