shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, depth_test_disabled, cull_disabled, shadows_disabled, fog_disabled;

// Vòng đếm quanh dấu "!" báo đòn: nét VÀNG (cùng màu dấu "!") kéo theo chiều kim đồng hồ từ đỉnh, khép kín đúng lúc quái ra đòn.
// Viền sẫm mảnh như viền dấu "!" để nét vàng vẫn đọc được trên nền sáng (cát Sa mạc).

uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform vec4 stroke_color : source_color = vec4(1.0, 0.95, 0.35, 1.0);
uniform vec4 edge_color : source_color = vec4(0.15, 0.02, 0.0, 1.0);

const float RADIUS = 0.8;
const float HALF_WIDTH = 0.06;
const float EDGE = 0.05;

void vertex() {
	// quay mặt về camera, giữ cỡ của node cha (dấu "!" phồng to thì vòng to theo)
	float s = length(MODEL_MATRIX[1].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * s, INV_VIEW_MATRIX[1] * s, INV_VIEW_MATRIX[2] * s, MODEL_MATRIX[3]);
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float turn = fract(atan(p.x, -p.y) / TAU);
	float head = progress * TAU;
	float d = abs(length(p) - RADIUS);
	if (turn > progress) {
		// ngoài phần đã kéo: chỉ còn hai đầu nét bo tròn
		d = min(length(p - vec2(0.0, -RADIUS)), length(p - vec2(sin(head), -cos(head)) * RADIUS));
	}
	float aa = fwidth(p.x) * 1.2;
	float ink = 1.0 - smoothstep(HALF_WIDTH - aa, HALF_WIDTH + aa, d);
	float all = 1.0 - smoothstep(HALF_WIDTH + EDGE - aa, HALF_WIDTH + EDGE + aa, d);
	ALBEDO = mix(edge_color.rgb, stroke_color.rgb, ink);
	ALPHA = all * step(0.001, progress);
}
