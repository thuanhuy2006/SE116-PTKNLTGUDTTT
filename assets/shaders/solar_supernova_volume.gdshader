shader_type spatial;
render_mode blend_add, unshaded, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

// Khối / Khung Ánh Sáng 360° liền mạch của Quang Pháo Mặt Trời.
// UV.x = khoảng cách chuẩn hóa từ tâm (0..1), UV.y = tọa độ chảy góc/chiều cao,
// COLOR.a = trọng số lớp (sàn / tầng trung / mái / vách mép bóng đổ).

uniform vec4 core_color : source_color = vec4(1.0, 0.96, 0.74, 1.0);
uniform vec4 mid_color : source_color = vec4(1.0, 0.56, 0.12, 1.0);
uniform vec4 outer_color : source_color = vec4(0.95, 0.22, 0.04, 1.0);
uniform float intensity : hint_range(0.2, 6.0) = 1.35;
uniform float fade_alpha : hint_range(0.0, 1.0) = 1.0;
uniform float scroll_speed : hint_range(0.5, 10.0) = 3.8;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.5);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

void fragment() {
	float r = UV.x;
	float flow_a = vnoise(vec2(r * 7.5 - TIME * scroll_speed, UV.y * 14.0));
	float flow_b = vnoise(vec2(r * 13.0 - TIME * scroll_speed * 1.4, UV.y * 22.0 + 3.1));
	float plasma = mix(flow_a, flow_b, 0.45);

	float center_hot = pow(max(0.0, 1.0 - r * 0.95), 1.4);
	float pulse = 0.86 + 0.14 * sin(TIME * 11.0 - r * 8.0);

	vec3 col = mix(outer_color.rgb, mid_color.rgb, clamp(0.35 + plasma * 0.65, 0.0, 1.0));
	col = mix(col, core_color.rgb, clamp(center_hot * 0.85 + smoothstep(0.58, 0.95, plasma) * 0.45, 0.0, 1.0));

	float edge_falloff = 1.0 - smoothstep(0.86, 1.0, r) * 0.35;
	float alpha = COLOR.a * (0.62 + 0.38 * plasma) * edge_falloff * pulse * fade_alpha;
	ALBEDO = col * intensity * (0.78 + 0.42 * plasma);
	ALPHA = clamp(alpha, 0.0, 0.92);
}
