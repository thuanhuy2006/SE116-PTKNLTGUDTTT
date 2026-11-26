shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

// Bọt nước quanh bè đang trôi (SwampRaft): sóng mũi ở mép bắc (bè "đi" về −Z), bọt men hai mạn trôi về +Z,
// vệt sóng chữ V + vệt xoáy phía sau đuôi bè. Tọa độ cục bộ của bè (mặt phẳng XZ). `scroll` = quãng nước đã trôi.
uniform vec2 half_size = vec2(8.0, 7.0);
uniform float scroll = 0.0;
uniform float strength : hint_range(0.0, 1.0) = 1.0;
uniform vec4 foam_color : source_color = vec4(0.84, 0.88, 0.74, 0.8);

varying vec3 lp;

void vertex() {
	lp = VERTEX;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	vec2 q = lp.xz;
	vec2 d = abs(q) - half_size;
	float out_d = length(max(d, 0.0)) + min(max(d.x, d.y), 0.0);
	if (out_d < -0.1) {
		discard;
	}
	vec2 sp = vec2(q.x * 1.4, (q.y - scroll) * 0.75);
	float n = noise(sp * 1.2) * 0.55 + noise(sp * 2.9 + 7.0) * 0.45;
	// bọt sát mạn, đậm ở mũi (bắc)
	float bow = smoothstep(half_size.y * 0.4, -half_size.y, q.y);
	float edge = exp(-max(out_d, 0.0) * (2.2 - bow * 1.2)) * (0.55 + 0.75 * bow);
	// sau đuôi (nam): 2 vệt sóng tỏa chữ V + vệt xoáy giữa
	float t = max(q.y - half_size.y, 0.0);
	float tail = step(half_size.y - 0.5, q.y);
	float vline = exp(-abs(abs(q.x) - (half_size.x * 0.85 + t * 0.35)) * 1.6) * exp(-t * 0.07);
	float mid = exp(-pow(q.x / (half_size.x * 0.9), 2.0) * 2.0) * exp(-t * 0.12) * 0.6;
	float f = edge + tail * (vline + mid);
	float a = smoothstep(0.42, 0.72, f * n * 1.5);
	a += smoothstep(0.6, 1.4, f) * 0.18;   // lớp loang mờ
	ALBEDO = foam_color.rgb;
	ALPHA = clamp(a, 0.0, 1.0) * foam_color.a * strength;
}
