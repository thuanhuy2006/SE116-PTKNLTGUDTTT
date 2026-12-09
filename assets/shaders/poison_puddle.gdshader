shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

// VŨNG ĐỘC (12/2026): vệt loang viền răng cưa mềm (nhiễu theo góc), vân độc xoáy chậm bên trong, viền sáng,
// bọt nổi lên rồi vỡ (ô lưới ngẫu nhiên). Dùng trên PlaneMesh vuông cạnh 2 × bán kính (UV 0..1).
uniform vec4 color_deep : source_color = vec4(0.22, 0.04, 0.34, 0.85);
uniform vec4 color_mid : source_color = vec4(0.55, 0.18, 0.85, 0.85);
uniform vec4 color_bright : source_color = vec4(0.55, 0.95, 0.30, 1.0);
uniform float fade : hint_range(0.0, 1.0) = 1.0;
uniform float seed = 0.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int k = 0; k < 4; k++) {
		v += a * vnoise(p);
		p *= 2.03;
		a *= 0.5;
	}
	return v;
}

void fragment() {
	vec2 c = UV * 2.0 - 1.0;
	float r = length(c);
	float ang = atan(c.y, c.x);
	// viền loang không tròn đều
	float edge = 0.80 + 0.13 * fbm(vec2(ang * 1.6 + seed, seed * 0.7)) + 0.03 * sin(TIME * 1.5 + ang * 5.0);
	float mask = 1.0 - smoothstep(edge - 0.06, edge, r);
	if (mask <= 0.001) {
		discard;
	}
	// vân độc xoáy chậm
	float t = TIME * 0.35;
	vec2 sw = vec2(c.x * cos(t * 0.6) - c.y * sin(t * 0.6), c.x * sin(t * 0.6) + c.y * cos(t * 0.6));
	float n = fbm(sw * 3.2 + vec2(t, -t * 0.7) + seed);
	vec3 col = mix(color_deep.rgb, color_mid.rgb, smoothstep(0.35, 0.7, n));
	// gân sáng xanh độc
	float vein = smoothstep(0.035, 0.0, abs(n - 0.55));
	col = mix(col, color_bright.rgb, vein * 0.75);
	// viền sáng quanh mép
	float rim = smoothstep(edge - 0.16, edge - 0.03, r) * mask;
	col = mix(col, color_bright.rgb, rim * 0.55);
	// bọt: ô lưới, mỗi ô 1 bọt phồng rồi vỡ theo nhịp riêng
	vec2 g = UV * 6.0;
	vec2 cell = floor(g);
	float h = hash(cell + seed);
	vec2 bp = vec2(0.3) + 0.4 * vec2(hash(cell + 3.1), hash(cell + 7.7));
	float life = fract(TIME * (0.35 + 0.5 * h) + h * 7.0);
	float br = 0.08 + 0.22 * life;
	float d = length(fract(g) - bp);
	float bubble = smoothstep(0.035, 0.0, abs(d - br)) * (1.0 - life) * step(0.45, h);
	col = mix(col, color_bright.rgb * 1.2, bubble);
	ALBEDO = col;
	ALPHA = mask * mix(color_deep.a, 1.0, rim * 0.5 + bubble) * fade;
}
