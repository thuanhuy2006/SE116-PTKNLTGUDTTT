// Shader gồng Ki kiểu Songoku: các luồng lửa khí bốc lên liên tục theo chiều dọc,
// lõi sáng trắng nóng ở chân & viền trong, hòa dần ra sắc Ki rực rỡ và tan mượt ở ngọn lửa.
shader_type spatial;
render_mode blend_add, unshaded, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform vec4 ki_outer_color : source_color = vec4(0.20, 0.95, 0.45, 1.0);
uniform vec4 ki_core_color : source_color = vec4(0.88, 1.0, 0.95, 1.0);
uniform float alpha_strength : hint_range(0.0, 2.0) = 0.65;
uniform float emission_boost : hint_range(0.0, 4.0) = 1.45;
uniform float rise_speed : hint_range(0.5, 8.0) = 2.8;
uniform float noise_scale_u = 4.0;
uniform float noise_scale_v = 2.4;
uniform float flame_sharpness : hint_range(1.0, 4.0) = 1.85;
uniform float fresnel_power : hint_range(0.4, 5.0) = 1.75;
uniform float tier_power : hint_range(0.5, 2.0) = 1.0;
uniform float phase_offset = 0.0;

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
	v += 0.58 * vnoise(p);
	v += 0.28 * vnoise(p * 2.15 + vec2(3.7, 9.1));
	v += 0.14 * vnoise(p * 4.30 + vec2(8.3, 2.4));
	return v;
}

void vertex() {
	// Lưỡi lửa khí rung nhẹ tự nhiên khi bốc lên từ chân lên đỉnh (UV.y = 0 ở gốc -> 1 ở ngọn)
	float h = clamp(UV.y, 0.0, 1.0);
	float sway = sin(TIME * rise_speed * 2.4 + VERTEX.y * 3.8 + phase_offset) * 0.045 * h * h;
	float sway2 = cos(TIME * rise_speed * 1.9 + VERTEX.x * 4.2 - phase_offset) * 0.035 * h * h;
	VERTEX.x += NORMAL.x * sway + sway2;
	VERTEX.z += NORMAL.z * sway - sway2;
}

void fragment() {
	// UV.y = 0 ở chân đất, 1 ở đỉnh ngọn lửa
	float v = clamp(UV.y, 0.0, 1.0);
	float u_seam = abs(UV.x - 0.5) * 2.0;

	// Sóng uốn lượn nhẹ tạo dáng ngọn lửa Ki bốc thẳng
	float wave = sin(v * 6.28318 * 1.5 - TIME * rise_speed * 2.2 + phase_offset) * 0.09;
	vec2 uv1 = vec2(UV.x * noise_scale_u + wave, UV.y * noise_scale_v - TIME * rise_speed * 0.62 + phase_offset);
	vec2 uv2 = vec2(UV.x * noise_scale_u * 1.85 - wave * 0.7, UV.y * noise_scale_v * 1.6 - TIME * rise_speed * 0.95);

	float n1 = fbm(uv1);
	float n2 = fbm(uv2);
	float tongue = mix(n1, n2, 0.45);

	// Càng lên cao ngọn lửa càng vuốt nhọn thành từng dải khí sắc nét rồi tan dần
	float vertical_taper = smoothstep(0.0, 0.14, v) * (1.0 - smoothstep(0.38, 0.98, v + (1.0 - tongue) * 0.44));
	float side_soft = mix(1.0, smoothstep(1.0, 0.25, u_seam), 0.35);

	float n_dot_v = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
	// Tạo quầng sáng nổi ở rìa khối khí (kiểu aura anime bao quanh cơ thể) nhưng giữ giữa thân nhân vật thoáng sạch
	float rim = pow(clamp(1.0 - n_dot_v, 0.0, 1.0), fresnel_power);
	float flame_body = pow(clamp(tongue * 1.35 - v * 0.28, 0.0, 1.0), flame_sharpness);

	float energy_mask = flame_body * vertical_taper * side_soft * mix(0.45, 1.25, rim);
	energy_mask *= clamp(0.85 + 0.25 * tier_power, 0.85, 1.5);

	// Lõi trắng rực ở gốc và các dải khí sáng nhất, mép ngoài mang sắc Ki đặc trưng
	float hot_core = smoothstep(0.45, 0.92, energy_mask * (1.15 - v * 0.45));
	vec3 col = mix(ki_outer_color.rgb, ki_core_color.rgb, hot_core * 0.78);

	ALBEDO = col * (0.9 + emission_boost * 0.25);
	EMISSION = col * emission_boost * (0.55 + energy_mask * 0.85);
	ALPHA = clamp(energy_mask * alpha_strength, 0.0, 0.92);
}
