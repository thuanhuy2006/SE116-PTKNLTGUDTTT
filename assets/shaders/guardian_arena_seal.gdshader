shader_type spatial;
// Ấn Hộ Vệ giữa sân (khắc phẳng). Ảnh mặt nạ: R = nét khắc, G = lòng biểu tượng, B = viền đồng; Bắc (−Z) ở phía trên ảnh.
// region_glow: độ sáng 4 phần (x Rừng – tây bắc, y Sa mạc – đông bắc, z Đầm lầy – tây nam, w Núi – đông nam).
render_mode cull_back, specular_disabled;

uniform sampler2D stone_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D mask_tex : filter_linear_mipmap, repeat_disable;
uniform vec3 tint : source_color = vec3(0.59, 0.565, 0.53);
uniform float stone_scale = 0.28;
uniform vec4 region_glow = vec4(0.0);
uniform vec3 forest_color : source_color = vec3(0.52, 0.80, 0.36);
uniform vec3 desert_color : source_color = vec3(0.94, 0.78, 0.36);
uniform vec3 swamp_color : source_color = vec3(0.28, 0.74, 0.64);
uniform vec3 mountain_color : source_color = vec3(0.50, 0.72, 0.95);
uniform vec3 bronze_color : source_color = vec3(0.55, 0.38, 0.16);
// bán kính trong / ngoài của 4 phần, tính theo UV từ tâm ảnh
uniform float ring_in = 0.134;
uniform float ring_out = 0.42;

varying vec2 xz;

void vertex() {
	xz = VERTEX.xz * stone_scale;
}

void fragment() {
	vec3 m = texture(mask_tex, UV).rgb;
	vec2 c = UV - vec2(0.5);
	vec2 side = step(vec2(0.0), c);     // x: đông, y: nam
	vec4 pick = vec4((1.0 - side.x) * (1.0 - side.y), side.x * (1.0 - side.y), (1.0 - side.x) * side.y, side.x * side.y);
	float r = length(c);
	float lit = dot(pick, region_glow) * step(ring_in, r) * step(r, ring_out);
	vec3 rc = forest_color * pick.x + desert_color * pick.y + swamp_color * pick.z + mountain_color * pick.w;
	vec3 col = texture(stone_tex, xz).rgb * tint;
	vec3 sym = mix(col * 0.42, rc * 0.75, lit);
	col = mix(col, col * 0.75 + rc * 0.14, lit);
	col *= 1.0 - 0.72 * m.r;
	col = mix(col, sym, m.g * (1.0 - m.r));
	col = mix(col, bronze_color, m.b);
	ALBEDO = col;
	EMISSION = rc * lit * (0.04 + 0.34 * m.g * (1.0 - m.r));
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
