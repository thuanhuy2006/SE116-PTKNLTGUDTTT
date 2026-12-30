// Thân quái gộp 1 lần vẽ (EnemyBody, 12/2026): thay cho 5–10 bề mặt màu phẳng của model + 2 lớp phủ
// (enemy_infect_darken, enemy_tint) + lớp nháy trắng – mỗi quái từ ~20 lần vẽ còn 1.
// Mesh do EnemyBody.merged() dựng: COLOR.rgb = màu vật liệu × màu đỉnh (bóng khe), UV.x = độ phát sáng.
// Lớp phủ cũ trộn SAU tone mapping, ở đây trộn trước → hệ số 1,15 / 1,18 bù phần tone mapping nén lại
// (đo bằng cách chụp hai bản cùng chỗ, lệch màu trung bình ≤ 0,05).
shader_type spatial;
render_mode cull_disabled;

uniform vec4 tint : source_color = vec4(1.0, 1.0, 1.0, 0.0);	// nháy khi báo đòn / trúng đòn, a = độ mạnh
uniform float infection = 0.0;
uniform vec4 infect_color : source_color = vec4(0.72, 0.18, 1.0, 1.0);
uniform float vein_scale = 7.0;
uniform float seed = 0.0;
uniform vec4 dark_color : source_color = vec4(0.16, 0.07, 0.24, 1.0);
uniform float dark_strength = 0.32;
uniform float gain = 1.0;	// nhân sáng màu thân (quái tối ở map đêm)
uniform float flash = 0.0;	// nháy trắng lúc trúng đòn (CombatFeelVfx)

varying vec3 lp;

void vertex() {
	lp = VERTEX;
}

float hash3(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.1, 0.2, 0.3));
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float vnoise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash3(i), hash3(i + vec3(1, 0, 0)), f.x),
			mix(hash3(i + vec3(0, 1, 0)), hash3(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash3(i + vec3(0, 0, 1)), hash3(i + vec3(1, 0, 1)), f.x),
			mix(hash3(i + vec3(0, 1, 1)), hash3(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void fragment() {
	vec3 base = COLOR.rgb * gain;
	vec3 glow = base * UV.x;
	float dark = dark_strength * infection;
	float k = (1.0 - dark) * (1.0 - flash);
	vec3 add = dark_color.rgb * 1.15 * dark * (1.0 - flash) + vec3(1.15 * flash) + tint.rgb * tint.a * 1.18;
	if (infection > 0.001) {
		float f = 1.0 - abs(dot(normalize(NORMAL), normalize(VIEW)));
		float rim = pow(f, 2.4);
		vec3 q = lp * vein_scale + vec3(seed);
		float n = vnoise(q) * 0.65 + vnoise(q * 2.1) * 0.35;
		float vein = 1.0 - smoothstep(0.0, 0.045, abs(n - 0.5));
		float pulse = 0.55 + 0.45 * sin(TIME * 3.2 - lp.y * 5.0 + seed);
		add += infect_color.rgb * 1.12 * infection * (rim * 0.75 + vein * 0.85 * pulse);
	}
	ALBEDO = base * k;
	// UV.y: 0 = mặc định (nhám 0,78, không kim loại); còn lại phần nguyên = kim loại × 20, phần lẻ = độ nhám
	bool pbr = UV.y > 0.001;
	ROUGHNESS = pbr ? fract(UV.y) : 0.78;
	METALLIC = pbr ? floor(UV.y) / 20.0 : 0.0;
	EMISSION = glow * k + add;
}
