shader_type spatial;
// Tia nắng xiên (god ray giả): ống trụ hở, cộng sáng. Sáng nhất ở phần ống quay mặt về camera, mờ ở viền,
// tắt dần ở đỉnh (tán cây) và chân (mặt đất), vài vệt sọc trôi chậm cho cảm giác bụi trong nắng.
// Màu / độ mạnh do ForestMood đặt theo khu và ngày–đêm (components/forest_mood.gd).
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec3 color : source_color = vec3(1.0, 0.92, 0.75);
uniform float strength = 1.0;
uniform float base_alpha = 0.32;

void fragment() {
	float facing = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float core = pow(facing, 2.2);
	// UV.y: 0 = đỉnh, 1 = chân
	float fade = smoothstep(0.0, 0.35, UV.y) * (1.0 - smoothstep(0.5, 0.76, UV.y));
	float streak = 0.6 + 0.4 * sin(UV.x * 18.85 + sin(UV.x * 41.0) * 1.5 + TIME * 0.25);
	float shimmer = 0.85 + 0.15 * sin(TIME * 0.6 + UV.x * 6.28);
	// camera chui vào tia thì tắt dần (không lóa màn hình)
	float near = smoothstep(2.0, 9.0, length(VERTEX));
	ALBEDO = color * core * fade * streak * shimmer * near * strength * base_alpha;
}
