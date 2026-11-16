// Cây cỏ mặt đất (dương xỉ, thường xuân, lá súng) – tấm lá cắt hình bằng alpha của texture.
// RGB của texture chỉ là độ sáng tối (đã giảm bậc, tools/ground_flora_builder.gd); màu thật lấy từ bảng màu game:
// shade_color ở gốc → color ở ngọn (theo chiều cao model), cel shading 3 bậc giống tán lá tree.gdshader.
shader_type spatial;
render_mode cull_disabled, specular_disabled;

uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 color : source_color = vec4(0.45, 0.82, 0.3, 1.0);
uniform vec4 shade_color : source_color = vec4(0.06, 0.36, 0.2, 1.0);
uniform float shade_bottom = 0.0;
uniform float shade_top = 1.2;
// Độ đậm vân ảnh (0 = màu phẳng, 1 = giữ hết sáng tối của ảnh)
uniform float detail = 0.45;
uniform float light_steps = 3.0;
// Mặt lá nằm ngang (lá súng, thường xuân phủ vách): không đổi pháp tuyến
uniform bool flat_normal = false;
// Đung đưa theo gió (biên độ m ở ngọn)
uniform float sway = 0.05;
// Mỗi bụi sáng / tối ngẫu nhiên ± tỉ lệ này
uniform float tint_variation = 0.12;

varying float v_h;
varying float v_tint;

void vertex() {
	v_h = clamp((VERTEX.y - shade_bottom) / max(shade_top - shade_bottom, 0.001), 0.0, 1.0);
	vec3 o = MODEL_MATRIX[3].xyz;
	v_tint = (fract(sin(dot(o.xz, vec2(12.9898, 78.233))) * 43758.5453) * 2.0 - 1.0) * tint_variation;
	VERTEX.xz += vec2(sin(TIME * 1.6 + o.x * 0.7), cos(TIME * 1.3 + o.z * 0.6)) * sway * v_h * v_h;
	if (!flat_normal) {
		// pháp tuyến hướng ra ngoài bụi → sáng tối mềm như một khối tròn
		NORMAL = normalize(mix(NORMAL, normalize(VERTEX - vec3(0.0, -0.3, 0.0)), 0.75));
	}
}

void fragment() {
	vec4 t = texture(tex, UV);
	vec3 base = mix(shade_color.rgb, color.rgb, v_h);
	ALBEDO = base * mix(1.0, 0.55 + t.r * 0.8, detail) * (1.0 + v_tint);
	ALPHA = t.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	ROUGHNESS = 1.0;
}

void light() {
	float l = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	l = ceil(l * light_steps) / light_steps;
	DIFFUSE_LIGHT += (0.3 + 0.7 * l) * LIGHT_COLOR / PI * ATTENUATION;
}
