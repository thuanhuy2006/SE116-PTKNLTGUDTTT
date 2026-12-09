shader_type canvas_item;

// Living Sunset Backdrop Shader for Foxy: The Last Guardian (Motion-Only)
// Preserves 100% original artwork colors without any color tint, glow, or exposure shift.

uniform bool enable_foxy_motion = true;
uniform bool protect_logo = true;
uniform float wind_strength : hint_range(0.0, 2.0) = 1.0;

varying vec4 v_modulate;

void vertex() {
	v_modulate = COLOR;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash(i);
	float b = hash(i + vec2(1.0, 0.0));
	float c = hash(i + vec2(0.0, 1.0));
	float d = hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float ellipse_mask(vec2 uv, vec2 center, vec2 radius, float softness) {
	vec2 d = (uv - center) / radius;
	float dist = length(d);
	return 1.0 - smoothstep(1.0 - softness, 1.0, dist);
}

void fragment() {
	vec2 uv = UV;
	float t = TIME;

	// Protect top-right ornate logo region so text/emblem stays 100% razor-sharp
	float logo_protect = 0.0;
	if (protect_logo) {
		float lx = smoothstep(0.61, 0.66, uv.x) * (1.0 - smoothstep(0.985, 1.0, uv.x));
		float ly = smoothstep(0.0, 0.02, uv.y) * (1.0 - smoothstep(0.34, 0.39, uv.y));
		logo_protect = lx * ly;
	}
	float allow_motion = 1.0 - logo_protect;

	vec2 offset = vec2(0.0);

	// 1. Left tree canopy & hanging leaves gently swaying in evening breeze
	float tree_x = smoothstep(0.03, 0.14, uv.x) * (1.0 - smoothstep(0.24, 0.35, uv.x));
	float tree_y = 1.0 - smoothstep(0.28, 0.42, uv.y);
	float tree_mask = tree_x * tree_y;
	float gust = sin(t * 1.15) * 0.65 + sin(t * 2.3 + uv.y * 9.0 + uv.x * 6.0) * 0.35;
	offset.x += tree_mask * gust * 0.0052 * wind_strength;
	offset.y += tree_mask * cos(t * 1.45 + uv.x * 10.0) * 0.0024 * wind_strength;

	// 2. Foreground grass & wildflower blades rippling in the wind
	float grass_left = (1.0 - smoothstep(0.18, 0.25, uv.x)) * smoothstep(0.64, 0.72, uv.y) * (1.0 - smoothstep(0.84, 0.94, uv.y));
	float grass_bottom_left = (1.0 - smoothstep(0.16, 0.24, uv.x)) * smoothstep(0.84, 0.90, uv.y);
	float grass_mid = smoothstep(0.31, 0.36, uv.x) * (1.0 - smoothstep(0.54, 0.64, uv.x)) * smoothstep(0.75, 0.81, uv.y) * (1.0 - smoothstep(0.92, 0.99, uv.y));
	float grass_mask = clamp(grass_left + grass_bottom_left + grass_mid, 0.0, 1.0);
	float grass_wave = sin(t * 2.1 + uv.x * 24.0 + uv.y * 8.0) * 0.65 + sin(t * 3.7 + uv.x * 42.0) * 0.35;
	offset.x += grass_mask * grass_wave * 0.0042 * wind_strength;
	offset.y += grass_mask * cos(t * 2.4 + uv.x * 20.0) * 0.0014 * wind_strength;

	// 3. Foxy subtle living idle motion (fluffy tail sway + gentle breathing)
	if (enable_foxy_motion) {
		float tail_mask = ellipse_mask(uv, vec2(0.222, 0.705), vec2(0.042, 0.052), 0.55);
		float tail_tip = clamp((0.262 - uv.x) / 0.065, 0.0, 1.0);
		float tail_sway = sin(t * 2.2) * 0.7 + sin(t * 4.4) * 0.3;
		offset.y += tail_mask * tail_tip * tail_sway * 0.0055 * wind_strength;
		offset.x += tail_mask * tail_tip * cos(t * 2.2) * 0.0022 * wind_strength;

		float foxy_upper = ellipse_mask(uv, vec2(0.275, 0.565), vec2(0.072, 0.135), 0.45);
		float breathe = sin(t * 1.65) * 0.0022;
		offset.y += foxy_upper * breathe;
	}

	// 4. Gentle twilight cloud drift shimmer in upper sky
	float sky_mask = (1.0 - smoothstep(0.36, 0.56, uv.y)) * smoothstep(0.22, 0.34, uv.x) * allow_motion;
	float cloud_n = noise(vec2(uv.x * 5.0 - t * 0.10, uv.y * 6.0 + t * 0.03)) - 0.5;
	offset.x += sky_mask * cloud_n * 0.0045 * wind_strength;
	offset.y += sky_mask * cloud_n * 0.0015 * wind_strength;

	vec2 sample_uv = clamp(uv + offset * allow_motion, vec2(0.001), vec2(0.999));
	COLOR = texture(TEXTURE, sample_uv) * v_modulate;
}
