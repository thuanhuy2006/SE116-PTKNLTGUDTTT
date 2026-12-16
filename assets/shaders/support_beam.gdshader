shader_type spatial;
// Tia nối của quái hỗ trợ (Sứa Khiên → khiên, Đèn Hồn → dây linh hồn) – 12/2026.
// Dùng trên CylinderMesh cao 1 (ForestEnemy.make_tether / update_tether kéo giãn theo trục Y).
// Lõi sáng + các nhịp sáng chạy dọc tia từ quái hỗ trợ tới đồng đội, mờ dần ở hai đầu.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 beam_color : source_color = vec4(0.45, 1.0, 0.6, 1.0);
uniform float intensity = 1.6;
uniform float beam_len = 5.0;
uniform float flow_speed = 2.2;
uniform float pulse_gap = 1.4;
uniform float flicker = 0.0;

void fragment() {
	float y = UV.y;
	// nhịp sáng chạy dọc tia (mỗi `pulse_gap` m một nhịp)
	float t = y * beam_len / pulse_gap - TIME * flow_speed;
	float pulse = pow(0.5 + 0.5 * sin(t * 6.2831), 6.0);
	// mờ ở hai đầu
	float ends = smoothstep(0.0, 0.06, y) * smoothstep(1.0, 0.94, y);
	// sáng ở mặt hướng về camera, mờ ở viền trụ → trông như dải sáng mềm
	float face = pow(clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 1.5);
	float fl = 1.0 - flicker * (0.5 + 0.5 * sin(TIME * 47.0 + y * 9.0));
	float k = (0.35 + 1.4 * pulse) * face * ends * fl;
	ALBEDO = beam_color.rgb * intensity * k;
	ALPHA = clamp(beam_color.a * k, 0.0, 1.0);
}
