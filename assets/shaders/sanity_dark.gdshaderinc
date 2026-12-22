// Mất tỉnh táo trong sương tối (map Rừng đêm) – phần chung của sanity_dark (máy tính) và sanity_dark_lite (điện thoại).
// `mind`: 0 tỉnh · 0,5 bắt đầu choáng (3 s) · 1 sắp bị cào (6 s) · 1,5 kiệt quệ. FireflySwarm đẩy giá trị mỗi khung.
uniform float mind = 0.0;
/// Nhịp tim 0..1 (mỗi nhịp đập viền khép vào một chút)
uniform float beat = 0.0;
/// Vừa bị cào: 1 → 0
uniform float claw = 0.0;
/// Foxy trên màn hình (0..1) và tỉ lệ ngang / dọc
uniform vec2 center = vec2(0.5, 0.5);
uniform float aspect = 1.78;

float ring_noise(float a, float t) {
	// mép bóng tối lởm chởm như khói bò vào, khép kín theo góc
	return sin(a * 2.0 + t * 0.7) * 0.55 + sin(a * 5.0 - t * 1.1) * 0.3 + sin(a * 11.0 + t * 1.7) * 0.15;
}

/// Độ tối tại uv (0..1)
float darkness(vec2 uv) {
	vec2 d = (uv - center) * vec2(aspect, 1.0);
	float r = length(d);
	float a = atan(d.y, d.x);
	// tầm nhìn còn lại (theo nửa chiều cao màn hình): rộng hết khung → ~60% → ~35%
	float open = mix(1.25, 0.62, smoothstep(0.0, 1.0, mind));
	open = mix(open, 0.34, smoothstep(1.0, 1.5, mind));
	open -= beat * 0.05 * smoothstep(0.3, 1.0, mind);
	open += ring_noise(a, TIME) * mix(0.045, 0.022, smoothstep(0.8, 1.5, mind)) * smoothstep(0.1, 0.8, mind);
	float soft = mix(0.55, 0.24, clamp(mind, 0.0, 1.0));
	return smoothstep(open - soft, open + 0.06, r) * smoothstep(0.0, 0.2, mind);
}

/// Vệt móng vuốt ở rìa màn hình
float claws(vec2 uv) {
	float m = 0.0;
	for (int s = 0; s < 2; s++) {
		vec2 p = s == 0 ? uv : vec2(1.0 - uv.x, 1.0 - uv.y);
		for (int i = 0; i < 3; i++) {
			float x = 0.05 + float(i) * 0.055 + p.y * 0.16;
			float env = smoothstep(0.14 + float(i) * 0.05, 0.36, p.y) * smoothstep(0.8 - float(i) * 0.06, 0.5, p.y);   // hai đầu vót nhọn
			float w = 0.0085 * env;
			m = max(m, (1.0 - smoothstep(w * 0.3, w + 0.001, abs(p.x - x))) * smoothstep(0.0, 0.12, env));
		}
	}
	return m;
}
