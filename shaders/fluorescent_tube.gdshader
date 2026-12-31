shader_type spatial;
render_mode cull_back, shadows_disabled;
// A fluorescent tube behind its plastic lens. Old tubes go dark at the ends.

uniform vec3 colour : source_color = vec3(0.90, 1.0, 0.90);
uniform float energy = 7.0;
uniform float half_length = 0.44;
uniform float end_dark = 0.5;
instance uniform float level = 1.0;

varying float along;

void vertex() {
	along = abs(VERTEX.x) / half_length;
}

void fragment() {
	float ends = 1.0 - end_dark * smoothstep(0.80, 0.98, along);
	ALBEDO = vec3(0.55, 0.55, 0.50);
	ROUGHNESS = 0.35;
	EMISSION = colour * mix(vec3(1.0), vec3(1.0, 0.72, 0.45), smoothstep(0.75, 1.0, along) * end_dark) * energy * level * ends;
}
