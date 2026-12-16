// Lõi tán lá bản điện thoại (ForestTree.core_mesh): khối đặc ít mặt nằm bên trong tán, vẽ TRƯỚC lá. Lá nằm sau lõi bị
// loại ngay ở bước thử độ sâu nên không phải tô – phần đắt nhất của tán là nhiều lớp lá cắt viền tô chồng lên nhau.
// Màu / ánh sáng cel cùng công thức tree_mobile.gdshader (tính ở đỉnh), tối hơn chút như lá khuất bên trong.
shader_type spatial;
render_mode unshaded;

uniform vec4 color: source_color;
uniform vec4 shade_color: source_color = vec4(0.0, 0.427, 0.282, 1.0);
uniform float shade_bottom = 4.0;
uniform float shade_top = 22.0;
uniform float light_steps = 3.0;
uniform float tint_variation = 0.15;
uniform vec3 m_sun_dir = vec3(0.35, 0.8, 0.45);
uniform vec3 m_sun_color = vec3(1.0, 0.95, 0.85);
uniform vec3 m_ambient = vec3(0.144, 0.2, 0.2);
uniform float m_gain = 0.9;
uniform float core_dark = 0.82;

varying vec3 v_col;

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	float tint = (fract(sin(dot(o.xz, vec2(12.9898, 78.233))) * 43758.5453) * 2.0 - 1.0) * tint_variation;
	vec3 n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float l = clamp(dot(n, normalize(m_sun_dir)), 0.0, 1.0);
	l = mix(l, ceil(l * light_steps) / light_steps, 0.5);
	float s = clamp((VERTEX.y - shade_bottom) / max(shade_top - shade_bottom, 0.001), 0.0, 1.0);
	v_col = mix(shade_color.rgb, color.rgb, s) * (1.0 + tint) * (m_ambient + m_sun_color * l) * m_gain * core_dark;
}

void fragment() {
	ALBEDO = v_col;
}
