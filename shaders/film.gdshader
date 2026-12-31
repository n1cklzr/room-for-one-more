shader_type canvas_item;
render_mode unshaded;
// What the camera itself adds: sensor noise that grows in the dark, a trace of
// lens softness, and barely any falloff at the corners.

uniform sampler2D screen_tex : hint_screen_texture, filter_linear, repeat_disable;
uniform float grain = 0.05;
uniform float dark_boost = 1.4;
uniform float vignette = 0.10;
uniform float softness = 0.25;
uniform float seed = 0.0;

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973) + seed);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

// noise about 1.5 pixels wide, the way video noise looks after demosaicing
float soft_noise(vec2 p) {
	float n = hash(p) * 2.0 + hash(p + vec2(1.0, 0.0)) + hash(p + vec2(0.0, 1.0)) + hash(p - vec2(1.0, 0.0)) + hash(p - vec2(0.0, 1.0));
	return n / 6.0 - 0.5;
}

void fragment() {
	vec2 px = SCREEN_PIXEL_SIZE;
	vec2 c = SCREEN_UV - 0.5;
	vec3 col = texture(screen_tex, SCREEN_UV).rgb;
	vec3 blur = (texture(screen_tex, SCREEN_UV + vec2(px.x, 0.0)).rgb + texture(screen_tex, SCREEN_UV - vec2(px.x, 0.0)).rgb
			+ texture(screen_tex, SCREEN_UV + vec2(0.0, px.y)).rgb + texture(screen_tex, SCREEN_UV - vec2(0.0, px.y)).rgb) * 0.25;
	col = mix(col, blur, softness * (0.45 + dot(c, c) * 1.6));
	float l = dot(col, vec3(0.2126, 0.7152, 0.0722));
	vec2 p = floor(FRAGCOORD.xy);
	float amount = grain * (0.35 + dark_boost * pow(1.0 - l, 3.0) * smoothstep(0.0, 0.10, l + 0.03));
	vec3 n = vec3(soft_noise(p), soft_noise(p + 71.7), soft_noise(p + 153.1));
	n = mix(vec3(n.g), n, 0.45);
	col += n * amount * 2.0;
	col *= 1.0 - vignette * smoothstep(0.15, 0.62, dot(c, c) * 1.6);
	COLOR = vec4(col, 1.0);
}
