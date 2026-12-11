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

// phủ `src` (màu thẳng, alpha = độ phủ) lên `dst` (màu đã nhân alpha)
vec4 over(vec4 dst, vec3 rgb, float a) {
	return vec4(rgb * a + dst.rgb * (1.0 - a), a + dst.a * (1.0 - a));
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
	// nền
	col = over(col, bg_color.rgb, bg_color.a * a * (1.0 - smoothstep(rr - aa, rr + aa, d)));
	// viền màu (tâm dải ở rr − rim / 2, dày rim) + viền tối mảnh bên trong
	float r1 = rr - rim * 0.5;
	col = over(col, accent.rgb, a * (1.0 - smoothstep(rim * 0.5 - aa, rim * 0.5 + aa, abs(d - r1))));
	float r2 = rr - rim * 1.6;
	float w2 = max(rim * 0.5, aa * 1.5) * 0.5;
	col = over(col, vec3(0.0), 0.25 * a * (1.0 - smoothstep(w2 - aa, w2 + aa, abs(d - r2))));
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
