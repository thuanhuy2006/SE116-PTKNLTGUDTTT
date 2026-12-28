shader_type canvas_item;
render_mode unshaded;

// Lớp tối phủ màn hình của bước hướng dẫn (TutorialOverlay): chừa một vòng sáng quanh nút cần bấm (điện thoại),
// viền vòng nhịp sáng + một gợn sóng lan ra. `hole.z` = 0 → tối đều (máy tính).
uniform vec2 rect_size = vec2(1152.0, 648.0);
uniform vec3 hole = vec3(0.0);            // tâm (px) + bán kính
uniform vec3 focus = vec3(0.0);           // chỗ Foxy + Sylph (px, bán kính) – chừa sáng, mép mờ; z = 0 → không có
uniform vec3 mark = vec3(0.0);            // thứ câu nhắc nói tới (px, bán kính) – chừa sáng + vòng nhịp; z = 0 → không có
uniform float dim : hint_range(0.0, 1.0) = 0.74;
uniform vec4 ring_color : source_color = vec4(1.0, 0.86, 0.45, 1.0);
uniform float clock = 0.0;                // giây – gán từ script (game đang dừng thì TIME có thể đứng)

void fragment() {
	vec4 col = vec4(0.015, 0.02, 0.035, dim);
	if (focus.z > 0.5) {
		col.a *= smoothstep(0.45, 1.25, distance(UV * rect_size, focus.xy) / focus.z);
	}
	if (mark.z > 0.5) {
		float d = distance(UV * rect_size, mark.xy) - mark.z;
		col.a *= smoothstep(-12.0, 12.0, d);
		float beat = 0.5 + 0.5 * sin(clock * 5.0);
		float ring = 1.0 - smoothstep(1.5, 4.0 + beat * 1.5, abs(d - 3.0));
		col = mix(col, vec4(ring_color.rgb, 1.0), clamp(ring, 0.0, 1.0) * 0.9);
	}
	if (hole.z > 0.5) {
		float d = distance(UV * rect_size, hole.xy) - hole.z;
		col.a *= smoothstep(-5.0, 5.0, d);
		float beat = 0.5 + 0.5 * sin(clock * 5.0);
		float ring = 1.0 - smoothstep(1.5, 4.0 + beat * 1.5, abs(d - 3.0));
		float halo = exp(-max(d, 0.0) / 14.0) * step(0.0, d) * (0.25 + 0.25 * beat);
		float t = fract(clock * 0.75);
		float wave = (1.0 - smoothstep(0.0, 3.5, abs(d - 4.0 - t * 34.0))) * (1.0 - t) * 0.7;
		float k = clamp(max(max(ring, halo), wave), 0.0, 1.0);
		col = mix(col, vec4(ring_color.rgb, 1.0), k);
	}
	COLOR = vec4(col.rgb, col.a * COLOR.a);
}
