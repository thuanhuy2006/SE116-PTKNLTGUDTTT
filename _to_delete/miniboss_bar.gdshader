// Thanh máu trên đầu MINIBOSS (MinibossBar): khung vàng vát nhọn, hai đầu cánh, vạch mốc hình thoi, vệt trắng tụt chậm.
// Một ô vuông = cả thanh (1 lần vẽ).
shader_type spatial;
render_mode unshaded, cull_disabled, depth_test_disabled, depth_draw_never, shadows_disabled, blend_mix;

uniform float hp = 1.0;
uniform float trail = 1.0;
uniform float flash = 0.0;
uniform float aspect = 7.0;                 // rộng / cao của ô
uniform vec2 marks = vec2(-1.0);            // mốc máu (0..1), âm = không có
uniform vec4 fill_a : source_color = vec4(0.45, 0.16, 0.85, 1.0);
uniform vec4 fill_b : source_color = vec4(0.86, 0.5, 1.0, 1.0);
uniform vec4 gold : source_color = vec4(0.93, 0.76, 0.4, 1.0);

float box(vec2 p, vec2 b, float cut) {
	vec2 d = abs(p) - b;
	float o = length(max(d, 0.0)) + min(max(d.x, d.y), 0.0);
	return max(o, (abs(p.x) + abs(p.y) - (b.x + b.y - cut)) * 0.7071);
}

void fragment() {
	vec2 p = vec2((UV.x - 0.5) * aspect, 0.5 - UV.y);   // đơn vị = chiều cao ô
	float px = fwidth(p.y) * 1.1;
	float hw = aspect * 0.5 - 0.62;
	vec3 col = vec3(0.0);
	float a = 0.0;
	// cánh hai đầu: 2 lông vũ xòe ra
	vec2 q = vec2(abs(p.x) - hw, p.y);
	for (int i = 0; i < 3; i++) {
		float an = 0.62 - float(i) * 0.62;
		vec2 d = vec2(cos(an), sin(an));
		float along = dot(q, d);
		float len = i == 1 ? 0.6 : 0.5;
		float w = 0.085 * smoothstep(-0.05, 0.18, along) * (1.0 - smoothstep(0.12, len, along));
		float dist = abs(dot(q, vec2(-d.y, d.x))) - w;
		float k = (1.0 - smoothstep(0.0, px, dist)) * step(0.0, along) * step(along, len);
		col = mix(col, gold.rgb * mix(1.0, 0.65, along / len), k);
		a = max(a, k);
	}
	// khung
	float d0 = box(p, vec2(hw, 0.24), 0.14);
	float k0 = 1.0 - smoothstep(0.0, px, d0);
	col = mix(col, gold.rgb * mix(0.62, 1.12, UV.y < 0.5 ? 1.0 : 0.0), k0);
	a = max(a, k0);
	float d1 = box(p, vec2(hw - 0.07, 0.17), 0.10);
	float k1 = 1.0 - smoothstep(0.0, px, d1);
	float u = clamp((p.x + hw - 0.07) / (2.0 * hw - 0.14), 0.0, 1.0);
	vec3 inner = vec3(0.05, 0.03, 0.09);
	inner = mix(inner, vec3(1.0, 0.95, 0.85), step(u, trail) * 0.85);
	vec3 f = mix(fill_a.rgb, fill_b.rgb, u) * mix(0.72, 1.25, smoothstep(-0.17, 0.17, p.y));
	f = mix(f, vec3(1.0), flash * 0.7);
	inner = mix(inner, f, step(u, hp));
	col = mix(col, inner, k1);
	// mốc máu: thoi vàng
	for (int i = 0; i < 2; i++) {
		float m = i == 0 ? marks.x : marks.y;
		if (m > 0.0) {
			float mx = -hw + 0.07 + m * (2.0 * hw - 0.14);
			float dm = (abs(p.x - mx) * 1.5 + abs(p.y)) - 0.3;
			float km = 1.0 - smoothstep(0.0, px, dm);
			vec3 mc = dm > -0.09 ? vec3(0.12, 0.07, 0.05) : (hp > m + 0.001 ? gold.rgb * 1.1 : vec3(0.42, 0.36, 0.42));
			col = mix(col, mc, km);
			a = max(a, km);
		}
	}
	ALBEDO = col;
	ALPHA = a;
}
