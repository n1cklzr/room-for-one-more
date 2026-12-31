shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// One falling drop, smeared by the shutter. It is only visible where a light
// shines through it, so brightness comes from the lamps nearby.

uniform vec3 lamp_pos[3];
uniform vec3 lamp_colour[3];
uniform float lamp_reach[3];
uniform float gain = 1.0;

varying vec3 light_here;

void vertex() {
	vec3 axis = normalize(MODEL_MATRIX[1].xyz);
	vec3 centre = MODEL_MATRIX[3].xyz;
	vec3 to_cam = normalize(CAMERA_POSITION_WORLD - centre);
	vec3 side = normalize(cross(axis, to_cam));
	float len = length(MODEL_MATRIX[1].xyz);
	vec3 world = centre + side * VERTEX.x + axis * VERTEX.y * len;
	light_here = vec3(0.0);
	for (int i = 0; i < 3; i++) {
		vec3 d = lamp_pos[i] - centre;
		float r = length(d);
		// drops throw light forward, so they shine brightest against the lamp
		float forward = pow(clamp(dot(-to_cam, d / r) * 0.5 + 0.5, 0.0, 1.0), 5.0);
		float fade = 1.0 - smoothstep(lamp_reach[i] * 0.5, lamp_reach[i], r);
		light_here += lamp_colour[i] * (0.12 + forward) * fade / (0.6 + r * r);
	}
	float near = distance(CAMERA_POSITION_WORLD, centre);
	light_here *= smoothstep(1.0, 3.0, near) * gain;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world, 1.0);
}

void fragment() {
	float across = 1.0 - abs(UV.x * 2.0 - 1.0);
	float along = smoothstep(0.0, 0.25, UV.y) * smoothstep(0.0, 0.25, 1.0 - UV.y);
	ALBEDO = light_here;
	ALPHA = across * along * 0.55;
}
