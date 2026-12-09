shader_type canvas_item;

// Hiệu ứng màn hình chiến đấu (GL Compatibility friendly):
// - Tơ nhện trắng + làm mờ rìa màn hình khi bị Nhện rừng phun tơ trúng
// - Viền đỏ nhịp tim khi máu thấp (Low-HP vignette)
// - Nháy viền đỏ + rung mờ nhẹ khi vừa trúng đòn
// - Sương độc rìa màn hình khi đứng trong vũng độc & ánh hồi máu nhẹ

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear;

uniform float web_amount : hint_range(0.0, 1.0) = 0.0;
uniform float web_blur_strength : hint_range(0.0, 1.0) = 0.0;
uniform float low_hp_amount : hint_range(0.0, 1.0) = 0.0;
uniform float low_hp_pulse_speed : hint_range(1.0, 12.0) = 4.2;
uniform float damage_flash : hint_range(0.0, 1.0) = 0.0;
uniform float poison_amount : hint_range(0.0, 1.0) = 0.0;
uniform float heal_flash : hint_range(0.0, 1.0) = 0.0;
uniform float effect_time = 0.0;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm2(vec2 p) {
	float v = 0.0;
	v += 0.65 * vnoise(p);
	v += 0.35 * vnoise(p * 2.13 + vec2(11.7, 5.3));
	return v;
}

// Tạo mạng tơ nhện tự nhiên neo tại một góc màn hình
float corner_web(vec2 uv, vec2 anchor, float aspect, float max_rad, float spokes, float ring_freq, float seed, float t) {
	vec2 d = (uv - anchor) * vec2(aspect, 1.0);
	float r = length(d);
	if (r > max_rad) {
		return 0.0;
	}
	float ang = atan(d.y, d.x);
	float n_warp = fbm2(d * 6.5 + vec2(seed * 3.1, t * 0.25)) - 0.5;
	float n_break = fbm2(d * 9.0 + vec2(seed * 7.3, -seed * 2.1));

	// Các sợi nan tỏa từ góc vào
	float spoke_arg = (ang + seed) * spokes + n_warp * 0.24;
	float spoke_wave = abs(sin(spoke_arg));
	float spoke_w = 0.022 / max(r, 0.085);
	float spoke = 1.0 - smoothstep(spoke_w * 0.40, spoke_w * 1.45, spoke_wave);
	spoke *= smoothstep(max_rad, max_rad * 0.24, r);

	// Các vòng tơ võng nhẹ nối giữa các sợi nan
	float sag = 0.028 * pow(max(clamp(spoke_wave, 0.0, 1.0), 0.0001), 0.75);
	float ring_coord = (r + sag + n_warp * 0.016) * ring_freq;
	float ring_dist = abs(fract(ring_coord) - 0.5);
	float ring = 1.0 - smoothstep(0.024, 0.072, ring_dist);
	ring *= smoothstep(max_rad * 0.92, max_rad * 0.22, r);
	ring *= smoothstep(0.24, 0.60, n_break);
	// Không vẽ vòng quá sát tâm điểm neo
	ring *= smoothstep(0.05, 0.14, r);

	// Các sợi tơ mảnh phụ lấp lánh nhẹ
	float fine_ring = 1.0 - smoothstep(0.016, 0.048, abs(fract(ring_coord * 2.0 + 0.35) - 0.5));
	fine_ring *= 0.38 * smoothstep(max_rad * 0.75, max_rad * 0.18, r) * smoothstep(0.42, 0.72, n_break);

	return clamp(max(spoke * 0.92, max(ring * 0.85, fine_ring)), 0.0, 1.0);
}

// Sợi tơ rủ nhẹ ở mép trên/dưới/trái/phải màn hình
float edge_silk_strands(vec2 uv, float aspect, float t) {
	vec2 p = uv * vec2(aspect, 1.0);
	float n1 = fbm2(p * 11.0 + vec2(t * 0.18, -t * 0.12));
	float n2 = fbm2(p * 22.0 + vec2(-t * 0.14, t * 0.20));
	float filament = 1.0 - smoothstep(0.018, 0.065, abs(n1 - 0.50));
	float filament2 = 1.0 - smoothstep(0.014, 0.052, abs(n2 - 0.52));
	float edge_x = max(smoothstep(0.22, 0.0, uv.x), smoothstep(0.78, 1.0, uv.x));
	float edge_y = max(smoothstep(0.24, 0.0, uv.y), smoothstep(0.76, 1.0, uv.y));
	float rim = clamp(max(edge_x, edge_y), 0.0, 1.0);
	return clamp((filament * 0.65 + filament2 * 0.45) * rim, 0.0, 1.0);
}

