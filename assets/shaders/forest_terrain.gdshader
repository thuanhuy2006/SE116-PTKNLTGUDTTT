// Địa hình forest_main kiểu vẽ tay – dùng cho mọi ô của assets/meshlib/forest_ground_library.meshlib.
// Mặt ngang (nền, mặt bậc thang): cỏ làm nền, trộn đất lộ / lá khô / rêu theo bản đồ trộn
//   forest_main_splat.png (R đất, G lá khô, B rêu – tạo bằng tools/build_forest_ground_splat.gd).
// Mặt đứng (vách, thành bậc): texture đá, chiếu theo mặt phẳng đứng; mép trên cùng của vách có viền cỏ.
// Mọi texture chiếu theo tọa độ thế giới (không lặp theo ô 2 m). `*_scale` = số lần lặp / mét.
shader_type spatial;
render_mode cull_disabled;

uniform sampler2D grass_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D dirt_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D leaves_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D rock_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D splat_tex : filter_linear;
uniform sampler2D mask_noise : filter_linear, repeat_enable;
// Vùng phủ của splat_tex trên thế giới: (x0, z0, rộng, sâu) – tool ghi tự động
uniform vec4 splat_rect = vec4(-48.0, -24.0, 300.0, 200.0);

uniform float grass_scale = 0.25;
// Màu cỏ: nhân vào texture (đậm + ấm hơn texture gốc)
uniform vec4 grass_tint : source_color = vec4(0.84, 0.86, 0.66, 1.0);
// Loang sáng tối theo vùng (vài chục mét): hệ số sáng nhỏ nhất / lớn nhất và kích thước vùng
uniform float grass_dark = 0.78;
uniform float grass_light = 1.08;
uniform float region_scale = 0.025;
// Vùng ấm (ngả vàng) xen vùng mát (xanh đậm)
uniform vec4 grass_warm : source_color = vec4(1.06, 1.0, 0.82, 1.0);
uniform vec4 grass_cool : source_color = vec4(0.9, 1.0, 0.95, 1.0);
// Rêu = chính texture cỏ nhuộm olive tối (cùng nét vẽ, không lệch phong cách)
uniform vec4 moss_tint : source_color = vec4(0.62, 0.66, 0.4, 1.0);
uniform float dirt_scale = 0.25;
uniform float leaves_scale = 0.3;
// Đá vách: lặp theo ngang / dọc (texture đá không vuông)
uniform vec2 rock_scale = vec2(0.22, 0.3);
// Độ mạnh từng lớp (nhân vào giá trị trong splat)
uniform float dirt_strength = 1.0;
uniform float leaves_strength = 1.0;
uniform float moss_strength = 0.65;
// Độ loang lổ mép giữa các lớp (theo nhiễu + vân texture)
uniform float edge_breakup = 0.9;
uniform float edge_softness = 0.1;
// Viền cỏ mép trên vách: tỉ lệ chiều cao ô vách trên cùng (ô cao 2 m → 0.12 ≈ 25 cm, có loang)
uniform float grass_lip = 0.12;

varying vec3 wpos;
varying vec3 wnorm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

float layer(float v, float n) {
	return smoothstep(0.5 - edge_softness, 0.5 + edge_softness, v + (n - 0.5) * edge_breakup);
}

float n3_pre(vec2 p) {
	return texture(mask_noise, p * 0.3 + vec2(0.5, 0.2)).r;
}

vec3 ground(vec2 p) {
	vec3 grass_raw = texture(grass_tex, p * grass_scale).rgb;
	float r1 = texture(mask_noise, p * region_scale + vec2(0.17, 0.43)).r;
	float r2 = texture(mask_noise, p * region_scale * 0.7 + vec2(0.71, 0.29)).r;
	vec3 grass = grass_raw * grass_tint.rgb * mix(grass_dark, grass_light, smoothstep(0.25, 0.75, r1));
	grass *= mix(grass_cool.rgb, grass_warm.rgb, smoothstep(0.3, 0.7, r2));
	vec3 dirt = texture(dirt_tex, p * dirt_scale).rgb;
	vec4 leaves = texture(leaves_tex, p * leaves_scale);
	vec3 moss = grass_raw * moss_tint.rgb * mix(0.9, 1.05, n3_pre(p));
	vec3 s = texture(splat_tex, (p - splat_rect.xy) / splat_rect.zw).rgb;
	float n1 = texture(mask_noise, p * 0.08).r;
	float n2 = texture(mask_noise, p * 0.11 + vec2(0.31, 0.77)).r;
	float n3 = texture(mask_noise, p * 0.09 + vec2(0.63, 0.21)).r;
	float gl = dot(grass, vec3(0.333));
	vec3 col = grass;
	col = mix(col, moss, layer(s.b * moss_strength, n3) * 0.85);
	col = mix(col, dirt, layer(s.r * dirt_strength, mix(n1, gl * 2.0, 0.3)));
	col = mix(col, leaves.rgb, layer(s.g * leaves_strength, n2) * leaves.a);
	return col;
}

void fragment() {
	vec3 col;
	if (wnorm.y > 0.5) {
		col = ground(wpos.xz);
	} else {
		vec2 uv = abs(wnorm.x) > abs(wnorm.z) ? wpos.zy : wpos.xy;
		col = texture(rock_tex, uv * rock_scale).rgb;
		// Viền cỏ ở mép trên vách: chỉ các ô wall_top* được đánh dấu bằng vertex color
		// (tools/build_forest_ground_library.gd ghi COLOR = (1, độ cao trong ô 0..1, 0); ô khác không có màu = trắng)
		float is_top = COLOR.r * (1.0 - COLOR.b);
		float n = texture(mask_noise, uv * 0.5).r;
		float lip = is_top * smoothstep(1.0 - grass_lip * (0.5 + n), 1.0 - grass_lip * (0.5 + n) + 0.03, COLOR.g);
		col = mix(col, texture(grass_tex, uv * grass_scale).rgb * 0.8, lip);
	}
	ALBEDO = col;
	ROUGHNESS = 0.9;
	SPECULAR = 0.2;
}
