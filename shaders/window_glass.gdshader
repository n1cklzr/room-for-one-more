shader_type spatial;
render_mode cull_disabled, depth_draw_never, specular_schlick_ggx, shadows_disabled, ambient_light_disabled;
// Street window at night: rain outside, fingerprints inside, and a true
// reflection of the room, rendered by a mirrored camera (window_mirror.gd).

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler2D mirror_tex : filter_linear, repeat_disable, hint_default_black;
uniform sampler2D droplet_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D smear_tex : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_black;
uniform sampler2D macro_tex : filter_linear_mipmap, repeat_enable, hint_default_black;
uniform vec2 pane_size = vec2(1.0);
uniform vec2 offset_metres = vec2(0.0);
uniform float mirror_gain = 8.0;
uniform float reflectance = 0.085;
uniform float rain = 0.65;
uniform float refraction = 0.050;
uniform float fog_amount = 0.35;
uniform float dirt = 0.5;
uniform vec3 inside_glint = vec3(0.10, 0.11, 0.095);
uniform float fixed_time = -1.0;

float hash1(float n) {
	return fract(sin(n * 91.345) * 47453.5453);
}

// Water running down in crooked tracks. p.y is 0 at the top of the pane and
// negative below. Returns slope xy, coverage z, and w: how much of the resting
// rain the track has wiped away.
vec4 runners(vec2 p, float t) {
	vec4 sum = vec4(0.0);
	for (int layer = 0; layer < 2; layer++) {
		float width = layer == 0 ? 0.115 : 0.071;
		float lane = floor(p.x / width) + float(layer) * 57.0;
		float h = hash1(lane);
		if (h > rain * 0.8) {
			continue;
		}
		float speed = mix(0.05, 0.15, hash1(lane + 3.0));
		float cycle = 3.0;
		float run = t * speed / cycle + h * 19.0;
		float epoch = floor(run);
		// stop and go, the way drops really fall
		float go = fract(run);
		go += sin(go * 37.0 + h * 9.0) * 0.012 + sin(go * 13.0) * 0.02;
		float above = p.y - (0.12 - go * cycle);
		float wander = sin(p.y * 9.0 + h * 40.0 + epoch) * 0.11 + sin(p.y * 31.0 + h * 17.0) * 0.045;
		float centre = 0.5 + (hash1(lane + epoch * 7.0) - 0.5) * 0.40 + wander;
		float dx = (fract(p.x / width) - centre) * width;
		float size = mix(0.0036, 0.0064, hash1(lane + 5.0));
		vec2 q = vec2(dx, above * mix(0.95, 0.55, step(0.0, above))) / size;
		float body = 1.0 - smoothstep(0.75, 1.0, length(q));
		sum += vec4(q * body, body, body);
		// behind it, a thin film that breaks up into beads as it ages
		float age = max(above, 0.0);
		float behind = step(0.0, above);
		float bead = smoothstep(0.30, 0.70, texture(macro_tex, vec2(lane * 0.37, p.y * 4.5)).b + 0.45 - age * 0.9);
		float narrow = size * mix(0.85, 0.48, clamp(age * 1.5, 0.0, 1.0));
		float film = behind * bead * exp(-age * 0.8) * (1.0 - smoothstep(0.55, 1.0, abs(dx) / narrow));
		sum += vec4(dx / narrow * film, 0.0, film, 0.0);
		sum.w += behind * exp(-age * 1.4) * (1.0 - smoothstep(0.8, 1.25, abs(dx) / size));
	}
	return vec4(sum.xy, clamp(sum.zw, 0.0, 1.0));
}

