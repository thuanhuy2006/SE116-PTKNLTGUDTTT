// Tia sáng hắt ra từ cửa hang (`CaveMouth`): tấm cộng sáng, đầu gắn miệng cửa (UV.y = 0) sáng, nhạt dần ra xa;
// 2 mép mềm, độ sáng dao động chậm.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 glow : source_color = vec4(1.0, 0.75, 0.45, 1.0);
uniform float strength = 0.35;
uniform float phase = 0.0;
uniform float power = 1.0;

void fragment() {
	float along = UV.y;
	float side = abs(UV.x * 2.0 - 1.0);
	float k = (1.0 - smoothstep(0.0, 1.0, along)) * smoothstep(1.0, 0.25, side);
	k *= 0.7 + 0.3 * sin(TIME * 0.9 + phase);
	ALBEDO = glow.rgb;
	ALPHA = clamp(k * strength * power, 0.0, 1.0);
}
