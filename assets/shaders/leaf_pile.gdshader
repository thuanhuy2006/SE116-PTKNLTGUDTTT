// Đống lá khô (khu ẩn H1 – Quạt): mỗi chiếc lá là 1 instance MultiMesh (tấm lá gập giữa gân).
// Hình lá lấy từ atlas 2 × 2 (alpha = hình, RGB = sáng tối vân lá); màu lá = màu instance (bảng màu thu),
// INSTANCE_CUSTOM.r = ô atlas (0..3), .g = độ "chìm" trong đống (0 mặt ngoài → 1 sâu bên trong, tối đi),
// .b / .a = hướng "ra ngoài gò" tại chỗ chiếc lá, tính trong không gian của chính chiếc lá (góc phương vị / ngẩng, 0..1)
// → pháp tuyến pha về hướng này để cả đống sáng tối mềm như một gò tròn.
shader_type spatial;
render_mode cull_disabled, specular_disabled;

uniform sampler2D atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform float round_normal = 0.6;
uniform float light_steps = 3.0;
uniform float detail = 0.7;
uniform float inner_dark = 0.55;
// "Bị nhiễm" (InfectionTint – vật tương tác map Rừng): 0 = lá thu bình thường, 1 = tím nhiễm + gân hồng phát sáng
uniform float infect = 0.0;
uniform vec3 infect_color : source_color = vec3(0.5, 0.16, 0.72);
uniform vec3 infect_vein : source_color = vec3(1.0, 0.35, 0.95);

varying float v_depth;
varying vec3 v_color;

void vertex() {
	float cell = INSTANCE_CUSTOM.r;
	vec2 off = vec2(mod(cell, 2.0), floor(cell / 2.0)) * 0.5;
	UV = UV * 0.5 + off;
	v_depth = INSTANCE_CUSTOM.g;
	v_color = COLOR.rgb;
	float az = (INSTANCE_CUSTOM.b - 0.5) * TAU;
	float el = (INSTANCE_CUSTOM.a - 0.5) * PI;
	vec3 out_dir = vec3(cos(el) * cos(az), sin(el), cos(el) * sin(az));
	NORMAL = normalize(mix(NORMAL, out_dir, round_normal));
}

void fragment() {
	vec4 t = texture(atlas, UV);
	ALBEDO = v_color * mix(1.0, t.r * 1.6, detail) * mix(1.0, 1.0 - inner_dark, v_depth);
	ALPHA = t.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	ROUGHNESS = 1.0;
	if (infect > 0.0) {
		float lum = dot(ALBEDO, vec3(0.3, 0.55, 0.15));
		ALBEDO = mix(ALBEDO, infect_color * (0.55 + lum * 1.6), infect);
		float vein = smoothstep(0.55, 0.9, t.r) * (0.55 + 0.45 * sin(TIME * 2.2 + v_depth * 9.0 + UV.x * 20.0));
		EMISSION = infect_vein * vein * 0.6 * infect * (1.0 - v_depth);
	}
	// mặt sau tấm lá hơi tối hơn
	if (!FRONT_FACING) {
		ALBEDO *= 0.8;
	}
}

void light() {
	float l = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	l = ceil(l * light_steps) / light_steps;
	DIFFUSE_LIGHT += (0.3 + 0.7 * l) * LIGHT_COLOR / PI * ATTENUATION;
}
