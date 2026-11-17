// Hố nứt lún mặt đất theo 3 mốc tụ lực của Búa (Mốc 1 nhẹ, Mốc 2 vừa vàng, Mốc 3 sâu nứt dung nham đỏ).
// Tạo giả lập độ lõm/lún xuống ở tâm bằng tối bóng lòng hố + gờ sáng vát cạnh, kết hợp mạng lưới vết nứt răng cưa.
shader_type spatial;
render_mode blend_mix, unshaded, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform float depth_strength : hint_range(0.0, 1.2) = 0.72;
uniform float crack_reach : hint_range(0.2, 0.98) = 0.85;
uniform float crack_arms = 9.0;
uniform float crack_width : hint_range(0.005, 0.12) = 0.038;
uniform vec4 glow_color : source_color = vec4(1.0, 0.78, 0.18, 1.0);
uniform vec4 lava_core_color : source_color = vec4(0.95, 0.12, 0.02, 1.0);
uniform vec4 lava_hot_color : source_color = vec4(1.0, 0.42, 0.05, 1.0);
uniform float glow_strength : hint_range(0.0, 3.0) = 0.75;
uniform float lava_amount : hint_range(0.0, 1.0) = 0.0;
uniform float fade_alpha : hint_range(0.0, 1.0) = 1.0;
uniform float seed = 1.7;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7) + seed);
	p += dot(p, p + 41.3);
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
	float v = 0.0;
	v += 0.62 * vnoise(p);
	v += 0.38 * vnoise(p * 2.35 + vec2(4.2, 7.8));
	return v;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float ang = atan(p.y, p.x);

	// Làm mép hố lún răng cưa hữu cơ thay vì hình tròn trơn
	float edge_jagged = (fbm(p * 4.5 + vec2(seed)) - 0.5) * 0.18;
	float r_jagged = r + edge_jagged;

	// 1. Giả lập hố bị lún xuống: lòng hố tối sẫm + vành gờ sáng tạo cảm giác lõm 3D
	float rim_pos = crack_reach * 0.62;
	float pit_mask = smoothstep(rim_pos + 0.06, rim_pos * 0.25, r_jagged);
	// Tạo chiều sâu hướng ánh sáng nghiêng (trên-trái sáng nhẹ ở thành đối diện để mắt nhận ra độ lõm)
	vec2 p_dir = r > 0.001 ? (p / r) : vec2(0.0);
	float bevel_dir = dot(p_dir, normalize(vec2(-0.55, -0.82)));
	float sunken_rim = exp(-pow((r_jagged - rim_pos) / 0.085, 2.0));
	float rim_light = smoothstep(-0.3, 0.9, bevel_dir) * sunken_rim;

	// 2. Vết nứt hướng tâm zíc-zắc + vết nứt nhánh nối ngang
	float zig = (fbm(vec2(r * 7.5 + seed, ang * 2.0)) - 0.5) * 0.42;
	float arm_coord = (ang + zig) * crack_arms;
	float spoke_dist = abs(fract(arm_coord / 6.2831853 + 0.5) - 0.5) * (6.2831853 / max(crack_arms, 1.0)) * max(r, 0.12);

	// Thêm vòng nứt gãy đồng tâm zíc-zắc bên trong & rìa
	float ring_noise = fbm(p * 6.2 + vec2(seed * 2.1, -seed));
	float concentric_1 = abs(r_jagged - rim_pos * 0.72 + (ring_noise - 0.5) * 0.12);
	float concentric_2 = abs(r_jagged - rim_pos * 0.42 + (ring_noise - 0.5) * 0.09);

	float reach_fade = smoothstep(crack_reach, crack_reach * 0.45, r_jagged);
	float w_main = crack_width * mix(1.35, 0.45, clamp(r / max(crack_reach, 0.1), 0.0, 1.0));
	float spoke_crack = smoothstep(w_main, w_main * 0.16, spoke_dist) * reach_fade;
	float sub_crack = smoothstep(w_main * 0.78, w_main * 0.14, min(concentric_1, concentric_2)) * smoothstep(crack_reach * 0.9, 0.25, r_jagged);
	// Nứt phụ li ti giữa các mảng đất
	float micro_f = abs(fbm(p * 11.5 + vec2(seed * 3.1)) - 0.5) * 2.0;
	float micro_crack = smoothstep(0.085 * clamp(depth_strength, 0.4, 1.1), 0.012, micro_f) * reach_fade * 0.75;

	float fissure = clamp(max(spoke_crack, max(sub_crack, micro_crack)), 0.0, 1.0);
	float core_vein = clamp(max(
		smoothstep(w_main * 0.55, w_main * 0.05, spoke_dist),
		smoothstep(w_main * 0.45, w_main * 0.05, min(concentric_1, concentric_2))
	) * reach_fade, 0.0, 1.0);

	// 3. Màu đất nứt tối + vệt nung đỏ dung nham ở mốc cao
	vec3 pit_dark = vec3(0.06, 0.05, 0.045);
	vec3 rim_earth = vec3(0.46, 0.37, 0.28);
	vec3 base_col = mix(pit_dark, rim_earth, rim_light * 0.75);

	// Ánh phát sáng theo mốc Aura + dung nham đỏ sôi nhẹ bên dưới các khe nứt lớn
	float lava_pulse = 0.82 + 0.18 * sin(TIME * 5.2 + r * 6.0 - ring_noise * 5.0);
	float magma_flow = fbm(p * 5.5 - vec2(0.0, TIME * 0.65));
	vec3 magma_col = mix(lava_core_color.rgb, lava_hot_color.rgb, smoothstep(0.42, 0.92, core_vein * 0.65 + magma_flow * 0.45));

	vec3 crack_glow = glow_color.rgb * glow_strength * (0.45 + 0.75 * core_vein);
	vec3 final_lava = magma_col * (1.15 * lava_pulse * lava_amount * (0.28 + 0.72 * core_vein));

	vec3 col = mix(base_col, vec3(0.03, 0.018, 0.015), fissure * 0.72);
	col = mix(col, crack_glow, clamp(core_vein * (0.45 + 0.45 * glow_strength), 0.0, 0.92));
	col += final_lava * fissure;
	// Hắt đỏ thẫm nhẹ dưới lòng hố dung nham ở mốc 3
	col += lava_core_color.rgb * (0.22 * lava_amount * pit_mask * lava_pulse);

	float outer_fade = smoothstep(0.95, crack_reach * 0.56, r);
	float alpha_basin = pit_mask * (0.38 + 0.44 * depth_strength);
	float alpha_rim = sunken_rim * (0.26 * depth_strength);
	float alpha_cracks = fissure * (0.72 + 0.28 * depth_strength);

	float total_alpha = clamp(max(alpha_basin + alpha_rim, alpha_cracks) * outer_fade * fade_alpha, 0.0, 0.96);

	ALBEDO = col;
	ALPHA = total_alpha;
}
