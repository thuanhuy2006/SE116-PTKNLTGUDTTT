// Vòng gợn nước khi bọt khí vỡ (MangroveAtmosphere): tấm ngang, vòng sáng mảnh nở ra theo `progress` 0 → 1 rồi tan.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 color : source_color = vec4(0.82, 0.88, 0.76, 1.0);
uniform float progress = 0.0;

void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float ring = progress * 0.9 + 0.08;
	float w = 0.05 + 0.06 * progress;
	float a = 1.0 - smoothstep(0.0, w, abs(r - ring));
	float a2 = (1.0 - smoothstep(0.0, w * 0.8, abs(r - ring * 0.55))) * 0.5;
	ALBEDO = color.rgb;
	ALPHA = (a + a2) * (1.0 - progress) * 0.75;
}
