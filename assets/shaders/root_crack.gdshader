shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// Vết nứt đất chạy tới trước khi rễ gai trồi (ThornLash). UV.y = 0 ở gốc → 1 ở đầu xa; `front` = đầu vết nứt đang chạy tới.
uniform float front = 0.0;
uniform float len = 10.0;
uniform float fade = 1.0;
uniform float seed = 0.0;
uniform float heat = 0.0;	// 0..1 sắp trồi

float h(float x) { return fract(sin(x * 91.7 + seed * 13.1) * 4375.5); }
float n(float x) { float i = floor(x); float f = fract(x); f = f * f * (3.0 - 2.0 * f); return mix(h(i), h(i + 1.0), f); }

void fragment() {
	float m = UV.y * len;
	float x = (UV.x - 0.5) * 2.0;
	float c = (n(m * 1.9) - 0.5) * 0.5 + (n(m * 5.3) - 0.5) * 0.25;
	float d = abs(x - c);
	float w = 0.1 + 0.12 * n(m * 3.1 + 7.0) + 0.06 * heat;
	float br = 1.0 - smoothstep(0.0, 0.07, abs(abs(x - c) - fract(m * 0.8) * 0.9) + step(0.5, h(floor(m * 0.8))) * 9.0);
	float crack = max(1.0 - smoothstep(w * 0.6, w, d), br * 0.8);
	float soil = (1.0 - smoothstep(w, w + 0.45, d)) * (0.6 + 0.4 * n(m * 9.0 + x * 4.0));
	float on = 1.0 - smoothstep(front - 0.5, front, m);
	vec3 glow = mix(vec3(0.45, 0.14, 0.75), vec3(1.0, 0.55, 1.0), heat);
	ALBEDO = mix(vec3(0.33, 0.25, 0.19), mix(vec3(0.03, 0.01, 0.05), glow, (1.0 - smoothstep(0.0, w * 0.75, d)) * (0.55 + 0.45 * heat)), crack);
	ALPHA = clamp(max(crack, soil * 0.75), 0.0, 1.0) * on * fade * smoothstep(0.0, 0.6, m);
}
