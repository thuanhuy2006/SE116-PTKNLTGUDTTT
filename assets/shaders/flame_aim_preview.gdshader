shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never;

uniform float alpha_scale : hint_range(0.0, 1.0) = 0.85;
uniform float is_line : hint_range(0.0, 1.0) = 0.0;
uniform vec4 base_color : source_color = vec4(1.0, 0.38, 0.02, 1.0);
uniform vec4 edge_color : source_color = vec4(1.0, 0.74, 0.08, 1.0);

void fragment() {
	// UV.x: 0..1 ngang từ mép trái sang mép phải; UV.y: 0..1 dọc từ chân lò ra xa.
	// COLOR.r > 0.5: vòng tròn điểm chạm (impact ring) của trụ bắn cầu lửa.
	// COLOR.g > 0.5: tia/đầu luồng bị vật cản chặn lại (cạnh trước sáng rực báo điểm va chạm).
	if (COLOR.r > 0.5) {
		float pulse = 0.80 + 0.20 * sin(TIME * 7.0);
		ALBEDO = mix(base_color.rgb, edge_color.rgb, 0.55) * 1.15;
		ALPHA = alpha_scale * 0.92 * pulse;
	} else {
		float side_dist = min(UV.x, 1.0 - UV.x);
		float side_edge = 1.0 - smoothstep(0.0, is_line > 0.5 ? 0.16 : 0.09, side_dist);
		float front_edge = smoothstep(0.89, 1.0, UV.y);
		float back_fade = smoothstep(0.0, 0.07, UV.y);
		float wave_freq = is_line > 0.5 ? 5.0 : 3.2;
		float wave = pow(max(0.0, sin((UV.y * wave_freq - TIME * 2.2) * 6.2831853)), 4.0);
		float blocked = COLOR.g;

		float fill_a = mix(0.40, 0.22, UV.y * 0.65) * back_fade;
		float edge_a = max(side_edge * 0.82, front_edge * mix(0.65, 0.96, blocked));
		float wave_a = wave * 0.26 * back_fade * (1.0 - front_edge);

		float a = clamp(fill_a + edge_a + wave_a, 0.0, 0.95) * alpha_scale;
		vec3 col = mix(base_color.rgb, edge_color.rgb, clamp(side_edge * 0.75 + front_edge * (0.35 + 0.5 * blocked) + wave * 0.45, 0.0, 1.0));
		ALBEDO = col;
		ALPHA = a;
	}
}
