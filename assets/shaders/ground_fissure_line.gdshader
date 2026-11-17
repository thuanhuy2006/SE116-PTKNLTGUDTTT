// Khe nứt mặt đất lan tiến về phía trước cho Skill E Búa (`Skill_e_hammer`), có dung nham nóng rực bên dưới.
shader_type spatial;
render_mode blend_mix, unshaded, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform float reveal : hint_range(0.0, 1.25) = 1.0;
uniform float fade_alpha : hint_range(0.0, 1.0) = 1.0;
uniform vec4 lava_outer : source_color = vec4(1.0, 0.28, 0.04, 1.0);
uniform vec4 lava_hot : source_color = vec4(1.0, 0.82, 0.25, 1.0);

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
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

float fbm(vec2 p) {
	return 0.62 * vnoise(p) + 0.38 * vnoise(p * 2.25 + vec2(5.1, 2.7));
}

void fragment() {
	// UV.y = 0 ở đầu gần Foxy (-Z cục bộ) -> 1 ở đầu xa phía trước (+Z cục bộ); UV.x = 0.5 ở trục giữa
	float along = UV.y;
	float across = (UV.x - 0.5) * 2.0; // -1 .. +1

	// Mặt nạ vết nứt lan dần từ Foxy ra trước
	float crack_front = smoothstep(reveal, max(reveal - 0.14, 0.0), along);
	float tail_fade = smoothstep(0.0, 0.06, along) * smoothstep(1.0, 0.86, along);

	// Khe nứt chính uốn lượn răng cưa dọc trục
	float zig = (fbm(vec2(along * 16.0, 1.3)) - 0.5) * 0.26;
	float dist_spine = abs(across + zig);

	// Các nhánh nứt xương cá chẽ sang 2 bên dọc đường nổ
	float branch_wave = abs(fract(along * 8.5 - abs(across) * 1.45 + fbm(vec2(along * 12.0, across * 5.0)) * 0.45) - 0.5);
	float branch_mask = smoothstep(0.085, 0.015, branch_wave) * smoothstep(0.82, 0.14, abs(across));

	float main_crack = smoothstep(0.16, 0.025, dist_spine);
	float lava_core = smoothstep(0.075, 0.008, dist_spine);
	float total_crack = clamp(max(main_crack, branch_mask * 0.85), 0.0, 1.0);

	// Vết cháy xém lún nhẹ hai bên khe nứt
	float bruise = smoothstep(0.62, 0.06, dist_spine) * 0.55;

	float lava_flow = fbm(vec2(across * 4.0, along * 10.0 - TIME * 1.6));
	float pulse = 0.82 + 0.18 * sin(TIME * 6.5 - along * 14.0);
	vec3 magma = mix(lava_outer.rgb, lava_hot.rgb, smoothstep(0.32, 0.88, lava_core + lava_flow * 0.35)) * (1.85 * pulse);

	vec3 col = mix(vec3(0.05, 0.035, 0.03), magma, clamp(total_crack * 0.88 + lava_core * 0.65, 0.0, 1.0));
	float alpha = clamp(max(bruise, total_crack * 0.96) * crack_front * tail_fade * fade_alpha, 0.0, 0.95);

	ALBEDO = col;
	ALPHA = alpha;
}
