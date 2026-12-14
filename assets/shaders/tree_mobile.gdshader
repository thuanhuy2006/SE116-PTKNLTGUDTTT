// Tán lá BẢN ĐIỆN THOẠI của tree.gdshader (ForestTree tự đổi sang khi SettingsManager.is_mobile()): cùng billboard + màu,
// nhưng KHÔNG tính đèn từng điểm ảnh (unshaded) – ánh sáng cel (nắng theo bậc + viền sáng + sáng môi trường) tính ở
// đỉnh theo đèn mặt trời do ForestMood đẩy vào (ForestTree.update_mobile_light). Lá cắt viền tô chồng nhiều lớp – trên
// GPU điện thoại mỗi lớp chạy vòng tính đèn của renderer rất đắt (đo 12/2026: ẩn tán p90 63 → 31 ms). Đèn điểm (đom
// đóm, lửa trại) không chiếu lên lá ở bản này.
shader_type spatial;
render_mode unshaded, cull_disabled;

uniform vec4 color: source_color;
uniform vec4 shade_color: source_color = vec4(0.0, 0.427, 0.282, 1.0);
uniform float shade_bottom = 4.0;
uniform float shade_top = 22.0;
// Có mipmap: cây ở xa đọc ảnh lá thu nhỏ (đọc ảnh đầy đủ làm tràn bộ nhớ đệm ảnh của GPU điện thoại)
uniform sampler2D alpha : filter_nearest_mipmap;
uniform float leaves_scale = 1.0;
uniform float leaf_bend_amount = 0.7;
uniform float light_steps = 3.0;
uniform float rim_strength = 0.35;
uniform float tint_variation = 0.15;
// Đèn (ForestTree.update_mobile_light): hướng TỚI mặt trời (thế giới), màu × năng lượng nắng, ánh sáng môi trường
uniform vec3 m_sun_dir = vec3(0.35, 0.8, 0.45);
uniform vec3 m_sun_color = vec3(1.0, 0.95, 0.85);
uniform vec3 m_ambient = vec3(0.144, 0.2, 0.2);
uniform float m_gain = 0.9;   // chỉnh cho độ sáng khớp bản đầy đủ (so ảnh chụp 12/2026)

varying float v_shade;
varying float v_tint;
varying vec3 v_light;   // ánh sáng mặt trước lá
varying vec3 v_light_back;   // mặt sau (pháp tuyến lật – renderer tự làm vậy ở bản đầy đủ)

vec3 cel(vec3 n, vec3 view) {
	float l = ceil(clamp(dot(n, normalize(m_sun_dir)), 0.0, 1.0) * light_steps) / light_steps;
	float rim = round((1.0 - dot(n, view)) * l * light_steps) / light_steps;
	return (m_ambient + m_sun_color * (l + rim * rim * rim_strength)) * m_gain;
}

void vertex() {
	v_shade = clamp((VERTEX.y - shade_bottom) / max(shade_top - shade_bottom, 0.001), 0.0, 1.0);
	vec3 o = MODEL_MATRIX[3].xyz;
	v_tint = (fract(sin(dot(o.xz, vec2(12.9898, 78.233))) * 43758.5453) * 2.0 - 1.0) * tint_variation;

	// ánh sáng cel theo pháp tuyến tán (giống light() của tree.gdshader, tính 1 lần / đỉnh)
	vec3 n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 view = normalize(CAMERA_POSITION_WORLD - wp);
	v_light = cel(n, view);
	v_light_back = cel(-n, view);

	// Leaves Billboard (như tree.gdshader)
	vec4 new_position = vec4(UV.y, UV.x, 0.0, 1.0);
	new_position = new_position * 2. - 1.;
	new_position = normalize(new_position);
	new_position *= leaves_scale;
	new_position *= MODELVIEW_MATRIX;
	VERTEX += new_position.xyz;
}

void fragment() {
	ALBEDO = mix(shade_color.rgb, color.rgb, v_shade) * (1.0 + v_tint) * (FRONT_FACING ? v_light : v_light_back);
	ALPHA = texture(alpha, UV).r;
	ALPHA_SCISSOR_THRESHOLD = 0.4;
}
