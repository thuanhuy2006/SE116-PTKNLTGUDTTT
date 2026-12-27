// Mất tỉnh táo trong sương tối (map Rừng đêm) – phần chung của sanity_dark (máy tính) và sanity_dark_lite (điện thoại).
// `mind`: 0 tỉnh · 0,5 bắt đầu choáng (3 s) · 1 bắt đầu mất máu (6 s) · 1,5 kiệt quệ. FireflySwarm đẩy giá trị mỗi khung.
uniform float mind = 0.0;
/// Nhịp tim 0..1 (mỗi nhịp đập viền khép vào một chút)
uniform float beat = 0.0;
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
	// tầm nhìn còn lại (theo nửa chiều cao màn hình): rộng hết khung → ~80% → ~70% – vẫn thấy nấm / đèn mà chạy về
	float open = mix(1.25, 0.86, smoothstep(0.0, 1.0, mind));
	open = mix(open, 0.74, smoothstep(1.0, 1.5, mind));
	open -= beat * 0.06 * smoothstep(0.3, 1.0, mind);
	open += ring_noise(a, TIME) * mix(0.045, 0.022, smoothstep(0.8, 1.5, mind)) * smoothstep(0.1, 0.8, mind);
	float soft = mix(0.55, 0.42, clamp(mind, 0.0, 1.0));
	return 0.93 * smoothstep(open - soft, open + 0.12, r) * smoothstep(0.0, 0.2, mind);
}
