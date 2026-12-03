// Lớp phủ cho quái bị nhiễm (ForestEnemy.infection): trộn một phần màu tím sẫm lên thân → tối hơn, ngả tím, bớt vẻ
// dễ thương. Chạy trước lớp enemy_tint (next_pass) nên gân / viền tím vẫn sáng rõ. amount = 0 → không đổi màu.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_back, shadows_disabled, fog_disabled;

uniform float amount = 1.0;
uniform vec4 dark_color : source_color = vec4(0.16, 0.07, 0.24, 1.0);
uniform float strength = 0.32;

void fragment() {
	ALBEDO = dark_color.rgb;
	ALPHA = strength * amount;
}
