// Mặt cắt gốc cây: vân vòng tuổi đồng tâm (hơi méo theo nhiễu), lõi sẫm ở tâm, viền vỏ ngoài.
// UV của mặt cắt: (0,0) – (1,1), tâm ở (0.5, 0.5), mép ở bán kính 0.5.
shader_type spatial;
render_mode diffuse_lambert_wrap, specular_disabled;

uniform vec3 wood_light : source_color = vec3(0.80, 0.60, 0.40);
uniform vec3 wood_dark : source_color = vec3(0.62, 0.42, 0.26);
uniform vec3 pith_color : source_color = vec3(0.45, 0.28, 0.16);
uniform vec3 bark_color : source_color = vec3(0.36, 0.20, 0.11);
// Số vòng tuổi từ tâm ra mép
uniform float ring_count = 6.0;
// Độ méo vòng tuổi
uniform float wobble = 0.06;
// Độ dày viền vỏ (theo bán kính 0..0.5)
uniform float bark_width = 0.07;
// Số bậc màu (vân cứng như texture gỗ pixel)
uniform float color_steps = 3.0;
uniform float seed = 0.0;

float hash(float n) { return fract(sin(n) * 43758.5453); }

void fragment() {
	vec2 p = UV - vec2(0.5);
	float ang = atan(p.y, p.x);
	float r = length(p);
	// Méo vòng theo góc (vài sóng sin với pha ngẫu nhiên)
	float w = sin(ang * 3.0 + seed * 6.1) * 0.5 + sin(ang * 5.0 + seed * 2.3) * 0.3 + sin(ang * 9.0 + seed) * 0.2;
	float rr = r * (1.0 + w * wobble) / (0.5 - bark_width);
	float ring = fract(rr * ring_count);
	// Vân sáng – tối, lượng tử hóa thành vài bậc
	float t = smoothstep(0.0, 0.35, ring) * (1.0 - smoothstep(0.55, 1.0, ring));
	t = floor(t * color_steps + 0.5) / color_steps;
	vec3 col = mix(wood_dark, wood_light, t);
	// Vết nứt khô tỏa từ tâm
	float crack = step(0.996, cos(ang + seed * 3.0)) * step(0.08, r) * step(r, 0.33);
	col = mix(col, pith_color, crack * 0.8);
	col = mix(pith_color, col, smoothstep(0.03, 0.05, r));
	col = mix(col, bark_color, smoothstep(0.5 - bark_width - 0.005, 0.5 - bark_width + 0.005, r));
	ALBEDO = col;
	ROUGHNESS = 1.0;
}
