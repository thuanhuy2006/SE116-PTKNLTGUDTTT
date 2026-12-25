shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded, shadows_disabled, fog_disabled;
// Quầng sáng dọc rễ tím đèn → Cổng gai cổ (AncientGate): dải phẳng vẽ SAU các lớp sương (render_priority > NightFog) nên rễ thấy được
// xuyên sương = la bàn của nhánh sương P6. Sáng LIÊN TỤC (không có đoạn tắt) + đốm sáng đầu nhọn chạy về phía cổng.
// UV.x = quãng đường (m) từ đèn, UV.y = 0..1 ngang dải.
uniform float dead = -4.0;
uniform vec3 glow : source_color = vec3(0.6, 0.2, 1.0);
uniform vec3 spark : source_color = vec3(0.95, 0.5, 1.0);
uniform vec3 burn : source_color = vec3(1.0, 0.78, 0.34);
uniform float strength = 0.36;
uniform float level = 1.0;	// hạ xuống khi đang đánh trong bãi (không tranh với vết nứt báo rễ trồi)
uniform float spacing = 6.0;
uniform float speed = 5.5;

void fragment() {
	float x = abs(UV.y - 0.5) * 2.0;
	float band = pow(max(0.0, 1.0 - x), 2.2);
	float ph = fract((UV.x - TIME * speed) / spacing);	// 1 = đầu đốm sáng, giảm dần về đuôi
	float tail = smoothstep(0.55, 0.97, ph) * (1.0 - smoothstep(0.97, 1.0, ph));
	float dotk = tail * pow(max(0.0, 1.0 - x / max(0.12, 0.75 * (1.0 - ph) * 2.2 + 0.18)), 1.3);
	float alive = 1.0 - smoothstep(-0.2, 0.8, dead - UV.x);
	float front = exp(-pow((dead - UV.x) * 1.1, 2.0)) * band;
	ALBEDO = (glow * band * strength + spark * dotk * 0.6) * alive * level + burn * front * 1.8;
}
