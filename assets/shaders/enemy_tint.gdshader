// Lớp phủ màu cho quái dùng model (.glb) – ForestEnemy gắn vào material_overlay của mọi mesh:
// nháy trắng khi trúng đòn, nháy đỏ khi báo đòn, sáng trắng khi thanh tẩy. tint.a = độ mạnh (0 = tắt).
// infection (0..1, 12/2026): dấu hiệu bị nhiễm – viền tím phát sáng + gân tím nhấp nháy chạy trên thân (cộng sáng).
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_back, shadows_disabled, fog_disabled;

uniform vec4 tint : source_color = vec4(1.0, 1.0, 1.0, 0.0);
uniform float infection = 0.0;
uniform float steady = 0.0;	// đứng vững sau khi tỉnh choáng: viền cam (như enemy_body)
uniform vec4 infect_color : source_color = vec4(0.72, 0.18, 1.0, 1.0);
uniform float vein_scale = 7.0;
uniform float seed = 0.0;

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
	vec3 col = tint.rgb * tint.a;
	if (infection > 0.001) {
		float f = 1.0 - abs(dot(normalize(NORMAL), normalize(VIEW)));
		float rim = pow(f, 2.4);
		vec3 q = lp * vein_scale + vec3(seed);
		float n = vnoise(q) * 0.65 + vnoise(q * 2.1) * 0.35;
		float vein = 1.0 - smoothstep(0.0, 0.045, abs(n - 0.5));
		float pulse = 0.55 + 0.45 * sin(TIME * 3.2 - lp.y * 5.0 + seed);
		col += infect_color.rgb * infection * (rim * 0.75 + vein * 0.85 * pulse);
	}
	if (steady > 0.001) {
		float e = 1.0 - abs(dot(normalize(NORMAL), normalize(VIEW)));
		col += vec3(1.0, 0.66, 0.20) * steady * (smoothstep(0.25, 0.8, e) * 1.1 + 0.42) * (0.75 + 0.25 * sin(TIME * 11.0));
	}
	ALBEDO = col;
}
