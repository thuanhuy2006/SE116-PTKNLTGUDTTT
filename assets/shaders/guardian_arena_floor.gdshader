shader_type spatial;
// Sàn lát vòng của Đấu trường Hộ Vệ. Mỗi viên là 1 mảnh mesh: UV 0..1 trong viên (khe), COLOR = sắc riêng từng viên
// → không phải tính vòng / khe / nhiễu bằng công thức cho từng điểm ảnh (sàn phủ ~90% khung hình).
render_mode cull_back, specular_disabled;

uniform sampler2D stone_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D slab_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 tint : source_color = vec3(0.63, 0.60, 0.56);
uniform float stone_scale = 0.28;

varying vec2 xz;

void vertex() {
	xz = VERTEX.xz * stone_scale;
}

void fragment() {
	ALBEDO = texture(stone_tex, xz).rgb * texture(slab_tex, UV).rgb * COLOR.rgb * tint;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
