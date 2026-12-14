shader_type canvas_item;

// Chữ "ĐANG TẢI... N%" của LoadingScreen: thân chữ vàng chuyển sắc sáng (trên) → đậm (dưới); viền và bóng (màu tối)
// giữ nguyên màu. y_top / y_bottom (tọa độ trong Label) do loading_screen.gd đặt theo cỡ chữ.
uniform vec4 top_color : source_color = vec4(1.0, 0.96, 0.74, 1.0);
uniform vec4 bottom_color : source_color = vec4(0.94, 0.62, 0.20, 1.0);
uniform float y_top = 0.0;
uniform float y_bottom = 30.0;

varying float local_y;

void vertex() {
	local_y = VERTEX.y;
}

void fragment() {
	// COLOR = màu đỉnh (màu chữ / viền / bóng) × ảnh glyph – chỉ thân chữ (màu sáng) mới tô chuyển sắc
	if (COLOR.r > 0.6) {
		float t = clamp((local_y - y_top) / max(y_bottom - y_top, 1.0), 0.0, 1.0);
		COLOR.rgb = mix(top_color.rgb, bottom_color.rgb, t);
	}
}
