shader_type canvas_item;

// Chất liệu giấy cổ thư sần thô (Mẫu C):
// - Nhiễu đa tầng fBm (độ loang màu giấy, gợn bột giấy, hạt sần mịn)
// - Đổ bóng nổi hạt (micro-emboss bump) theo ánh sáng xiên góc trên-trái
// - Ngả nâu ấm hữu cơ quanh rìa trang và bóng cong mềm dọc gáy sách
// - Mép giấy sờn tự nhiên (deckled edge) khử răng cưa, không có chấm tròn hay hình tròn giả

uniform vec2 page_size = vec2(688.0, 752.0);
uniform float pad_px = 8.0;
uniform float is_left = 1.0;
uniform float page_seed = 17.0;

uniform vec3 base_color : source_color = vec3(0.8706, 0.8157, 0.7098);
uniform float cloud_amp = 0.0647;
uniform float med_amp = 0.0451;
uniform float fine_amp = 0.0686;
uniform float bump_strength = 0.1569;
uniform float edge_burn = 0.1333;
uniform float edge_rough = 4.8;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash12(i);
	float b = hash12(i + vec2(1.0, 0.0));
	float c = hash12(i + vec2(0.0, 1.0));
	float d = hash12(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm2(vec2 p) {
	float s = 0.0;
	s += vnoise(p) * 0.6667;
	s += vnoise(p * 2.03 + vec2(19.7, 7.3)) * 0.3333;
	return s;
}

float fbm3(vec2 p) {
	float s = 0.0;
	s += vnoise(p) * 0.5714;
	s += vnoise(p * 2.03 + vec2(13.1, 29.4)) * 0.2857;
	s += vnoise(p * 4.12 + vec2(41.8, 11.2)) * 0.1429;
	return s;
}

float edge_jitter(float t, float lane) {
	float s = page_seed * 3.7;
	float n1 = vnoise(vec2(t * 0.045 + s, lane)) - 0.5;
	float n2 = vnoise(vec2(t * 0.19 + s * 1.7, lane + 7.1)) - 0.5;
	float n3 = vnoise(vec2(t * 0.45 + s * 2.3, lane + 19.3)) - 0.5;
	return (n1 * 1.15 + n2 * 0.55 + n3 * 0.25) * edge_rough;
}

float fine_tooth(vec2 pos, vec2 seed_off) {
	float n1 = vnoise(pos * 0.34 + seed_off) - 0.5;
	float n2 = hash12(floor(pos) + seed_off * 2.13) - 0.5;
	return n1 * 0.68 + n2 * 0.32;
}

void fragment() {
	float base_alpha = COLOR.a;
	vec2 full_size = page_size + vec2(pad_px * 2.0);
	vec2 pos = UV * full_size - vec2(pad_px);

	// Tính đường mép giấy sờn hữu cơ (deckled edge) giảm dần về phía gáy sách
	float u_x = clamp(pos.x / page_size.x, 0.0, 1.0);
	float fade_spine = is_left > 0.5 ? clamp((1.0 - u_x) * 7.0, 0.0, 1.0) : clamp(u_x * 7.0, 0.0, 1.0);
	float corner_x = min(clamp(pos.x / 18.0, 0.0, 1.0), clamp((page_size.x - pos.x) / 18.0, 0.0, 1.0));
	float corner_y = min(clamp(pos.y / 16.0, 0.0, 1.0), clamp((page_size.y - pos.y) / 16.0, 0.0, 1.0));

	float top_b = edge_jitter(pos.x, 1.3) * fade_spine * corner_x;
	float bot_b = page_size.y + edge_jitter(pos.x, 9.2) * fade_spine * corner_x;
	float left_b = edge_jitter(pos.y, 13.8) * (is_left > 0.5 ? corner_y : 0.08);
	float right_b = page_size.x + edge_jitter(pos.y, 4.7) * (is_left > 0.5 ? 0.08 : corner_y);

	float d_edge = min(min(pos.x - left_b, right_b - pos.x), min(pos.y - top_b, bot_b - pos.y));
	float edge_mask = smoothstep(-0.75, 0.75, d_edge);

	if (edge_mask <= 0.001) {
		COLOR = vec4(0.0);
	} else {
		vec2 s_low = vec2(page_seed * 1.9, page_seed * 3.1);
		vec2 s_mid = vec2(page_seed * 4.3 + 11.0, page_seed * 2.7 + 5.0);
		vec2 s_fine = vec2(page_seed * 7.1 + 31.0, page_seed * 5.3 + 17.0);

		float low = fbm3(pos * 0.007 + s_low) - 0.5;
		float mid = fbm2(pos * 0.0425 + s_mid) - 0.5;
		float mid_dx = (fbm2((pos + vec2(2.0, 0.0)) * 0.0425 + s_mid) - 0.5) - mid;
		float mid_dy = (fbm2((pos + vec2(0.0, 2.0)) * 0.0425 + s_mid) - 0.5) - mid;

		float fine = fine_tooth(pos, s_fine);
		float fine_prev = 0.5 * (fine_tooth(pos - vec2(1.0, 0.0), s_fine) + fine_tooth(pos - vec2(0.0, 1.0), s_fine));
		float bump = (fine - fine_prev) * bump_strength + (mid_dx + mid_dy) * (bump_strength * 0.65);

		// Ngả màu nâu ấm nhẹ ở rìa trang giấy (không đều tăm tắp, biến thiên theo nhiễu low)
		float edge_t = clamp(1.0 - max(d_edge, 0.0) / (46.0 + low * 28.0), 0.0, 1.0);
		float edge_dark = edge_t * edge_t * edge_burn;

		float delta = low * cloud_amp * 2.0 + mid * med_amp * 2.0 + fine * fine_amp + bump;
		vec3 col = base_color
			+ vec3(delta, delta * 0.96, delta * 0.88)
			- vec3(edge_dark * 0.72, edge_dark * 0.96, edge_dark * 1.24);

		// Bóng cong 3D mềm dọc theo gáy sách
		float dist_spine = is_left > 0.5 ? (page_size.x - pos.x) : pos.x;
		float spine_t = clamp(1.0 - max(dist_spine, 0.0) / 88.0, 0.0, 1.0);
		float spine_shade = pow(spine_t, 2.35) * (is_left > 0.5 ? 0.34 : 0.32);
		col = mix(col, vec3(0.188, 0.137, 0.086), spine_shade);

		// Viền sờn mảnh sát mép giấy giúp tách trang giấy trên cùng khỏi xấp trang dưới
		float rim = (1.0 - smoothstep(0.0, 2.2, max(d_edge, 0.0))) * 0.28;
		col = mix(col, vec3(0.372, 0.298, 0.212), rim);

		COLOR = vec4(clamp(col, 0.0, 1.0), edge_mask * base_alpha);
	}
}
