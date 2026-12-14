shader_type canvas_item;
render_mode blend_premul_alpha, unshaded;

// Bản nhẹ của `screen_vfx_overlay` cho điện thoại (12/2026): cùng tên tham số, KHÔNG đọc lại ảnh màn hình – WebGL trên
// điện thoại phải chép cả khung hình + chờ GPU mỗi khung (đo: máu thấp / trúng đòn thêm ~6 ms mỗi khung, số khung chậm
// gấp đôi). Viền đỏ / độc / hồi máu tính ở ĐỈNH của một lưới thưa rồi nội suy (`CombatFeelVfx._overlay_grid`), chồng lên
// hình bằng alpha; tơ nhện vẽ ở điểm ảnh, chỉ góc gần nhất. Bỏ phần làm mờ rìa.
// Sửa màu / nhịp ở bản đầy đủ thì sửa cả ở đây.

uniform float web_amount : hint_range(0.0, 1.0) = 0.0;
uniform float web_blur_strength : hint_range(0.0, 1.0) = 0.0;
uniform float low_hp_amount : hint_range(0.0, 1.0) = 0.0;
uniform float low_hp_pulse_speed : hint_range(1.0, 12.0) = 4.2;
uniform float damage_flash : hint_range(0.0, 1.0) = 0.0;
uniform float poison_amount : hint_range(0.0, 1.0) = 0.0;
uniform float heal_flash : hint_range(0.0, 1.0) = 0.0;
uniform float effect_time = 0.0;

varying vec4 v_over;   // rgb đã nhân alpha, a = độ phủ

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x), mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x), u.y);
}

// Chồng thêm một lớp màu (alpha thường) lên phần đã có
vec4 over(vec4 base, vec3 col, float a) {
	return vec4(base.rgb * (1.0 - a) + col * a, base.a * (1.0 - a) + a);
}

void vertex() {
	vec2 uv = UV;
	vec4 o = vec4(0.0);
	float edge_dist = length((uv - vec2(0.5)) * vec2(1.14, 1.10));
	float corner_rim = smoothstep(0.46, 0.96, edge_dist);
	if (web_amount > 0.002) {
		float outer_rim = smoothstep(0.34, 0.86, edge_dist);
		o = over(o, vec3(0.90, 0.94, 0.99), clamp(outer_rim * 0.37 * web_amount, 0.0, 0.45));
	}
	if (low_hp_amount > 0.002) {
		float phase = fract(effect_time * (low_hp_pulse_speed * 0.24));
		float b1 = (phase - 0.16) * 11.0;
		float b2 = (phase - 0.34) * 13.0;
		float heartbeat = clamp(exp(-(b1 * b1)) + exp(-(b2 * b2)) * 0.65, 0.0, 1.0);
		float vein = vnoise(uv * vec2(8.0, 4.5) + vec2(0.0, -effect_time * 0.35));
		float low_rim = smoothstep(0.36 - heartbeat * 0.07 * low_hp_amount, 0.92, edge_dist + (vein - 0.5) * 0.14);
		o = over(o, mix(vec3(0.85, 0.09, 0.09), vec3(0.45, 0.01, 0.03), corner_rim),
				clamp(low_rim * low_hp_amount * (0.56 + 0.34 * heartbeat), 0.0, 0.78));
		o.rgb += vec3(0.18, 0.01, 0.01) * low_rim * heartbeat * low_hp_amount * 0.45;
	}
	if (damage_flash > 0.002) {
		float hit_rim = smoothstep(0.24, 0.88, edge_dist);
		o = over(o, mix(vec3(1.0, 0.22, 0.10), vec3(0.68, 0.02, 0.04), hit_rim),
				clamp(hit_rim * damage_flash * 0.68 + damage_flash * 0.10, 0.0, 0.76));
	}
	if (poison_amount > 0.002) {
		float p_noise = vnoise(uv * vec2(7.5, 4.2) + vec2(effect_time * 0.28, effect_time * 0.42));
		float p_rim = smoothstep(0.42, 0.94, edge_dist + (p_noise - 0.5) * 0.16);
		o = over(o, mix(vec3(0.42, 0.18, 0.68), vec3(0.24, 0.72, 0.30), p_noise), clamp(p_rim * poison_amount * 0.48, 0.0, 0.52));
	}
	if (heal_flash > 0.002) {
		float h_rim = smoothstep(0.38, 0.94, edge_dist);
		o = over(o, mix(vec3(0.38, 0.96, 0.58), vec3(0.95, 0.98, 0.62), h_rim), clamp(h_rim * heal_flash * 0.42, 0.0, 0.45));
	}
	v_over = o;
}

// Mạng tơ neo ở góc màn hình gần nhất (nan tỏa + vòng tơ võng)
float web_mask(vec2 uv, float aspect, float reach) {
	vec2 q = vec2(uv.x < 0.5 ? uv.x : 1.0 - uv.x, uv.y < 0.5 ? uv.y : 1.0 - uv.y);
	float seed = (uv.x < 0.5 ? 0.4 : 1.7) + (uv.y < 0.5 ? 0.0 : 2.5);
	vec2 d = (q + vec2(0.02)) * vec2(aspect, 1.0);
	float r = length(d);
	if (r > reach) {
		return 0.0;
	}
	float n = vnoise(d * 9.0 + vec2(seed * 7.3, -seed * 2.1));
	float wave = abs(sin((atan(d.y, d.x) + seed) * 7.0 + (n - 0.5) * 0.24));
	float w = 0.022 / max(r, 0.085);
	float spoke = (1.0 - smoothstep(w * 0.40, w * 1.45, wave)) * smoothstep(reach, reach * 0.24, r);
	float ring_d = abs(fract((r + 0.028 * sqrt(wave) + (n - 0.5) * 0.016) * 12.3) - 0.5);
	float ring = (1.0 - smoothstep(0.024, 0.072, ring_d)) * smoothstep(reach * 0.92, reach * 0.22, r)
			* smoothstep(0.24, 0.60, n) * smoothstep(0.05, 0.14, r);
	return clamp(max(spoke * 0.92, ring * 0.85), 0.0, 1.0);
}

void fragment() {
	vec4 o = v_over;
	if (web_amount > 0.002) {
		float aspect = SCREEN_PIXEL_SIZE.y / max(SCREEN_PIXEL_SIZE.x, 0.00001);
		float m = web_mask(UV, aspect, mix(0.28, 0.66, web_amount));
		o = over(o, mix(vec3(0.86, 0.91, 0.97), vec3(1.0), m), clamp(m * web_amount * 0.88, 0.0, 0.90));
	}
	COLOR = o;
}
