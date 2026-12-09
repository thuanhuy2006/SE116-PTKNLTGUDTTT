shader_type spatial;
render_mode blend_mix, unshaded, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

// Vùng cảnh báo đỏ Quang Pháo Mặt Trời 360° lan dần từ tâm ra toàn phòng trong 5 giây.
// UV.x = bán kính chuẩn hóa từ tâm (0.0 -> 1.0), UV.y = góc chuẩn hóa quanh vòng tròn (0.0 -> 1.0).

uniform float expand_radius : hint_range(0.0, 1.08) = 0.0;
uniform vec4 fill_color : source_color = vec4(0.92, 0.08, 0.05, 1.0);
uniform vec4 rim_color : source_color = vec4(1.0, 0.38, 0.14, 1.0);
uniform float rim_width : hint_range(0.005, 0.12) = 0.038;
uniform float fill_alpha : hint_range(0.0, 1.0) = 0.36;
uniform float fade_alpha : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	float r = UV.x;
	float edge_mask = 1.0 - smoothstep(max(0.0, expand_radius - 0.006), expand_radius + 0.006, r);
	if (edge_mask <= 0.001) {
		discard;
	}

	// Viền sóng đỏ tươi dẫn đầu mặt sóng đang lan tỏa
	float rim_dist = clamp((expand_radius - r) / max(rim_width, 0.001), 0.0, 1.0);
	float rim_band = (1.0 - rim_dist) * smoothstep(0.0, 0.02, expand_radius);

	// Vòng quét năng lượng nguy hiểm chạy nhịp nhàng từ tâm ra mép cảnh báo
	float scan = pow(0.5 + 0.5 * sin(r * 42.0 - TIME * 7.5), 3.0) * 0.28;
	float shimmer = 0.85 + 0.15 * sin(TIME * 9.0 + UV.y * 12.566);

	vec3 col = mix(fill_color.rgb, rim_color.rgb, clamp(rim_band * 0.88 + scan * 0.5, 0.0, 1.0));
	col *= 1.0 + rim_band * 0.75;

	float alpha = (fill_alpha * shimmer + rim_band * 0.48 + scan * 0.32) * edge_mask * fade_alpha;
	ALBEDO = col;
	ALPHA = clamp(alpha, 0.0, 0.86);
}
