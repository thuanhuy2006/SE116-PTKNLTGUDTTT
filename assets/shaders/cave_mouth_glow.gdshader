// Màn sáng lấp lòng cửa hang ngoài trời map Núi (`CaveMouth`): che kín lòng vòm (sau cửa chỉ là đất – vào cửa là
// dịch chuyển sang scene hang). Đục ở giữa, mép mờ hòa vào trụ vòm; lõi sáng ở thấp giữa cửa như ánh sáng từ sâu
// trong hang hắt ra, quanh lõi là các vòng tối dần (gợi chiều sâu), tia sáng tỏa từ lõi, sương sáng trôi ra.
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 glow : source_color = vec4(1.0, 0.75, 0.45, 1.0);
uniform vec4 core : source_color = vec4(1.0, 0.95, 0.85, 1.0);
uniform vec4 rim : source_color = vec4(0.12, 0.08, 0.05, 1.0);
uniform float power = 1.0;
uniform float ray_count = 9.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}
float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) { v += a * vnoise(p); p = p * 2.03 + vec2(1.7, 9.2); a *= 0.5; }
	return v;
}

void fragment() {
	// x: −1..1 ngang, y: 0 chân cửa → 1 đỉnh
	vec2 p = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y);
	// lõi sáng thấp, hơi dẹt (như cuối đường hầm nhìn từ trên xuống)
	vec2 c = vec2(0.0, 0.34);
	vec2 q = (p - c) * vec2(1.0, 1.25);
	float r = length(q);
	float ang = atan(q.y, q.x);

	// nền: viền tối ở mép → màu hang → lõi nhỏ trắng ấm (dốc gắt – thấy rõ "miệng sáng" giữa khung tối)
	float depth = clamp(1.0 - r / 1.05, 0.0, 1.0);
	vec3 col = mix(rim.rgb, glow.rgb * 0.45, smoothstep(0.0, 0.35, depth));
	col = mix(col, glow.rgb * 0.95, smoothstep(0.3, 0.7, depth));
	col = mix(col, core.rgb * 1.15, smoothstep(0.72, 0.95, depth));

	// vòng tối nhẹ quanh lõi (khung đá trong hầm) trôi dần ra ngoài
	float rings = 0.5 + 0.5 * sin(r * 13.0 - TIME * 1.1 + fbm(q * 3.0) * 2.0);
	col *= mix(1.0, 0.7 + 0.3 * rings, smoothstep(0.15, 0.45, r) * (1.0 - smoothstep(0.85, 1.1, r)));

	// tia sáng tỏa từ lõi, đổi độ dài chậm
	float rays = pow(0.5 + 0.5 * sin(ang * ray_count + fbm(vec2(ang * 2.0, TIME * 0.25)) * 4.0), 10.0);
	rays *= smoothstep(0.95, 0.2, r) * smoothstep(0.05, 0.25, r) * (0.5 + 0.5 * fbm(vec2(ang * 3.0, TIME * 0.4)));
	col += mix(glow.rgb, core.rgb, 0.5) * rays * 0.45;

	// sương sáng trôi lên / ra hai bên
	float mist = fbm(vec2(p.x * 2.2, p.y * 1.6 - TIME * 0.22)) * fbm(vec2(p.x * 3.5 + TIME * 0.1, p.y * 2.5));
	col += mix(glow.rgb, core.rgb, 0.4) * smoothstep(0.15, 0.45, mist) * 0.22 * smoothstep(1.1, 0.3, r);

	// nhấp nháy nhẹ
	col *= 0.93 + 0.07 * sin(TIME * 1.7) + 0.03 * sin(TIME * 4.3);

	// đục giữa, mép trái / phải / trên mờ dần vào sau trụ vòm (mép dưới giữ đục – sát đất)
	float edge = smoothstep(1.0, 0.86, abs(p.x)) * smoothstep(1.0, 0.88, p.y);
	ALBEDO = col * mix(0.35, 1.0, power);
	ALPHA = edge;
}
