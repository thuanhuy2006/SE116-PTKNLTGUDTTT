shader_type spatial;
render_mode blend_add, depth_draw_never, depth_test_disabled, cull_front, unshaded, shadows_disabled, fog_disabled;

// Ánh lửa hắt lên mọi bề mặt quanh chậu (đất, bậc, vách, chân chậu) mà không cần đèn thật: vẽ khối hộp bao quanh,
// đọc depth buffer để biết điểm nào ở gần tâm lửa. Chỉ một draw call, không tính vào giới hạn 8 đèn / mesh.
// Ánh lửa nhuộm theo SẮC của bề mặt (như đèn thật: cỏ vẫn ra cỏ, đá vẫn thấy vân) – chia cho độ sáng sẵn có nên ban đêm vẫn rọi sáng rõ.

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler2D screen_tex : hint_screen_texture, filter_nearest, repeat_disable;
uniform vec3 glow_color : source_color = vec3(1.0, 0.46, 0.14);
uniform float strength = 1.0;
/// 0 = hắt thuần màu lửa, 1 = nhuộm hoàn toàn theo sắc bề mặt
uniform float surface_tint = 0.7;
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
	fall *= fall * mix(0.45, 1.0, smoothstep(inner * 0.5, inner * 1.5, dist));
	float flicker = 1.0 + 0.08 * sin(TIME * 9.1 + phase) + 0.05 * sin(TIME * 15.7 + phase * 1.7);
	vec3 surface = textureLod(screen_tex, SCREEN_UV, 0.0).rgb;
	float lum = max(surface.r, max(surface.g, surface.b));
	vec3 lit = mix(vec3(lum), surface, surface_tint) / (lum + 0.10);
	fall *= 1.0 - 0.4 * smoothstep(0.35, 0.8, lum);   // chỗ đang sáng (ban ngày) hắt nhẹ hơn
	ALBEDO = glow_color * lit * fall * strength * flicker;
}
