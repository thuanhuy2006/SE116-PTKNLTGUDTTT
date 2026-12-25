shader_type canvas_item;
#include "res://assets/shaders/sanity_dark.gdshaderinc"
// Bản điện thoại: chỉ bóng tối ở rìa , không đọc ảnh màn hình (nhòe đôi quá nặng cho điện thoại – thay bằng camera nghiêng qua lại, FireflySwarm._sway_camera).

void fragment() {
	COLOR = vec4(0.012, 0.0, 0.03, max(darkness(SCREEN_UV), 0.22 * smoothstep(0.0, 0.6, mind)));
}
