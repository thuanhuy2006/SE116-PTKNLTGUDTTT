// Cát giống hệt desert_terrain_mesh (cùng ảnh, cùng tọa độ thế giới) – dùng chung cho mặt cát lún và cát vun quanh giếng.
uniform sampler2D sand_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D mask_noise : filter_linear, repeat_enable;
uniform float sand_scale = 0.22;
uniform vec4 sand_tint : source_color = vec4(1.02, 0.96, 0.86, 1.0);
uniform float sand_dark = 0.86;
uniform float sand_light = 1.08;
uniform float region_scale = 0.022;
uniform vec4 sand_warm : source_color = vec4(1.05, 0.99, 0.88, 1.0);
uniform vec4 sand_cool : source_color = vec4(0.94, 0.94, 0.98, 1.0);

vec3 sand_at(vec2 p) {
	return texture(sand_tex, p * sand_scale).rgb;
}

vec3 sand_region(vec2 p) {
	float r1 = texture(mask_noise, p * region_scale + vec2(0.17, 0.43)).r;
	float r2 = texture(mask_noise, p * region_scale * 0.7 + vec2(0.71, 0.29)).r;
	return sand_tint.rgb * mix(sand_dark, sand_light, smoothstep(0.25, 0.75, r1)) * mix(sand_cool.rgb, sand_warm.rgb, smoothstep(0.3, 0.7, r2));
}
