shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded, shadows_disabled, fog_disabled;

// Bản điện thoại của fire_glow.gdshader (12/2026): vầng sáng tròn vẽ thẳng trên mặt đất dưới chậu lửa (tấm phẳng do
// StylizedFire đặt theo tia dò xuống đất), KHÔNG đọc bộ đệm độ sâu / ảnh màn hình – bản đầy đủ bắt trình duyệt chép bộ
// đệm mỗi khung: đo ở Lòng chảo map Sa mạc, 4 đài lửa tốn ~9 ms / khung trên điện thoại. Không hắt lên vách / chân chậu,
// không nhuộm theo sắc bề mặt. Cùng tên tham số với bản đầy đủ (lửa phụt tween `strength`).

uniform vec3 glow_color : source_color = vec3(1.0, 0.46, 0.14);
uniform float strength = 1.0;
uniform float inner = 1.1;
uniform float radius = 3.5;
uniform float phase = 0.0;
/// Độ đậm chung (cộng sáng thẳng, không chia theo độ sáng bề mặt như bản đầy đủ)
uniform float gain = 0.5;

void fragment() {
	float dist = length(UV * 2.0 - 1.0) * radius;
	float fall = clamp((radius - dist) / max(radius - inner * 0.5, 0.01), 0.0, 1.0);
	fall *= fall;
	float flicker = 1.0 + 0.08 * sin(TIME * 9.1 + phase) + 0.05 * sin(TIME * 15.7 + phase * 1.7);
	ALBEDO = glow_color * fall * strength * flicker * gain;
}
