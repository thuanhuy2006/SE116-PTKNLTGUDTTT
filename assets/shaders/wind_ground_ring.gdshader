// Vòng xoáy gió mảnh trên mặt đất (vòng hút lốc xoáy, vòng bật lướt, xung gió tròn).
// Vẽ trên PlaneMesh để không bị góc cạnh đa giác và có các tia khí xoáy vào/ra tự nhiên.
shader_type spatial;
render_mode blend_mix, unshaded, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform vec4 color_core : source_color = vec4(0.95, 0.99, 1.0, 1.0);
uniform vec4 color_edge : source_color = vec4(0.55, 0.93, 0.99, 1.0);
uniform float alpha_strength : hint_range(0.0, 2.0) = 0.65;
uniform float emission_boost : hint_range(0.0, 4.0) = 1.35;
uniform float rot_speed = 2.8;
uniform float ring_radius : hint_range(0.1, 0.98) = 0.86;
uniform float ring_width : hint_range(0.01, 0.35) = 0.065;
uniform float swirl_arms = 5.0;
uniform float swirl_twist = 5.5;
uniform float inward_scroll = 1.4;
uniform float inner_mist : hint_range(0.0, 1.0) = 0.32;
uniform float pulse_repeat : hint_range(0.0, 6.0) = 0.0;
uniform float pulse_speed : hint_range(0.0, 5.0) = 1.6;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.2);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float angle = atan(p.y, p.x);

	// Viền vòng ngoài thanh mảnh với nhiễu đứt đoạn nhẹ tự nhiên
	// (nhiễu chỉ tính ở chỗ có dùng: ngoài vòng / góc tấm phẳng alpha luôn = 0 – hình không đổi)
	float ring_dist = abs(r - ring_radius);
	float ring_noise = (r < 1.0 && (pulse_repeat > 0.05 || ring_dist < ring_width)) ? vnoise(vec2(angle * 3.0 + TIME * rot_speed, r * 6.0)) : 0.0;
	float ring_mask = smoothstep(ring_width, ring_width * 0.12, ring_dist) * mix(0.65, 1.15, ring_noise);

	// Các nhánh khí xoáy logarit hút vào tâm (hoặc bung ra ngoài nếu inward_scroll < 0)
	float spiral_phase = angle * swirl_arms + r * swirl_twist - TIME * rot_speed * 2.2;
	float spiral_wave = pow(0.5 + 0.5 * sin(spiral_phase), 2.4);
	float streak_noise = (r < 1.0 && r < max(ring_radius + 0.04, ring_radius * 0.52 + ring_width * 1.4)) ? vnoise(vec2(angle * 2.5 - TIME * 1.8, r * 7.5 + TIME * inward_scroll)) : 0.0;
	float interior_fade = smoothstep(0.04, 0.22, r) * smoothstep(ring_radius + 0.04, ring_radius * 0.45, r);
	float swirl_mask = spiral_wave * smoothstep(0.28, 0.85, streak_noise) * interior_fade * inner_mist * 2.2;

	// Vòng gió mờ thứ hai ở bán kính trung tâm
	float inner_ring = smoothstep(ring_width * 1.4, 0.0, abs(r - ring_radius * 0.52)) * 0.28 * streak_noise;

	float outer_cut = smoothstep(1.0, 0.88, r);
	float wave_pattern = ring_mask + swirl_mask + inner_ring;
	if (pulse_repeat > 0.05) {
		// Sóng aura lan tỏa lặp lại liên tục từ chân nhân vật ra ngoài và tan mượt ở viền
		float p = fract(r * pulse_repeat - TIME * pulse_speed);
		float ring_wave = smoothstep(0.0, 0.14, p) * smoothstep(0.62, 0.14, p);
		float center_birth = smoothstep(0.10, 0.28, r);
		float rim_fade = smoothstep(0.98, 0.56, r);
		float aura_ripples = ring_wave * center_birth * rim_fade * mix(0.75, 1.25, ring_noise);
		float center_glow = smoothstep(0.55, 0.12, r) * 0.22;
		wave_pattern = aura_ripples + swirl_mask * 0.55 + center_glow;
	}
	float total = clamp(wave_pattern * outer_cut, 0.0, 1.0);
	vec3 col = mix(color_edge.rgb, color_core.rgb, smoothstep(0.25, 0.88, wave_pattern));

	ALBEDO = col;
	EMISSION = col * emission_boost;
	ALPHA = total * alpha_strength;
}
