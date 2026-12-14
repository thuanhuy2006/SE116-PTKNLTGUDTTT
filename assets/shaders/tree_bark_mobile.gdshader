// Vỏ thân cây BẢN ĐIỆN THOẠI (ForestTree tự đổi từ StandardMaterial3D phủ vỏ chiếu 3 mặt theo thế giới): đọc ảnh vỏ 1 lần
// (mặt đứng hướng nào chiếu hướng đó – thân cây hầu như không có mặt nằm ngang) thay vì 3, ánh sáng tính ở đỉnh thay vì
// từng điểm ảnh. Đo 12/2026: ẩn thân cây ở Ngã ba 31 → 36,6 FPS dù thân chỉ 41 nghìn tam giác.
shader_type spatial;
render_mode unshaded;

uniform vec4 albedo : source_color = vec4(1.0);
uniform sampler2D bark : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 uv_scale = vec3(1.4, 0.9, 1.4);
uniform vec3 m_sun_dir = vec3(0.35, 0.8, 0.45);
uniform vec3 m_sun_color = vec3(1.0, 0.95, 0.85);
uniform vec3 m_ambient = vec3(0.144, 0.2, 0.2);

varying vec3 v_pos;
varying vec3 v_light;
varying vec2 v_side;

void vertex() {
	v_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz * uv_scale;
	vec3 n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	v_side = abs(n.xz);
	v_light = m_ambient + m_sun_color * max(dot(n, normalize(m_sun_dir)), 0.0);
}

void fragment() {
	vec2 uv = vec2(v_side.x > v_side.y ? v_pos.z : v_pos.x, -v_pos.y);
	ALBEDO = texture(bark, uv).rgb * albedo.rgb * v_light;
}
