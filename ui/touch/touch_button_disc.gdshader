// Đĩa nút cảm ứng (TouchButton): bóng đổ, nền, viền màu, viền tối mảnh, vòng tiến độ, nhịp sáng – vẽ trong MỘT ô vuông.
// Trước 12/2026 mỗi nút vẽ 2 hình tròn + 2–4 cung chống răng cưa bằng lệnh vẽ 2D riêng (~10 lần vẽ / nút, ~124 lần vẽ cho
// cả bộ nút trên điện thoại – khung +5 ms). Ô vuông phủ tâm ± `extent` × bán kính (chừa chỗ cho nhịp sáng + vòng tiến độ).
shader_type canvas_item;

uniform float extent = 1.25;            // nửa cạnh ô vuông / bán kính nút
uniform vec4 bg_color : source_color = vec4(0.05, 0.06, 0.08, 0.45);
uniform vec4 accent : source_color = vec4(0.93, 0.74, 0.36, 1.0);
uniform float rim = 0.06;               // độ dày viền / bán kính
uniform float alpha_k = 1.0;            // mờ khi không dùng được (0,42)
uniform float press_k = 1.0;            // thu nhỏ khi đang nhấn (0,92)
uniform float glow = 0.0;               // 1 = nhịp sáng (Nộ đầy)
uniform float progress = -1.0;          // < 0: không vẽ vòng tiến độ
uniform vec4 progress_color : source_color = vec4(1.0, 0.86, 0.42, 1.0);
// 0 = nút thường · 1 = Đánh thường kiểu MOBA (vành ngoài mảnh có khía + vành kim loại + lòng phát sáng màu vũ khí)
// 2 = ô chiêu E / R (nền sẫm + quầng màu vũ khí sau biểu tượng + viền vát)
uniform int style = 0;
uniform vec4 core : source_color = vec4(0.95, 0.66, 0.23, 1.0);   // màu vũ khí (style 1, 2)
uniform vec2 aim = vec2(0.0);           // hướng đang kéo để ngắm (dài 1; 0 = không ngắm) – style 1
uniform float ripple = -1.0;            // 0..1: vòng sóng loang ra lúc nhấn; < 0: không vẽ

// phủ `src` (màu thẳng, alpha = độ phủ) lên `dst` (màu đã nhân alpha)
vec4 over(vec4 dst, vec3 rgb, float a) {
	return vec4(rgb * a + dst.rgb * (1.0 - a), a + dst.a * (1.0 - a));
}

// độ phủ dải tròn tâm `r`, nửa bề dày `w`
float ring(float d, float r, float w, float aa) {
	return 1.0 - smoothstep(w - aa, w + aa, abs(d - r));
}