void fragment() {
	vec2 uv = UV;
	float aspect = SCREEN_PIXEL_SIZE.y / max(SCREEN_PIXEL_SIZE.x, 0.00001);

	// Khoảng cách elip từ tâm màn hình ra 4 mép (0 ở tâm, ~0.78+ ở mép, ~1.0+ ở 4 góc)
	vec2 centered = (uv - vec2(0.5)) * vec2(1.14, 1.10);
	float edge_dist = length(centered);
	float outer_rim = smoothstep(0.34, 0.86, edge_dist);
	float corner_rim = smoothstep(0.46, 0.96, edge_dist);

	// 1. Lấy màu màn hình gốc + làm mờ rìa khi bị tơ nhện hoặc vừa trúng đòn
	vec3 orig_col = texture(screen_texture, SCREEN_UV).rgb;
	float blur_mask = clamp(web_blur_strength * outer_rim + damage_flash * outer_rim * 0.40, 0.0, 1.0);
	vec3 col = orig_col;
	if (blur_mask > 0.003) {
		float rad = blur_mask * 7.5;
		vec2 px = SCREEN_PIXEL_SIZE * rad;
		vec3 acc = orig_col * 0.20;
		// 8 điểm vòng ngoài + 4 điểm vòng trong cho blur mịn, không sọc
		acc += texture(screen_texture, SCREEN_UV + vec2(px.x, 0.0)).rgb * 0.08;
		acc += texture(screen_texture, SCREEN_UV + vec2(-px.x, 0.0)).rgb * 0.08;
		acc += texture(screen_texture, SCREEN_UV + vec2(0.0, px.y)).rgb * 0.08;
		acc += texture(screen_texture, SCREEN_UV + vec2(0.0, -px.y)).rgb * 0.08;
		acc += texture(screen_texture, SCREEN_UV + vec2(px.x, px.y) * 0.707).rgb * 0.07;
		acc += texture(screen_texture, SCREEN_UV + vec2(-px.x, px.y) * 0.707).rgb * 0.07;
		acc += texture(screen_texture, SCREEN_UV + vec2(px.x, -px.y) * 0.707).rgb * 0.07;
		acc += texture(screen_texture, SCREEN_UV + vec2(-px.x, -px.y) * 0.707).rgb * 0.07;
		acc += texture(screen_texture, SCREEN_UV + vec2(px.x, px.y) * 0.36).rgb * 0.05;
		acc += texture(screen_texture, SCREEN_UV + vec2(-px.x, px.y) * 0.36).rgb * 0.05;
		acc += texture(screen_texture, SCREEN_UV + vec2(px.x, -px.y) * 0.36).rgb * 0.05;
		acc += texture(screen_texture, SCREEN_UV + vec2(-px.x, -px.y) * 0.36).rgb * 0.05;
		col = mix(orig_col, acc, clamp(blur_mask * 1.15, 0.0, 0.95));
	}

	// 2. Lớp tơ nhện trắng + sương mờ trắng quanh mép màn hình
	if (web_amount > 0.002) {
		float reach = mix(0.28, 0.66, web_amount);
		float w_tl = corner_web(uv, vec2(-0.02, -0.02), aspect, reach * 1.06, 7.0, 12.5, 0.4, effect_time);
		float w_tr = corner_web(uv, vec2(1.02, -0.02), aspect, reach * 0.96, 6.0, 11.5, 1.7, effect_time);
		float w_bl = corner_web(uv, vec2(-0.02, 1.02), aspect, reach * 0.98, 6.0, 12.0, 2.9, effect_time);
		float w_br = corner_web(uv, vec2(1.02, 1.02), aspect, reach * 1.08, 7.0, 13.0, 4.1, effect_time);
		float strands = edge_silk_strands(uv, aspect, effect_time) * 0.55;
		float web_mask = clamp(max(max(w_tl, w_tr), max(w_bl, w_br)), 0.0, 1.0);
		web_mask = clamp(max(web_mask, strands), 0.0, 1.0);

		// Sương trắng mờ nhẹ bọc theo rìa màn hình để tăng cảm giác bị dính tơ
		float frost_noise = fbm2(uv * vec2(aspect * 5.0, 5.0) + vec2(effect_time * 0.12, -effect_time * 0.08));
		float frost = outer_rim * (0.28 + 0.18 * frost_noise) * web_amount;
		col = mix(col, vec3(0.90, 0.94, 0.99), clamp(frost, 0.0, 0.45));

		// Phủ sợi tơ trắng sáng mịn
		float silk_alpha = clamp(web_mask * web_amount * 0.88, 0.0, 0.90);
		vec3 silk_col = mix(vec3(0.86, 0.91, 0.97), vec3(1.0, 1.0, 1.0), web_mask);
		col = mix(col, silk_col, silk_alpha);
	}

	// 3. Viền đỏ máu thấp nhấp nháy theo nhịp tim (Low-HP Vignette)
	if (low_hp_amount > 0.002) {
		// Nhịp tim đôi (lub-dub) tự nhiên
		float phase = fract(effect_time * (low_hp_pulse_speed * 0.24));
		float b1 = (phase - 0.16) * 11.0;
		float b2 = (phase - 0.34) * 13.0;
		float beat1 = exp(-(b1 * b1));
		float beat2 = exp(-(b2 * b2)) * 0.65;
		float heartbeat = clamp(beat1 + beat2, 0.0, 1.0);

		float vein_noise = fbm2(uv * vec2(aspect * 4.5, 4.5) + vec2(0.0, -effect_time * 0.35));
		float low_rim = smoothstep(0.36 - heartbeat * 0.07 * low_hp_amount, 0.92, edge_dist + (vein_noise - 0.5) * 0.14);
		float red_alpha = clamp(low_rim * low_hp_amount * (0.56 + 0.34 * heartbeat), 0.0, 0.78);
		vec3 blood_col = mix(vec3(0.85, 0.09, 0.09), vec3(0.45, 0.01, 0.03), corner_rim);
		col = mix(col, blood_col, red_alpha);
		// Nhấn đỏ nhẹ phần tối của rìa để tạo chiều sâu
		col += vec3(0.18, 0.01, 0.01) * low_rim * heartbeat * low_hp_amount * 0.45;
	}

	// 4. Nháy đỏ gắt tức thì khi nhân vật vừa bị đánh trúng
	if (damage_flash > 0.002) {
		float hit_rim = smoothstep(0.24, 0.88, edge_dist);
		float flash_a = clamp(hit_rim * damage_flash * 0.68 + damage_flash * 0.10, 0.0, 0.76);
		vec3 hit_col = mix(vec3(1.0, 0.22, 0.10), vec3(0.68, 0.02, 0.04), hit_rim);
		col = mix(col, hit_col, flash_a);
	}

	// 5. Sương độc tím-xanh nhẹ ở mép khi đứng trong vũng độc
	if (poison_amount > 0.002) {
		float p_noise = fbm2(uv * vec2(aspect * 4.2, 4.2) + vec2(effect_time * 0.28, effect_time * 0.42));
		float p_rim = smoothstep(0.42, 0.94, edge_dist + (p_noise - 0.5) * 0.16);
		float p_alpha = clamp(p_rim * poison_amount * 0.48, 0.0, 0.52);
		vec3 poison_col = mix(vec3(0.42, 0.18, 0.68), vec3(0.24, 0.72, 0.30), p_noise);
		col = mix(col, poison_col, p_alpha);
	}

	// 6. Ánh vàng-xanh nhẹ khi vừa được hồi máu
	if (heal_flash > 0.002) {
		float h_rim = smoothstep(0.38, 0.94, edge_dist);
		float h_alpha = clamp(h_rim * heal_flash * 0.42, 0.0, 0.45);
		vec3 heal_col = mix(vec3(0.38, 0.96, 0.58), vec3(0.95, 0.98, 0.62), h_rim);
		col = mix(col, heal_col, h_alpha);
	}

	COLOR = vec4(col, 1.0);
}
