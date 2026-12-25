shader_type spatial;
// Dấu Hộ Vệ giữa sân (khắc phẳng): mặt nạ cáo + chín đuôi. Ảnh mặt nạ: R = nét khắc, G = thân đuôi, B = đồng; Bắc (−Z) ở phía trên ảnh.
// region_glow: độ sáng theo vùng quái đang đánh (x Rừng, y Sa mạc, z Đầm lầy, w Núi) – cả chín đuôi nhuộm màu vùng đó.
render_mode cull_back, specular_disabled;

uniform sampler2D stone_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D mask_tex : filter_linear_mipmap, repeat_disable;
uniform vec3 tint : source_color = vec3(0.59, 0.565, 0.53);
uniform float stone_scale = 0.28;
uniform vec4 region_glow = vec4(0.0);
uniform vec3 forest_color : source_color = vec3(0.52, 0.80, 0.36);
uniform vec3 desert_color : source_color = vec3(0.90, 0.56, 0.32);
uniform vec3 swamp_color : source_color = vec3(0.28, 0.74, 0.64);
uniform vec3 mountain_color : source_color = vec3(0.50, 0.72, 0.95);
uniform vec3 bronze_color : source_color = vec3(0.56, 0.42, 0.24);

varying vec2 xz;

void vertex() {
	xz = VERTEX.xz * stone_scale;
}

void fragment() {
	vec3 m = texture(mask_tex, UV).rgb;
	float carve = texture(mask_tex, UV + vec2(0.0022, 0.0026)).r - m.r;     // mép nét khắc phía đông nam bắt nắng, phía tây bắc tối
	float lit = clamp(dot(region_glow, vec4(1.0)), 0.0, 1.0);
	vec3 rc = forest_color * region_glow.x + desert_color * region_glow.y + swamp_color * region_glow.z + mountain_color * region_glow.w;
	vec3 stone = texture(stone_tex, xz).rgb;
	float old = texture(stone_tex, xz * 0.31 + vec2(0.37, 0.11)).r;          // mảng mòn cỡ vài mét
	float wear = smoothstep(0.50, 0.66, old);                                // 1 = màu khảm bạc đi, lộ đá
	vec3 col = stone * tint * 0.92;
	vec3 base = col;
	vec3 tail = mix(col * 0.46, mix(col * 0.55, stone * rc * 0.5, 0.62), lit);
	col = mix(col, mix(tail, base * 0.8, wear * 0.45), m.g);
	col = mix(col, mix(bronze_color * (0.35 + 0.75 * stone.r), base * 0.72, wear * 0.4), m.b);
	col *= 1.0 - 0.66 * m.r;
	col *= 1.0 + 0.30 * clamp(-carve, -0.5, 1.0) * (1.0 - m.r);
	ALBEDO = col;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
