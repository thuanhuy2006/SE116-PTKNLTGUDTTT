shader_type canvas_item;
render_mode blend_add;

// Hào quang nền đặt PHÍA SAU lớp đổ màu và khung HUD cáo ngang 8 tinh thể (GL Compatibility):
// - Tinh thể đầy 4/4: quầng sáng mềm tỏa ra sau từng viên, không che mặt cắt tinh thể.
// - Nộ đầy 100%: tia sáng mặt trời vàng ấm xoay chậm sau viền huy hiệu chân cáo.

uniform float ult_ratio : hint_range(0.0, 1.0) = 0.0;
uniform float ult_glow_enabled : hint_range(0.0, 1.0) = 1.0;
uniform float weapon_energy : hint_range(0.0, 32.0) = 20.0;
uniform float crystal_glow_enabled : hint_range(0.0, 1.0) = 1.0;
uniform vec4 crystal_color : source_color = vec4(0.22, 0.72, 1.0, 1.0);
uniform vec4 ult_glow_color : source_color = vec4(1.0, 0.74, 0.16, 1.0);

uniform float override_c0 = -1.0;
uniform float override_c1 = -1.0;
uniform float override_c2 = -1.0;
uniform float override_c3 = -1.0;
uniform float override_c4 = -1.0;
uniform float override_c5 = -1.0;
uniform float override_c6 = -1.0;
uniform float override_c7 = -1.0;

const vec2 PAW_CENTER = vec2(0.1087, 0.7407);
const float ASPECT = 2.3747;
const float CRYST_CY = 0.4117;

float crystal_fill_for(int idx) {
	float ov = -1.0;
	if (idx == 0) ov = override_c0;
	else if (idx == 1) ov = override_c1;
	else if (idx == 2) ov = override_c2;
	else if (idx == 3) ov = override_c3;
	else if (idx == 4) ov = override_c4;
	else if (idx == 5) ov = override_c5;
	else if (idx == 6) ov = override_c6;
	else if (idx == 7) ov = override_c7;
	if (ov >= 0.0) {
		return clamp(ov, 0.0, 1.0);
	}
	return clamp((weapon_energy - float(idx) * 4.0) / 4.0, 0.0, 1.0);
}

void fragment() {
	// Quy đổi UV từ vùng mở rộng 15% mỗi phía (1.30x) về tọa độ khung [0..1]
	vec2 fuv = UV * 1.30 - vec2(0.15);
	vec3 glow = vec3(0.0);

	// 1. Tia sáng mặt trời vàng khi nộ đầy 100%
	if (ult_glow_enabled > 0.5 && ult_ratio >= 0.999) {
		vec2 dp = (fuv - PAW_CENTER) * vec2(ASPECT, 1.0);
		float d = length(dp);
		float ang = atan(dp.y, dp.x);
		float pulse = 0.90 + 0.10 * sin(TIME * 3.0);

		float edge_fade = smoothstep(0.365, 0.220, d);
		float rays_main = pow(0.5 + 0.5 * cos(ang * 8.0 + TIME * 0.45), 2.1);
		float rays_sub = pow(0.5 + 0.5 * cos(ang * 16.0 - TIME * 0.30), 2.8) * 0.55;
		float ray_falloff = smoothstep(0.105, 0.165, d) * edge_fade;
		float sunburst = (rays_main + rays_sub) * ray_falloff * 0.88;

		float ring = exp(-pow((d - 0.165) / 0.092, 2.0)) * 0.86 * edge_fade;
		float wide = exp(-pow(d / 0.275, 2.0)) * 0.48 * edge_fade;

		vec3 gold_core = vec3(1.0, 0.90, 0.48);
		glow += (ult_glow_color.rgb * (ring + wide) + gold_core * sunburst) * pulse;
	}

	// 2. Quầng sáng sau từng tinh thể đã đầy 4/4
	if (crystal_glow_enabled > 0.5) {
		float cxs[8] = float[8](0.4843, 0.5340, 0.5838, 0.6336, 0.6835, 0.7333, 0.7830, 0.8331);
		for (int i = 0; i < 8; i++) {
			if (crystal_fill_for(i) >= 0.999) {
				vec2 dc = (fuv - vec2(cxs[i], CRYST_CY)) * vec2(ASPECT, 1.0);
				float d = length(vec2(dc.x * 1.45, dc.y * 0.88));
				float pulse = 0.88 + 0.12 * sin(TIME * 3.4 + float(i) * 0.9);
				float halo = exp(-pow(d / 0.095, 2.0)) * 0.34;
				glow += mix(crystal_color.rgb, vec3(0.75, 0.95, 1.0), 0.25) * halo * pulse;
			}
		}
	}

	float a = clamp(max(glow.r, max(glow.g, glow.b)), 0.0, 1.0);
	COLOR = vec4(glow, a);
}