// lòng nút: sẫm ở mép, sáng dần màu vũ khí vào giữa, vệt bóng mờ phía trên
vec4 core_fill(vec4 col, vec2 p, float d, float r, float k, float a, float aa) {
	float inside = 1.0 - smoothstep(r - aa, r + aa, d);
	float t = clamp(d / r, 0.0, 1.0);
	vec3 c = mix(core.rgb * k, core.rgb * 0.10 + vec3(0.02, 0.018, 0.02), smoothstep(0.0, 0.95, t));
	col = over(col, c, 0.86 * a * inside);
	float gloss = (1.0 - smoothstep(0.55, 0.95, length((p - vec2(0.0, -0.62 * r)) / vec2(1.0, 0.62) / r))) * 0.13;
	return over(col, vec3(1.0), gloss * a * inside);
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0 * extent;        // đơn vị = bán kính nút, tâm 0
	float d = length(p);
	float aa = max(fwidth(d), 1e-4);
	float rr = press_k;
	float a = alpha_k;
	vec4 col = vec4(0.0);
	if (glow > 0.5) {
		float k = 0.5 + 0.5 * sin(TIME * 4.5);
		float gr = rr * (1.12 + 0.06 * k);
		col = over(col, accent.rgb, (0.22 + 0.25 * k) * (1.0 - smoothstep(gr - aa, gr + aa, d)));
	}
	// bóng đổ (lệch xuống 5% bán kính)
	float ds = length(p - vec2(0.0, 0.05));
	col = over(col, vec3(0.0), 0.28 * a * (1.0 - smoothstep(rr - aa, rr + aa, ds)));
	float bevel = clamp(0.5 - p.y * 0.55, 0.0, 1.0);   // 1 ở đỉnh, 0 ở đáy – vành kim loại sáng trên, tối dưới
	float down = press_k < 0.99 ? 1.0 : 0.0;
	if (style == 1) {
		if (ripple >= 0.0) {
			col = over(col, core.rgb, 0.75 * (1.0 - ripple) * ring(d, mix(0.95, 1.2, ripple), 0.03, aa));
		}
		// vành ngoài: nền tối trong mờ + đường mảnh đứt ở 4 góc chéo, thay bằng 4 khía sáng
		float ang4 = abs(fract(atan(p.y, p.x) / 1.5707963) - 0.5) * 1.5707963;   // 0 ở góc chéo
		float notch = 1.0 - smoothstep(0.10, 0.13, ang4);
		col = over(col, vec3(0.02), 0.42 * a * (1.0 - smoothstep(1.0 - aa, 1.0 + aa, d)));
		col = over(col, accent.rgb, 0.55 * a * (1.0 - notch) * ring(d, 0.97, 0.010, aa));
		col = over(col, mix(accent.rgb, vec3(1.0), 0.35), a * notch * ring(d, 0.955, 0.026, aa));
		// hướng ngắm: cung sáng trên vành ngoài + mũi tên nhọn chĩa ra
		if (dot(aim, aim) > 0.25) {
			float along = dot(p, aim);
			float side = abs(dot(p, vec2(-aim.y, aim.x)));
			float arc = smoothstep(0.80, 0.86, along / max(d, 1e-4));
			col = over(col, core.rgb, arc * ring(d, 0.955, 0.035, aa));
			float tip = (1.23 - along) * 0.85 - side;            // tam giác: đỉnh ở 1,23, đáy ở 1,0
			float arrow = smoothstep(-aa, aa, tip) * smoothstep(1.0 - aa, 1.0 + aa, along);
			col = over(col, mix(core.rgb, vec3(1.0), 0.25), arrow);
		}
		// vành kim loại
		float rm = 0.83 * rr;
		col = over(col, vec3(0.03, 0.02, 0.015), a * ring(d, rm, 0.075, aa));
		col = over(col, mix(accent.rgb * 0.42, mix(accent.rgb, vec3(1.0), 0.45), bevel), a * ring(d, rm, 0.052, aa));
		// lòng nút + viền sáng trong cùng
		float ri = rm - 0.07;
		col = core_fill(col, p, d, ri, 0.78 + 0.35 * down, a, aa);
		col = over(col, core.rgb, (0.55 + 0.45 * down) * a * ring(d, ri - 0.02, 0.014, aa));
	} else if (style == 2) {
		col = core_fill(col, p, d, rr, 0.62 + 0.35 * down + 0.25 * glow, a, aa);
		col = over(col, vec3(0.03, 0.02, 0.015), a * ring(d, rr - rim * 0.75, rim * 0.95, aa));
		col = over(col, mix(accent.rgb * 0.5, mix(accent.rgb, vec3(1.0), 0.35), bevel), a * ring(d, rr - rim * 0.75, rim * 0.6, aa));
	} else {
		// Nút thường: lòng kính khói vát chiều sâu (giữ màu vàng sáng khi bg_color là active_fill),
		// bóng mờ mép trên và vành kim loại vát sáng trên – tối dưới đồng bộ với style 1 / 2.
		float inside = 1.0 - smoothstep(rr - aa, rr + aa, d);
		float luma = dot(bg_color.rgb, vec3(0.299, 0.587, 0.114));
		float t = clamp(length(p + vec2(0.18, 0.22) * rr) / max(rr * 1.15, 1e-4), 0.0, 1.0);
		vec3 bg_center = luma > 0.4 ? mix(bg_color.rgb, vec3(1.0, 0.94, 0.72), 0.16) : bg_color.rgb * 1.35 + vec3(0.06, 0.048, 0.052);
		vec3 bg_edge = luma > 0.4 ? bg_color.rgb * 0.80 : bg_color.rgb * 0.55 + vec3(0.015, 0.012, 0.016);
		vec3 c = mix(bg_center, bg_edge, smoothstep(0.0, 0.95, t));
		float bg_a = luma > 0.4 ? bg_color.a : max(bg_color.a, 0.74);
		col = over(col, c, bg_a * a * inside);
		float gloss = (1.0 - smoothstep(0.55, 0.95, length((p - vec2(0.0, -0.62 * rr)) / vec2(1.0, 0.62) / max(rr, 1e-4)))) * (luma > 0.4 ? 0.12 : 0.10);
		col = over(col, vec3(1.0), gloss * a * inside);
		float r1 = rr - rim * 0.75;
		col = over(col, vec3(0.03, 0.02, 0.015), a * ring(d, r1, rim * 0.95, aa));
		col = over(col, mix(accent.rgb * 0.5, mix(accent.rgb, vec3(1.0), 0.34), bevel), a * ring(d, r1, rim * 0.6, aa));
		float r2 = rr - rim * 1.75;
		float w2 = max(rim * 0.4, aa * 1.3) * 0.5;
		col = over(col, vec3(0.0), 0.28 * a * ring(d, r2, w2, aa));
	}
	// vòng tiến độ: nền tối cả vòng + phần đã đầy từ đỉnh theo chiều kim đồng hồ
	if (progress >= 0.0) {
		float r3 = rr + rim * 0.9;
		float w3 = rim * 0.55;
		float band = 1.0 - smoothstep(w3 - aa, w3 + aa, abs(d - r3));
		col = over(col, vec3(0.0), 0.35 * a * band);
		float ang = atan(p.x, -p.y);                // 0 ở đỉnh, tăng theo chiều kim đồng hồ
		float frac = (ang < 0.0 ? ang + 6.2831853 : ang) / 6.2831853;
		float filled = progress > 0.0 && frac <= clamp(progress, 0.0, 1.0) ? 1.0 : 0.0;
		col = over(col, progress_color.rgb, a * band * filled);
	}
	COLOR = col.a > 1e-4 ? vec4(col.rgb / col.a, col.a) : vec4(0.0);
}
