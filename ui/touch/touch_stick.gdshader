// Joystick ảo (TouchStick): đế kính khói espresso-đồng, vành kim loại vát sáng trên – tối dưới,
// 4 mũi chỉ hướng N/E/S/W và núm đồng-vàng vát cầu – vẽ trong MỘT ô vuông đồng bộ với TouchButton.
shader_type canvas_item;

uniform float extent = 1.25;
uniform vec4 rim_color : source_color = vec4(0.93, 0.74, 0.36, 1.0);
uniform vec4 fill_color : source_color = vec4(0.08, 0.065, 0.08, 0.64);
uniform vec4 knob_color : source_color = vec4(0.54, 0.38, 0.15, 0.96);
uniform float knob_ratio = 0.40;
uniform vec2 knob_pos = vec2(0.0);
uniform float active_k = 0.0;

// Phủ `src` (màu thẳng, alpha = độ phủ) lên `dst` (màu đã nhân alpha)
vec4 over(vec4 dst, vec3 rgb, float a) {
	float ca = clamp(a, 0.0, 1.0);
	return vec4(rgb * ca + dst.rgb * (1.0 - ca), ca + dst.a * (1.0 - ca));
}

// Độ phủ dải tròn tâm `r`, nửa bề dày `w`
float ring(float d, float r, float w, float aa) {
	return 1.0 - smoothstep(w - aa, w + aa, abs(d - r));
}

