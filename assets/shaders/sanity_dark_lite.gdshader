shader_type canvas_item;
#include "res://assets/shaders/sanity_dark.gdshaderinc"
// Bản điện thoại: chỉ bóng tối ở rìa + vệt cào, không đọc ảnh màn hình.

void fragment() {
	float a = darkness(SCREEN_UV);
	float c = claws(SCREEN_UV) * claw;
	COLOR = vec4(mix(vec3(0.012, 0.0, 0.03), vec3(0.62, 0.1, 0.3), c), max(max(a, c), 0.22 * smoothstep(0.0, 0.6, mind)));
}
