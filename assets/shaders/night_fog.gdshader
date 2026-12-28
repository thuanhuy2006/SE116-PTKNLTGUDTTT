// Sương đêm phủ một vùng (NightFog): lớp mặt phẳng nằm ngang có nhiễu trôi chậm,
// khoét "lỗ" sáng quanh các điểm (Foxy, đàn đom đóm, vệt đom đóm bay qua).
// Dùng được với GL Compatibility (không cần volumetric fog).
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_mix;

uniform vec4 fog_color : source_color = vec4(0.5, 0.56, 0.7, 1.0);
uniform float density = 0.9;
// 0 = tắt (ban ngày), 1 = dày nhất
uniform float fade = 1.0;
// Vùng sương (x0, z0, x1, z1) – mép mỏng dần trong `edge` mét
uniform vec4 rect = vec4(0.0, 0.0, 10.0, 10.0);
uniform float edge = 3.0;
uniform sampler2D noise_tex : repeat_enable, filter_linear;
uniform float noise_offset = 0.0;
// Lỗ sương: (x, z, bán kính, độ trong 0..1)
uniform int hole_count = 0;
uniform vec4 holes[64];
// Camera nghiêng nhìn từ phía nam: lỗ trên lớp sương cao h mét phải dời về phía camera (+Z) h·cot(góc chúc)
uniform float hole_shift_z = 0.0;
// 0 = sương mỏng có nhiễu (mặc định), 1 = đặc như bóng tối (map Rừng đêm) – lỗ sáng viền gọn hơn
uniform float solid = 0.0;
// Sương quanh nguồn sáng ánh lên màu này (a = độ mạnh, 0 = tắt – mặc định như cũ)
uniform vec4 light_tint : source_color = vec4(1.0, 0.8, 0.45, 0.0);

// Sóng sương (FogWave): sương dày sẵn, bị hút quang trong wave_suck giây trước mặt sóng (x = fronts[i], chạy về tây).
// wave_on 0 = sương thường
uniform float wave_on = 0.0;
uniform float wave_base = 0.0;
uniform float wave_speed = 10.0;
uniform float wave_suck = 2.0;
uniform float wave_edge = 0.5;
uniform float fronts[4];

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = wpos.xz;
	float n1 = texture(noise_tex, p * 0.035 + vec2(TIME * 0.012 + noise_offset, TIME * 0.007)).r;
	float n2 = texture(noise_tex, p * 0.09 - vec2(TIME * 0.018, noise_offset)).r;
	float a = density * (0.72 + 0.28 * n1) * (0.85 + 0.15 * n2);
	a = mix(a, density * (0.94 + 0.06 * n1), solid);
	float ex = min(p.x - rect.x, rect.z - p.x);
	float ez = min(p.y - rect.y, rect.w - p.y);
	a *= smoothstep(0.0, edge, min(ex, ez));
	if (wave_on > 0.5) {
		float clr = 0.0;
		for (int i = 0; i < 4; i++) {
			float tau = (fronts[i] - p.x + (n1 - 0.5) * 4.0) / wave_speed;
			clr = max(clr, (1.0 - smoothstep(wave_suck, wave_suck + wave_edge, tau)) * smoothstep(-0.25, 0.0, tau));
		}
		float env = max(wave_base, 1.0 - clr);
		a *= env;
	}
	float glow = 0.0;
	for (int i = 0; i < 64; i++) {
		if (i >= hole_count) {
			break;
		}
		vec4 h = holes[i];
		h.w -= step(1.5, h.w);      // + 1 = ánh trăng (chỉ night_fog_v2 đổi màu)
		float d = length(p - (h.xy + vec2(0.0, hole_shift_z)));
		float clear = 1.0 - smoothstep(h.z * mix(0.45, 0.72, solid), h.z, d);
		a *= 1.0 - clear * h.w;
		glow = max(glow, (1.0 - smoothstep(h.z * 0.85, h.z * 1.35, d)) * h.w);
	}
	ALBEDO = mix(fog_color.rgb, light_tint.rgb, glow * light_tint.a);
	ALPHA = clamp(a * fade, 0.0, 1.0);
}
