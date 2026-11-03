// Lớp trang trí phủ lên nền đất rừng (dùng làm next_pass của vật liệu ô floor_ground trong
// assets/meshlib/forest_ground_library.meshlib): nền gốc của tile vẫn giữ nguyên, shader này chỉ
// vẽ thêm các mảng rêu, đất lộ và lá khô rải rác theo tọa độ thế giới (không lặp theo ô 2 m).
// Mỗi loại một mặt nạ nhiễu riêng; `*_amount` = tỉ lệ diện tích, `*_scale` = số lần lặp texture / mét.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, diffuse_lambert_wrap, specular_disabled;

uniform sampler2D moss_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D dirt_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D leaves_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D mask_noise : filter_linear, repeat_enable;

uniform float moss_scale = 0.22;
uniform float dirt_scale = 0.2;
uniform float leaves_scale = 0.3;
// Kích thước mảng (nhỏ hơn = mảng to hơn)
uniform float patch_scale = 0.045;
uniform float moss_amount = 0.22;
uniform float dirt_amount = 0.1;
uniform float leaves_amount = 0.18;
// Độ mềm mép mảng và độ loang lổ của mép
uniform float edge_softness = 0.05;
uniform float edge_breakup = 0.25;
// Độ đậm tối đa của mỗi lớp (1 = che hẳn nền)
uniform float moss_opacity = 0.85;
uniform float dirt_opacity = 0.9;

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float patch_mask(float n, float amount, float detail) {
	float t = 1.0 - amount;
	n += (detail - 0.5) * edge_breakup;
	return smoothstep(t - edge_softness, t + edge_softness, n);
}

void fragment() {
	vec2 p = wpos.xz;
	vec3 moss = texture(moss_tex, p * moss_scale).rgb;
	vec3 dirt = texture(dirt_tex, p * dirt_scale).rgb;
	vec4 leaves = texture(leaves_tex, p * leaves_scale);
	float detail = dot(moss, vec3(0.333)) * 2.0;

	float m = patch_mask(texture(mask_noise, p * patch_scale).r, moss_amount, detail) * moss_opacity;
	float d = patch_mask(texture(mask_noise, p * patch_scale * 1.3 + vec2(0.41, 0.17)).r, dirt_amount, detail) * dirt_opacity;
	float l = patch_mask(texture(mask_noise, p * patch_scale * 1.7 + vec2(0.73, 0.59)).r, leaves_amount, 0.5) * leaves.a;

	// Gộp các lớp từ dưới lên (đất → rêu → lá) theo kiểu "over", màu nhân sẵn alpha
	vec3 c = dirt * d;
	float a = d;
	c = moss * m + c * (1.0 - m);
	a = m + a * (1.0 - m);
	c = leaves.rgb * l + c * (1.0 - l);
	a = l + a * (1.0 - l);
	ALBEDO = c / max(a, 0.001);
	ALPHA = a;
	ROUGHNESS = 1.0;
}
