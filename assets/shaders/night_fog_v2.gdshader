// Sương đêm (NightFog, map Rừng đêm) – bản 24/12/2026: MỘT mặt phẳng cao hơn ngọn cây. Mỗi điểm ảnh lần theo tia nhìn xuống 3 độ cao ảo (cuộn sương
// thấp / giữa / cao trôi khác hướng) nên vẫn có chiều sâu mà chỉ tô màn hình 1 lượt (trước: 3 lớp chồng nhau, 3 lỗ lệch → vòng tròn đồng tâm).
// Vùng sáng tính ở ĐỈNH lưới (khoảng cách có dấu tới mép sáng, m) rồi bẻ mép bằng nhiễu – không lặp danh sách đèn ở từng điểm ảnh.
// Không đọc bộ đệm màn hình / độ sâu (điện thoại).
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_mix;

uniform vec3 deep : source_color = vec3(0.13, 0.17, 0.27);
uniform vec3 mid : source_color = vec3(0.30, 0.36, 0.48);
uniform vec3 crest : source_color = vec3(0.55, 0.63, 0.76);
uniform vec3 warm : source_color = vec3(1.0, 0.74, 0.38);
uniform vec3 moon : source_color = vec3(0.95, 0.86, 1.0);   // quanh lỗ sáng ánh trăng (holes[i].w cộng thêm 1)
uniform float fade = 1.0;
uniform float density = 1.0;
uniform float rough = 0.35;     // 0,35 = êm (đang dùng), 1 = cuộn dữ như mây giông
uniform float thin = 0.10;      // chỗ sương thưa hở bao nhiêu
uniform float glow_len = 1.9;   // ánh vàng ngấm vào sương bao xa (m)
uniform vec4 rect = vec4(0.0, 0.0, 10.0, 10.0);
uniform float edge = 4.0;
uniform float north_pad = 3.0;  // sương tràn quá mép bắc chừng này (m)
uniform float ground_y = 1.0;
// Sương tràn ra từ một chỗ (trận Bướm đêm): chỉ có trong bán kính `spread` m quanh `spread_c`; mặc định rất lớn = phủ hết như thường
uniform float spread = 9999.0;
uniform vec2 spread_c = vec2(0.0);

// Sóng sương (FogWave): bị hút quang trong wave_suck giây trước mặt sóng (x = fronts[i], chạy về tây). wave_on 0 = sương thường
uniform float wave_on = 0.0;
uniform float wave_base = 0.0;
uniform float wave_speed = 10.0;
uniform float wave_suck = 2.0;
uniform float wave_edge = 0.5;
uniform float fronts[4];
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform int hole_count = 0;
uniform vec4 holes[64];

varying vec2 g;       // điểm mặt đất sau điểm ảnh này
varying vec2 slope;   // dời bao nhiêu mét ngang khi cao thêm 1 m
varying vec3 sd;      // x = trong vùng sáng bao sâu (m, âm = ngoài), y = độ mạnh, z = phần ánh trăng

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 dir = w - CAMERA_POSITION_WORLD;
	slope = dir.xz / min(dir.y, -0.05);
	g = w.xz + slope * (ground_y - w.y);
	float acc = 0.0;
	float wsum = 0.0;
	float msum = 0.0;
	for (int i = 0; i < hole_count; i++) {
		vec4 h = holes[i];
		float s = h.z - length(g - h.xy);
		float e = exp(clamp(s, -9.0, 9.0) * 1.6);
		float mn = step(1.5, h.w);
		acc += e;
		wsum += e * (h.w - mn);
		msum += e * mn;
	}
	sd = vec3(log(max(acc, 1e-6)) / 1.6, wsum / max(acc, 1e-6), msum / max(acc, 1e-6));
}

void fragment() {
	vec2 p0 = g + slope * 0.8;
	vec2 p1 = g + slope * 3.0;
	vec2 p2 = g + slope * 7.0;
	vec2 warp = texture(noise_tex, p1 * 0.012 + TIME * vec2(0.004, 0.006)).rg - 0.5;
	warp *= rough;
	float a = texture(noise_tex, p0 * 0.034 + warp * 0.30 + TIME * vec2(0.010, 0.004)).r;
	float b = texture(noise_tex, p1 * 0.055 + warp * 0.45 - TIME * vec2(0.013, 0.006)).r;
	float c = texture(noise_tex, p2 * 0.024 + warp * 0.20 + TIME * vec2(0.006, -0.012)).r;
	float b2 = texture(noise_tex, (p1 + vec2(-0.9, -0.9)) * 0.055 + warp * 0.45 - TIME * vec2(0.013, 0.006)).r;
	float body = smoothstep(0.25, 0.78, a * 0.45 + b * 0.35 + c * 0.35);
	float lit = clamp((b - b2) * 3.2, -0.6, 0.8);                 // sườn cuộn sương quay về phía trăng
	body = mix(0.62, body, rough);
	lit *= rough;
	vec3 col = mix(deep, mid, body);
	col = mix(col, crest, clamp(smoothstep(0.55, 1.0, body) * 0.45 + lit * 0.35 * body, 0.0, 0.8));
	float dens = 1.0 - thin * (1.0 - body);
	// mép ánh sáng lồi lõm theo cuộn sương
	// (giữa vùng sáng thì thôi – ánh sáng yếu mà sương cứ tràn vào là che mất Foxy)
	float s = sd.x + ((b - 0.5) * 2.4 + (a - 0.5) * 1.4) * mix(0.7, 1.0, rough) * smoothstep(1.5, -0.2, sd.x);
	float open = smoothstep(-0.7, 1.0, s) * sd.y;
	float scatter = exp(-max(-s, 0.0) / glow_len) * (1.0 - open * 0.55) * sd.y;
	col = mix(col, col * 0.35 + mix(warm, moon, sd.z) * (0.36 + 0.34 * body), clamp(scatter * 0.72, 0.0, 1.0));
	// trong vùng sáng vẫn vương vài sợi sương mỏng
	float veil = smoothstep(0.55, 0.85, b) * 0.22 * (1.0 - smoothstep(0.5, 3.5, s));
	float alpha = mix(dens * density, veil, open);
	if (wave_on > 0.5) {
		float clr = 0.0;
		for (int i = 0; i < 4; i++) {
			float tau = (fronts[i] - g.x + (b - 0.5) * 4.0) / wave_speed;
			clr = max(clr, (1.0 - smoothstep(wave_suck, wave_suck + wave_edge, tau)) * smoothstep(-0.25, 0.0, tau));
		}
		alpha *= max(wave_base * smoothstep(0.3, 0.8, body), 1.0 - clr);
	}
	vec2 e2 = min(g - rect.xy + vec2(0.0, north_pad), rect.zw - g);
	alpha *= smoothstep(0.0, edge, min(e2.x, e2.y) + (c - 0.5) * 3.0);
	alpha *= 1.0 - smoothstep(spread - 4.0, spread, distance(g, spread_c) + (b - 0.5) * 5.0);
	ALBEDO = col;
	ALPHA = clamp(alpha * fade, 0.0, 1.0);
}
