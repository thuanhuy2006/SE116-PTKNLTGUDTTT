shader_type spatial;
// Cây thông / bụi rừng rậm (entities/objects/trees/forest_tree.tscn). Màu lấy từ vertex color, mỗi cây sáng/tối khác nhau theo vị trí.
// Không khoét lỗ theo vị trí Foxy: builder tự hạ thấp cây ở phía nam lối đi để không che Foxy.
uniform float wind_sway = 0.06;

varying vec3 v_color;

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	float rnd = fract(sin(dot(o.xz, vec2(12.9898, 78.233))) * 43758.5453);
	v_color = COLOR.rgb * (0.8 + 0.4 * rnd);
	// lắc nhẹ phần ngọn
	float h = max(VERTEX.y - 2.0, 0.0);
	VERTEX.x += sin(TIME * 1.3 + o.x * 0.3 + o.z * 0.2) * wind_sway * h * 0.15;
}

void fragment() {
	ALBEDO = v_color;
	ROUGHNESS = 0.9;
}
