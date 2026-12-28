shader_type spatial;
render_mode specular_schlick_ggx;

// Tượng cáo Hộ Vệ (checkpoint, dùng chung 4 map – mesh dựng bằng tools/build_checkpoint_statue.py). Một bề mặt:
// COLOR.rgb = màu đá / khăn / vàng (sRGB, đã nhân bóng khe) · UV.x = chỗ khắc phát sáng · UV.y = độ bóng.

uniform vec3 glow_color : source_color = vec3(0.20, 0.64, 1.0);
/// 0 = chưa kích hoạt (nét khắc chỉ "thở" rất nhẹ) · 1 = đang là điểm hồi sinh
uniform float power : hint_range(0.0, 1.5) = 0.0;
/// Tượng có màu tới độ cao này (m, tính từ chân bệ), phía trên còn là đá xám; ranh giới là một dải sáng.
/// -1 = xám cả tượng (chưa kích hoạt) · 10 = đủ màu
uniform float paint = 10.0;
/// Cả tượng bừng sáng một nhịp lúc lửa bùng
uniform float flash : hint_range(0.0, 1.0) = 0.0;
/// Tự sáng rất nhẹ theo màu đá để không chìm trong Rừng đêm / hang
uniform float self_light = 0.20;

varying float height;

void vertex() {
	height = VERTEX.y;
}

void fragment() {
	vec3 base = pow(COLOR.rgb, vec3(2.2));
	float mask = UV.x;
	float rim = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	rim *= rim * rim;
	float breath = 0.55 + 0.35 * sin(TIME * 2.2);
	float lit = max(breath, power * (1.25 + 0.15 * sin(TIME * 3.1)));
	// Dải sáng ở ranh giới màu, chạy từ chân lên lúc kích hoạt
	float band = exp(-pow((height - paint) * 4.5, 2.0));
	// Chưa kích hoạt: đá xám mộc, khăn / vàng chỉ còn chênh sáng tối
	float lum = dot(base, vec3(0.30, 0.50, 0.20));
	float grain = 0.5 + 0.5 * sin(height * 9.0 + sin(UV.y * 3.0 + height * 23.0));
	vec3 stone = vec3(0.90, 0.95, 1.0) * (0.17 + 0.44 * sqrt(lum)) * (0.94 + 0.06 * grain);
	float awake = smoothstep(0.06, -0.06, height - paint);
	base = mix(stone, base, awake);
	float self = mix(0.34, self_light, awake);      // đá xám dễ chìm trên nền tối (Rừng đêm, đá núi) nên tự sáng hơn
	ALBEDO = mix(base, base * 0.35, mask);
	ROUGHNESS = mix(0.86, 0.32, UV.y);
	SPECULAR = mix(0.25, 0.75, UV.y);
	// Ánh lửa hắt xuống tượng tính ngay ở đây (điện thoại mức Thấp + Vừa không có đèn điểm)
	float fire = power * 0.42 * smoothstep(-0.6, 2.9, height);
	EMISSION = base * (self + fire * vec3(0.75, 0.95, 1.1)) + glow_color * (mask * lit + rim * 0.55 * power + band * 1.6 + flash * (0.35 + rim));
}
