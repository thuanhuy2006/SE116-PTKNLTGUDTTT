// Bướm đêm hiện ra trong pha sương (MothPhantom): thân cánh trắng bạc như tắm trăng, vẽ nổi trên các lớp sương (render_priority 21).
// Ghi độ sâu để cánh không lộ mặt sau; không đọc ảnh màn hình.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_always, shadows_disabled, blend_mix;

uniform float alpha = 1.0;
uniform float glow = 0.0;                 // 0..1: sáng dần lúc gồng
uniform float silver = 1.0;               // 0 = màu gốc, 1 = trắng bạc (bạc dần lúc bị xé bóng)
uniform float eye = 0.0;                  // 1 = bề mặt hoa văn mắt
uniform vec4 dark : source_color = vec4(0.2, 0.28, 0.55, 1.0);
uniform vec4 light : source_color = vec4(0.93, 0.96, 1.0, 1.0);

void fragment() {
	float l = clamp(dot(COLOR.rgb, vec3(0.35, 0.45, 0.2)) * 1.5, 0.0, 1.0);
	float shade = 0.72 + 0.28 * clamp((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y, 0.0, 1.0);
	float rim = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 2.0);
	vec3 c = mix(dark.rgb, light.rgb, clamp(l + rim * 0.3 + glow * 0.12, 0.0, 1.0)) * shade;
	c = mix(c, mix(vec3(1.0, 0.72, 0.3), vec3(1.0, 0.88, 0.5), glow), eye);
	vec3 own = mix(COLOR.rgb * 0.3 * shade, vec3(0.75, 0.35, 1.0), eye);
	c = mix(own, c, silver);
	ALBEDO = c * (1.0 + 0.25 * glow);
	ALPHA = alpha;
}
