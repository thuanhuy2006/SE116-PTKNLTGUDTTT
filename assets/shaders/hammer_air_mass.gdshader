// Shader khối khí 3D đặc quánh cho cây Búa (thay vì vệt kiếm phẳng):
// Pha trộn khối khí áp suất nén (alpha mix) với rìa Fresnel phát sáng và các vân xoáy khí,
// giữ trọn sắc màu riêng biệt của Búa hoặc màu Mốc Hold (Xanh / Vàng / Đỏ) mà không bị lóa trắng như vệt Kiếm.
shader_type spatial;
render_mode blend_mix, unshaded, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform float flow_speed : hint_range(0.5, 8.0) = 3.2;
uniform vec2 noise_scale = vec2(3.6, 2.5);
uniform float rim_power : hint_range(0.4, 4.0) = 1.35;
uniform float body_density : hint_range(0.1, 1.0) = 0.78;
uniform float emission_boost : hint_range(0.0, 3.0) = 1.28;
uniform float turb_amp : hint_range(0.0, 0.12) = 0.038;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.23);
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

float fbm(vec2 p) {
	float v = 0.0;
	v += 0.62 * vnoise(p);
	v += 0.38 * vnoise(p * 2.25 + vec2(5.1, 2.7));
	return v;
}

void vertex() {
	float wake = clamp(1.0 - UV.x, 0.0, 1.0);
	float pulse = sin(UV.x * 11.0 - TIME * 12.0 + UV.y * 6.28318);
	VERTEX += NORMAL * (pulse * turb_amp * (0.35 + 0.65 * wake));
}

void fragment() {
	float t = TIME * flow_speed;
	vec2 uv_a = vec2(UV.x * noise_scale.x - t, UV.y * noise_scale.y);
	vec2 uv_b = vec2(UV.x * noise_scale.x * 1.9 - t * 1.4, UV.y * noise_scale.y * 1.6 + 2.3);

	float n1 = fbm(uv_a);
	float n2 = fbm(uv_b);
	float cloud = mix(n1, n2, 0.42);

	// Vân áp suất nén chạy theo luồng vung búa
	float pressure_band = smoothstep(0.45, 0.92, sin(UV.x * 16.0 - t * 2.4 + n1 * 3.5) * 0.5 + 0.5);
	float n_dot_v = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
	float rim = pow(clamp(1.0 - n_dot_v, 0.0, 1.0), rim_power);

	// Tăng độ đặc ở đầu khối khí phía đầu búa và tan mượt về đuôi
	float head_boost = smoothstep(0.35, 1.0, UV.x);
	float tail_fade = smoothstep(0.0, 0.22, UV.x);

	vec3 base_col = COLOR.rgb;
	vec3 deep_body = base_col * (0.42 + 0.28 * cloud);
	vec3 bright_rim = mix(base_col, vec3(1.0), 0.24 + 0.16 * head_boost);

	float rim_w = clamp(rim * 0.78 + pressure_band * 0.42 + head_boost * 0.28, 0.0, 1.0);
	vec3 final_col = mix(deep_body, bright_rim, rim_w);

	float alpha = COLOR.a * tail_fade * clamp(body_density * (0.55 + 0.55 * cloud) + rim * 0.48 + head_boost * 0.22, 0.0, 0.92);

	ALBEDO = final_col;
	EMISSION = final_col * emission_boost * (0.38 + rim_w * 0.75);
	ALPHA = alpha;
}
