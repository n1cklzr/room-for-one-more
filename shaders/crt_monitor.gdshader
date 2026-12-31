shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
// The browser renderer fades reflections wherever baked light is dim, which
// would turn every piece of metal in this room black.
render_mode specular_occlusion_disabled;
#endif
// The whole TV model. The tube has its own area in the texture, so that part
// shows the camera feed and the rest stays the library material.

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic;
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
uniform sampler2D arm_tex : filter_linear_mipmap_anisotropic;
uniform sampler2D previous_tex : source_color, filter_nearest, repeat_disable, hint_default_black;
#endif
uniform sampler2D feed_tex : source_color, filter_nearest, repeat_disable, hint_default_black;
uniform sampler2D overlay_tex : source_color, filter_linear, repeat_disable, hint_default_transparent;
uniform vec4 screen_rect = vec4(0.691, 0.011, 0.994, 0.235);
uniform vec2 feed_size = vec2(352.0, 240.0);
// the shell is aged black plastic, darker than the library original
uniform float shell = 0.90;
uniform float brightness = 1.5;
uniform float noise = 0.10;
uniform float block = 8.0;
uniform float smear = 0.45;
uniform float infrared = 1.0;
uniform float frame = 0.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233)) + frame * 0.731) * 43758.5453);
}

float luma(vec3 c) {
	return dot(c, vec3(0.30, 0.55, 0.15));
}

float grab(vec2 uv) {
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	return mix(luma(texture(feed_tex, uv).rgb), luma(texture(previous_tex, uv).rgb), smear * 0.5);
#else
	return luma(texture(feed_tex, uv).rgb);
#endif
}

vec3 feed(vec2 uv) {
	// lens distortion, a slow roll in the sync, and one torn line
	vec2 c = uv - 0.5;
	uv = 0.5 + c * (1.0 + dot(c, c) * 0.16) * 0.96;
	float line = floor(uv.y * feed_size.y);
	uv.x += (hash(vec2(line, 3.0)) - 0.5) * 0.0016;
	vec2 px = floor(uv * feed_size);
	// compression: detail survives, flat areas collapse to their block average
	vec2 bpx = floor(px / block) * block;
	float avg = 0.0;
	float lo = 1.0;
	float hi = 0.0;
	for (int y = 0; y < 3; y++) {
		for (int x = 0; x < 3; x++) {
			float s = grab((bpx + (vec2(float(x), float(y)) + 0.5) * block / 3.0) / feed_size);
			avg += s / 9.0;
			lo = min(lo, s);
			hi = max(hi, s);
		}
	}
	float raw = grab((px + 0.5) / feed_size);
	float detail = smoothstep(0.02, 0.10, hi - lo);
	float v = mix(avg, raw, 0.35 + 0.60 * detail);
	v = floor(v * 40.0 + 0.5) / 40.0;
	// cheap sensor: lifted blacks, crushed top, noise in the dark
	v = 0.035 + pow(clamp(v, 0.0, 1.0), 0.78) * 1.12;
	v += (hash(px) - 0.5) * noise * (1.35 - v);
	v += (hash(vec2(bpx.x, line)) - 0.5) * noise * 0.25;
	vec3 grey = vec3(v) * vec3(0.90, 1.0, 0.97);
	vec3 colour = texture(feed_tex, (px + 0.5) / feed_size).rgb;
	vec3 col = mix(colour * (v / max(luma(colour), 0.02)), grey, infrared);
	vec2 v2 = c * 1.25;
	col *= 1.0 - dot(v2, v2) * 0.55;
	return clamp(col, 0.0, 1.0);
}

void fragment() {
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	vec3 arm = texture(arm_tex, UV).rgb;
#else
	vec3 arm = vec3(1.0, 0.55, 0.0);
#endif
	vec3 plastic = texture(albedo_tex, UV).rgb;
	// squeeze the light greys, keep the detail in the blacks
	ALBEDO = plastic * shell / (vec3(1.0) + plastic * 7.5);
	ROUGHNESS = min(arm.g * 1.25, 1.0);
	METALLIC = arm.b;
	AO = arm.r;
	NORMAL_MAP = texture(normal_tex, UV).rgb;
	vec2 s = (UV - screen_rect.xy) / (screen_rect.zw - screen_rect.xy);
	if (s.x > 0.0 && s.x < 1.0 && s.y > 0.0 && s.y < 1.0) {
		vec2 uv = (s - 0.5) * 1.03 + 0.5;
		vec3 col = feed(uv);
		vec4 text = texture(overlay_tex, uv);
		col = mix(col, text.rgb, text.a);
		// scan lines fade out before they can shimmer
		float lines = feed_size.y;
		float px_per_line = 1.0 / max(fwidth(uv.y) * lines, 0.0001);
		float scan = mix(1.0, 0.80 + 0.20 * cos(uv.y * lines * TAU), smoothstep(1.5, 4.0, px_per_line));
		vec2 e = smoothstep(vec2(0.0), vec2(0.018), uv) * smoothstep(vec2(0.0), vec2(0.018), 1.0 - uv);
		float dust = texture(albedo_tex, UV).r;
		ALBEDO = vec3(0.012) + vec3(dust) * 0.10;
		ROUGHNESS = 0.10 + dust * 0.45;
		METALLIC = 0.0;
		SPECULAR = 0.5;
		EMISSION = col * scan * e.x * e.y * brightness * (1.0 - dust * 0.35);
		NORMAL_MAP_DEPTH = 0.25;
	}
}
