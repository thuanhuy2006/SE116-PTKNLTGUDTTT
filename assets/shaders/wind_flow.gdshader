// Shader gió tự nhiên dạng dải khí / lốc xoáy / vệt lướt (dùng cho mesh cong thuần thủ tục).
// Tạo các sợi gió kéo dài theo chiều dòng chảy (UV.x) với rìa hòa tan mềm, không có cạnh đa giác cứng.
shader_type spatial;
render_mode blend_mix, unshaded, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform vec4 color_core : source_color = vec4(0.97, 0.995, 1.0, 1.0);
uniform vec4 color_edge : source_color = vec4(0.58, 0.92, 0.98, 1.0);
uniform float alpha_strength : hint_range(0.0, 2.5) = 0.80;
uniform float emission_boost : hint_range(0.0, 4.0) = 1.25;
uniform vec2 scroll_speed = vec2(2.6, 0.35);
uniform vec2 noise_scale = vec2(2.6, 8.5);
uniform float threshold : hint_range(0.0, 0.9) = 0.24;
uniform float feather : hint_range(0.05, 0.9) = 0.46;
uniform vec2 edge_fade_u = vec2(0.18, 0.26);
uniform vec2 edge_fade_v = vec2(0.32, 0.32);
uniform float flutter_amp : hint_range(0.0, 0.35) = 0.04;
uniform float flutter_freq = 7.0;
uniform float time_offset = 0.0;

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

float wind_fbm(vec2 uv) {
	float v = 0.0;
	v += 0.65 * vnoise(uv);
	v += 0.35 * vnoise(uv * vec2(2.15, 2.6) + vec2(7.3, 1.9));
	return v;
}

void vertex() {
	if (flutter_amp > 0.0001) {
		float t = TIME + time_offset;
		float edge_w = sin(clamp(UV.x, 0.0, 1.0) * PI);
		float wave = sin(UV.x * flutter_freq - t * 9.5 + UV.y * 4.2);
		VERTEX += NORMAL * (wave * flutter_amp * edge_w);
	}
}

void fragment() {
	float t = TIME + time_offset;
	// Biến dạng nhẹ UV theo sóng ngang tạo cảm giác khí quyển uốn lượn tự nhiên
	vec2 flow_uv = UV * noise_scale;
	flow_uv.y += sin(UV.x * 6.28318 - t * 4.5) * 0.25;
	vec2 uv_a = flow_uv - scroll_speed * t;
	vec2 uv_b = flow_uv * vec2(1.35, 1.75) - scroll_speed * (t * 1.45) + vec2(3.7, 5.1);

	float n1 = wind_fbm(uv_a);
	float n2 = vnoise(uv_b);
	float wisp = mix(n1, n2, 0.35);

	// Thêm các sợi gió mảnh chạy dọc theo hướng thổi
	float strand = smoothstep(0.46, 0.92, vnoise(vec2(UV.x * noise_scale.x * 0.55 - t * scroll_speed.x * 1.6, UV.y * noise_scale.y * 2.2)));
	float density = clamp(wisp + strand * 0.32, 0.0, 1.0);
	float mask = smoothstep(threshold, threshold + max(feather, 0.05), density);

	// Hòa tan mềm ở hai đầu (U) và hai mép (V); đặt 0.0 để tắt fade giúp vòng/phễu 360° liền mạch
	float u_fade = (edge_fade_u.x > 0.001 ? smoothstep(0.0, edge_fade_u.x, UV.x) : 1.0)
		* (edge_fade_u.y > 0.001 ? smoothstep(1.0, 1.0 - edge_fade_u.y, UV.x) : 1.0);
	float v_fade = (edge_fade_v.x > 0.001 ? smoothstep(0.0, edge_fade_v.x, UV.y) : 1.0)
		* (edge_fade_v.y > 0.001 ? smoothstep(1.0, 1.0 - edge_fade_v.y, UV.y) : 1.0);

	float alpha = clamp(mask * u_fade * v_fade * COLOR.a * alpha_strength, 0.0, 1.0);
	float core_mix = smoothstep(0.42, 0.95, density + strand * 0.22);
	vec3 col = mix(color_edge.rgb, color_core.rgb, core_mix) * COLOR.rgb;

	ALBEDO = col;
	EMISSION = col * emission_boost * (0.55 + 0.45 * core_mix);
	ALPHA = alpha;
}
