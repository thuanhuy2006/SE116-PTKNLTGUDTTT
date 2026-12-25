shader_type canvas_item;
#include "res://assets/shaders/sanity_dark.gdshaderinc"
// Bản máy tính: ngoài bóng tối ở rìa còn làm cảnh chao đảo, nhòe đôi, nhạt màu. Node chỉ hiện khi mind > 0 nên lúc
// thường không tốn lượt chép màn hình.
uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear;

void fragment() {
	float k = clamp(mind, 0.0, 1.5);
	float sway = smoothstep(0.35, 1.0, k);
	vec2 uv = SCREEN_UV;
	uv += vec2(sin(uv.y * 9.0 + TIME * 1.9), cos(uv.x * 7.0 + TIME * 1.5)) * 0.0065 * sway;
	vec2 off = vec2(cos(TIME * 1.1), sin(TIME * 0.9) * 0.5) * 0.009 * sway * (1.0 + 0.5 * beat);
	vec3 col = mix(texture(screen_tex, uv).rgb, 0.5 * (texture(screen_tex, uv + off).rgb + texture(screen_tex, uv - off).rgb), 0.85 * sway);
	float g = dot(col, vec3(0.299, 0.587, 0.114));
	col = mix(col, vec3(g) * vec3(0.86, 0.88, 1.0), 0.35 * smoothstep(0.0, 0.5, k) + 0.4 * smoothstep(0.5, 1.2, k));
	col = mix(col, vec3(0.012, 0.0, 0.03), darkness(SCREEN_UV));
	col = mix(col, vec3(0.62, 0.1, 0.3), claws(SCREEN_UV) * claw);
	COLOR = vec4(col, 1.0);
}