// Khoảng cách có dấu tới tam giác cân hướng ra trục +X: mũi ở `u_tip`, đáy ở `u_base`, nửa bề ngang `half_w`
float tri_mask(vec2 local, float u_base, float u_tip, float half_w, float aa) {
	float len = max(u_tip - u_base, 1e-4);
	float t = (local.x - u_base) / len;
	float w = half_w * (1.0 - t);
	float m_side = 1.0 - smoothstep(w - aa, w + aa, abs(local.y));
	float m_base = smoothstep(u_base - aa, u_base + aa, local.x);
	float m_tip = 1.0 - smoothstep(u_tip - aa, u_tip + aa, local.x);
	return m_side * m_base * m_tip;
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0 * extent;
	float d = length(p);
	float aa = max(fwidth(d), 1e-4);
	float a = mix(0.88, 1.0, active_k);
	float kl = length(knob_pos);
	vec2 kdir = kl > 1e-4 ? knob_pos / kl : vec2(0.0);
	vec4 col = vec4(0.0);

	// Quầng sáng vàng cổ quanh đế (đậm hơn khi đang giữ joystick)
	float halo_r = mix(1.10, 1.18, active_k);
	float halo = (1.0 - smoothstep(0.86, halo_r, d)) * mix(0.14, 0.30, active_k);
	col = over(col, rim_color.rgb, halo);

	// Bóng đổ dưới đế
	float ds = length(p - vec2(0.0, 0.055));
	col = over(col, vec3(0.0), 0.38 * a * (1.0 - smoothstep(0.96 - aa, 1.02 + aa, ds)));

	// Lòng đế kính khói espresso-đồng vát chiều sâu
	float well_r = 0.96;
	float inside = 1.0 - smoothstep(well_r - aa, well_r + aa, d);
	float t_well = clamp(length(p + vec2(0.20, 0.24)) / 1.25, 0.0, 1.0);
	vec3 well_hi = fill_color.rgb * 1.45 + vec3(0.09, 0.072, 0.058);
	vec3 well_lo = fill_color.rgb * 0.45 + vec3(0.015, 0.012, 0.016);
	vec3 well_col = mix(well_hi, well_lo, smoothstep(0.0, 0.92, t_well));
	float vig = smoothstep(0.62, 0.96, d);
	well_col = mix(well_col, vec3(0.02, 0.015, 0.018), 0.48 * vig);
	float well_a = mix(fill_color.a, min(fill_color.a + 0.16, 0.88), active_k);
	col = over(col, well_col, well_a * inside);

	// Bóng kính mờ phía trên trong lòng đế
	float gloss = (1.0 - smoothstep(0.55, 0.96, length((p - vec2(0.0, -0.58)) / vec2(0.96, 0.56)))) * 0.09;
	col = over(col, vec3(1.0, 0.96, 0.86), gloss * a * inside);

	// Vòng la bàn khắc chìm bên trong
	col = over(col, vec3(0.02, 0.015, 0.01), 0.36 * a * ring(d, 0.78, 0.018, aa));
	col = over(col, rim_color.rgb, 0.28 * a * ring(d, 0.78, 0.008, aa));

	// 4 mũi chỉ hướng N/E/S/W có viền khắc tối và bắt sáng theo hướng kéo
	vec2 dirs[4];
	dirs[0] = vec2(1.0, 0.0);
	dirs[1] = vec2(-1.0, 0.0);
	dirs[2] = vec2(0.0, 1.0);
	dirs[3] = vec2(0.0, -1.0);
	for (int i = 0; i < 4; i++) {
		vec2 dir = dirs[i];
		vec2 local = vec2(dot(p, dir), dot(p, vec2(-dir.y, dir.x)));
		float outer_m = tri_mask(local, 0.715, 0.885, 0.082, aa);
		float inner_m = tri_mask(local, 0.73, 0.87, 0.068, aa);
		float hit_k = kl > 0.15 ? smoothstep(0.2, 0.95, dot(dir, kdir)) : 0.0;
		vec3 arr_col = mix(rim_color.rgb * 0.88, mix(rim_color.rgb, vec3(1.0, 0.96, 0.80), 0.55), hit_k);
		col = over(col, vec3(0.04, 0.028, 0.018), 0.65 * a * outer_m);
		col = over(col, arr_col, mix(0.72, 1.0, hit_k) * a * inner_m);
	}

	// Vành ngoài kim loại vàng vát sáng trên – tối dưới (khớp TouchButton style 1 / 2)
	float rm = 0.945;
	float bevel = clamp(0.5 - p.y * 0.55, 0.0, 1.0);
	col = over(col, vec3(0.03, 0.02, 0.015), a * ring(d, rm, 0.055, aa));
	vec3 rim_shade = mix(rim_color.rgb * 0.44, mix(rim_color.rgb, vec3(1.0, 0.96, 0.84), 0.42), bevel);
	col = over(col, rim_shade, a * ring(d, rm, 0.034, aa));
	col = over(col, vec3(1.0, 0.95, 0.78), 0.32 * a * ring(d, rm - 0.028, 0.008, aa) * bevel);

	// Cung sáng chỉ hướng trên vành ngoài khi kéo lệch
	if (kl > 0.15) {
		float arc = smoothstep(0.72, 0.92, dot(p, kdir) / max(d, 1e-4)) * smoothstep(0.15, 0.45, kl);
		col = over(col, mix(rim_color.rgb, vec3(1.0, 0.95, 0.76), 0.45), 0.92 * arc * ring(d, rm, 0.028, aa));
	}

	// Núm đồng-vàng vát cầu
	float kr = knob_ratio;
	vec2 kc = knob_pos * (1.0 - kr * 0.6);
	vec2 kp = p - kc;
	float kd = length(kp);
	float k_bevel = clamp(0.5 - kp.y / max(kr, 1e-4) * 0.55, 0.0, 1.0);

	// Bóng đổ của núm lên mặt đế
	float k_shadow = length(kp - vec2(0.0, kr * 0.14));
	col = over(col, vec3(0.0), 0.52 * a * (1.0 - smoothstep(kr * 0.82, kr * 1.16, k_shadow)));

	// Vỏ tối và vành cổ vàng của núm
	float k_inside = 1.0 - smoothstep(kr - aa, kr + aa, kd);
	col = over(col, vec3(0.05, 0.03, 0.015), a * k_inside);
	vec3 k_collar = mix(vec3(0.37, 0.24, 0.09), vec3(0.99, 0.89, 0.62), k_bevel);
	col = over(col, k_collar, a * ring(kd, kr * 0.92, kr * 0.085, aa));

	// Mặt cầu kim loại đồng-vàng
	float cap_r = kr * 0.85;
	float cap_m = 1.0 - smoothstep(cap_r - aa, cap_r + aa, kd);
	vec2 light_off = kp - vec2(-kr * 0.24, -kr * 0.28);
	float t_dome = clamp(length(light_off) / max(cap_r * 1.45, 1e-4), 0.0, 1.0);
	vec3 dome_hi = vec3(0.945, 0.812, 0.478);
	vec3 dome_mid = knob_color.rgb;
	vec3 dome_lo = knob_color.rgb * 0.36 + vec3(0.08, 0.045, 0.015);
	vec3 dome = t_dome < 0.55 ? mix(dome_hi, dome_mid, t_dome / 0.55) : mix(dome_mid, dome_lo, (t_dome - 0.55) / 0.45);
	col = over(col, dome, a * cap_m);

	// Rãnh tiện đồng tâm trên mặt núm
	col = over(col, vec3(0.16, 0.10, 0.03), 0.32 * a * ring(kd, kr * 0.56, kr * 0.025, aa));
	col = over(col, vec3(1.0, 0.92, 0.70), 0.22 * a * ring(kd, kr * 0.52, kr * 0.018, aa) * k_bevel);

	// Điểm phản chiếu sắc nét ở góc trên-trái núm
	float spec = 1.0 - smoothstep(0.0, kr * 0.32, length(kp - vec2(-kr * 0.26, -kr * 0.30)));
	col = over(col, vec3(1.0, 0.98, 0.90), 0.34 * a * spec * cap_m);

	COLOR = col.a > 1e-4 ? vec4(col.rgb / col.a, col.a) : vec4(0.0);
}
