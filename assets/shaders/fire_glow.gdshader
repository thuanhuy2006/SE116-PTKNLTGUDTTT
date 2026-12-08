shader_type spatial;
render_mode blend_add, depth_draw_never, depth_test_disabled, cull_front, unshaded, shadows_disabled, fog_disabled;

// Ánh lửa hắt lên mọi bề mặt quanh chậu (đất, bậc, vách, chân chậu) mà không cần đèn thật: vẽ khối hộp bao quanh,
// đọc depth buffer để biết điểm nào ở gần tâm lửa. Chỉ một draw call, không tính vào giới hạn 8 đèn / mesh.

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec3 glow_color : source_color = vec3(1.0, 0.46, 0.14);
uniform float strength = 0.42;
/// Gần tâm hơn chừng này (m) thì không hắt thêm – chậu và than giữ đúng màu
uniform float inner = 1.1;
uniform float radius = 3.5;
uniform float phase = 0.0;

void fragment() {
	float depth = textureLod(depth_tex, SCREEN_UV, 0.0).r;
	vec4 v = INV_PROJECTION_MATRIX * vec4(vec3(SCREEN_UV, depth) * 2.0 - 1.0, 1.0);
	vec3 world = (INV_VIEW_MATRIX * vec4(v.xyz / v.w, 1.0)).xyz;
	float dist = distance(world, NODE_POSITION_WORLD);
	float fall = clamp((radius - dist) / (radius - inner), 0.0, 1.0);
	fall *= smoothstep(inner * 0.75, inner * 1.7, dist);
	float flicker = 1.0 + 0.08 * sin(TIME * 9.1 + phase) + 0.05 * sin(TIME * 15.7 + phase * 1.7);
	ALBEDO = glow_color * fall * strength * flicker;
}
