// Quả cầu bóng tối của MothShade: lõi đen đặc, viền tím sáng cuộn nhẹ. Vẽ nổi trên sương (render_priority đặt ở vật liệu).
shader_type spatial;
render_mode unshaded, shadows_disabled, blend_mix, depth_draw_always;

uniform vec4 core : source_color = vec4(0.02, 0.0, 0.05, 1.0);
uniform vec4 rim : source_color = vec4(0.78, 0.36, 1.0, 1.0);
uniform float power = 1.2;

void fragment() {
	float f = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), power);
	float wave = 0.85 + 0.15 * sin(TIME * 9.0 + NORMAL.y * 7.0 + NORMAL.x * 5.0);
	ALBEDO = mix(core.rgb, rim.rgb * 1.9 * wave, smoothstep(0.2, 0.62, f));
	ALPHA = 1.0;
}
