shader_type spatial;
// Khiên bong bóng do Sứa Khiên ban cho (ForestEnemy.add_shield) – 12/2026.
// Viền sáng kiểu fresnel + các dải sáng trôi lên, giữa trong suốt; `hit` (0..1) bùng sáng khi khiên đỡ đòn,
// `fill` (0..1) = khiên còn bao nhiêu (càng ít càng mờ, nhấp nháy khi sắp vỡ).
render_mode unshaded, blend_add, cull_back, depth_draw_never, shadows_disabled;

uniform vec4 shield_color : source_color = vec4(1.0, 0.85, 0.35, 1.0);
uniform float hit = 0.0;
uniform float fill = 1.0;
uniform float intensity = 1.4;

void fragment() {
	float rim = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 2.6);
	// lưới tổ ong đơn giản: 2 bộ dải chéo theo UV
	vec2 uv = UV * vec2(18.0, 9.0);
	float hex = max(abs(sin(uv.x * 3.1416 + uv.y * 1.8)), abs(sin(uv.y * 3.1416)));
	hex = smoothstep(0.93, 1.0, hex);
	float bands = 0.5 + 0.5 * sin(UV.y * 40.0 - TIME * 3.0);
	float low = fill < 0.3 ? (0.55 + 0.45 * sin(TIME * 22.0)) : 1.0;
	float k = (rim * 1.1 + hex * 0.35 * (0.4 + rim) + bands * 0.06 + hit * (0.5 + rim)) * (0.45 + 0.55 * fill) * low;
	ALBEDO = shield_color.rgb * intensity * k;
	ALPHA = clamp(k, 0.0, 1.0);
}