void fragment() {
	vec2 p = vec2(UV.x * pane_size.x, (1.0 - UV.y) * pane_size.y) + offset_metres;
	float t = fixed_time >= 0.0 ? fixed_time : TIME;
	vec4 d1 = texture(droplet_tex, vec2(p.x, -p.y) / 0.42);
	vec4 d2 = texture(droplet_tex, vec2(p.x, -p.y).yx / 0.60 + 0.31);
	float keep = smoothstep(0.42, 0.72, texture(macro_tex, p / 1.3).g + rain * 0.25);
	vec4 run = runners(vec2(p.x, p.y - pane_size.y - offset_metres.y), t);
	float c1 = d1.b * keep * (1.0 - run.w);
	float c2 = d2.b * keep * (1.0 - run.w) * (1.0 - c1);
	vec2 slope = (d1.rg * 2.0 - 1.0) * c1 + (d2.rg * 2.0 - 1.0) * c2 * 0.7 + run.xy * 0.9;
	float cover = clamp(c1 + c2 + run.z, 0.0, 1.0);

	// condensation where the cold glass meets the frame
	vec2 edge = min(UV, 1.0 - UV) * pane_size;
	float mist = exp(-edge.y / 0.16) * step(0.5, UV.y) + exp(-min(edge.x, edge.y) / 0.045) * 0.6;
	mist = clamp(mist * fog_amount * (0.5 + texture(macro_tex, p / 0.7).r), 0.0, 1.0) * (1.0 - cover * 0.9);

	vec3 smear = texture(smear_tex, p / vec2(1.1)).rgb;
	float grease = clamp(smear.r * 0.5 + smear.g * 0.16 + smear.b * 0.22, 0.0, 1.0) * dirt;

	vec2 bend = vec2(slope.x, -slope.y) * refraction;
	bend.x *= VIEWPORT_SIZE.y / VIEWPORT_SIZE.x;
	vec2 suv = clamp(SCREEN_UV + bend, 0.001, 0.999);
	// a drop can't show the frame standing on this side of the glass
	if (textureLod(depth_tex, suv, 0.0).r > FRAGCOORD.z) {
		suv = SCREEN_UV;
	}
	float lod = mist * 3.5 * smoothstep(0.0, 0.10, edge.y) + grease * 1.2;
	vec3 through = textureLod(screen_tex, suv, lod).rgb;
	through *= mix(vec3(1.0), vec3(0.90, 0.95, 0.93), 0.8);
	// Each drop is a tiny wide-angle lens: it gathers light from far around it,
	// upside down, so drops near a lamp glow even against black.
	vec2 wide = vec2(slope.x * VIEWPORT_SIZE.y / VIEWPORT_SIZE.x, -slope.y) * 0.20;
	vec2 guv = clamp(SCREEN_UV + wide, 0.001, 0.999);
	vec3 gathered = textureLod(screen_tex, guv, 4.5).rgb;
	// but only light from outside, so skip it when the blurred area touches the room
	vec2 reach = 26.0 / VIEWPORT_SIZE;
	float nearest = max(
			max(textureLod(depth_tex, guv + reach, 0.0).r, textureLod(depth_tex, guv - reach, 0.0).r),
			max(textureLod(depth_tex, guv + vec2(reach.x, -reach.y), 0.0).r, textureLod(depth_tex, guv + vec2(-reach.x, reach.y), 0.0).r));
	gathered *= step(nearest, FRAGCOORD.z);
	// upside down: the lit ground shows at the top of a drop, dark sky at the bottom
	float shade = mix(0.30, 1.25, smoothstep(-0.55, 0.55, slope.y)) * (1.0 - 0.55 * smoothstep(0.70, 1.0, length(slope)));
	through = mix(through, max(through * 0.70, gathered * 1.35 * shade), cover * 0.80);
	// and it catches a point of light from the tubes inside the room
	float glint = smoothstep(0.55, 0.95, -slope.y * 0.9 + slope.x * 0.25) * cover;
	through += inside_glint * glint;

	float facing = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
	float fresnel = reflectance + (1.0 - reflectance) * pow(1.0 - facing, 5.0);
	vec2 muv = vec2(1.0 - SCREEN_UV.x, SCREEN_UV.y);
	vec3 mirror = texture(mirror_tex, muv).rgb * mirror_gain * fresnel;

	// dirt and mist scatter whatever light falls on the inside of the glass
	ALBEDO = vec3(0.75, 0.78, 0.78) * clamp(grease * 0.055 + mist * 0.16, 0.0, 1.0);
	EMISSION = through * (1.0 - fresnel) * (1.0 - mist * 0.18) + mirror;
	ROUGHNESS = 0.6;
	SPECULAR = 0.0;
	ALPHA = 1.0;
}
