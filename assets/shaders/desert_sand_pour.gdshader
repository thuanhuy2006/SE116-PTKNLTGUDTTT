// Khối cát đổ theo sườn vách rồi tràn qua khe (SandFalls): mũi cuộn dày, phía sau thưa dần thành vệt mỏng rồi tan.
// PT = PATH của components/desert/sand_falls.gd (sửa thì sửa cả hai và FALL_PATH trong build_remake_kit.py).
// Lưới phẳng: UV.x ngang -1..1 · UV.y dọc (0 = đuôi, 1 = mũi). Gốc = chân dòng cát, chạy theo +Z.
shader_type spatial;
render_mode blend_mix, unshaded, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
#include "res://assets/shaders/desert_sand_grain.gdshaderinc"
uniform sampler2D puff_tex : filter_linear_mipmap, repeat_enable;
uniform float tail = -9.0;      // phần sau mốc này (so với mũi) đã tan
uniform sampler2D flow_tex : filter_linear_mipmap, repeat_enable;
uniform float head = 5.0;
uniform float back = 9.0;
uniform float power = 1.0;
uniform float gate = 1.0;
uniform float high = 1.6;       // cao của khối cát
uniform float wide = 1.7;
uniform float dens = 1.0;
uniform float seed = 0.0;
uniform vec4 lit : source_color = vec4(0.90, 0.70, 0.45, 1.0);
uniform vec4 mid : source_color = vec4(0.74, 0.51, 0.29, 1.0);
uniform vec4 dark : source_color = vec4(0.47, 0.29, 0.15, 1.0);
varying float u; varying float rel; varying float zz; varying float rise; varying float w;
const vec2 PT[11] = {vec2(-8.60, 8.50), vec2(-5.20, 8.10), vec2(-4.40, 7.20), vec2(-3.50, 5.80), vec2(-2.70, 4.45), vec2(-1.90, 3.35), vec2(-1.10, 2.35), vec2(-0.30, 1.45), vec2(0.70, 0.62), vec2(1.80, 0.12), vec2(4.40, -0.10)};
float prof(float z) {
	float y = PT[0].y;
	for (int i = 0; i < 10; i++) {
		float t = clamp((z - PT[i].x) / (PT[i + 1].x - PT[i].x), 0.0, 1.0);
		y += (PT[i + 1].y - PT[i].y) * mix(t, smoothstep(0.0, 1.0, t), 0.6);
	}
	return y;
}
float smoke(vec2 p) { return smoothstep(0.08, 0.92, texture(puff_tex, p).r * 0.68 + texture(puff_tex, p * 2.3 + 0.37).r * 0.32); }
void vertex() {
	u = UV.x * 2.0 - 1.0;
	rel = mix(-back, 1.1, pow(UV.y, 0.62));
	zz = head + rel;
	w = wide * mix(0.50, 1.0, smoothstep(-2.0, 4.6, zz)) * mix(1.12, 1.0, smoothstep(-6.0, -1.0, rel));
	float body = smoothstep(1.0, -0.55, rel) * mix(0.30, 1.0, smoothstep(-5.5, -0.9, rel));
	float roll = textureLod(puff_tex, vec2(u * 0.10 + seed, rel * 0.055 + TIME * 0.35), 3.0).r - 0.5;
	float roll2 = textureLod(puff_tex, vec2(u * 0.22 + seed, rel * 0.13 + TIME * 0.6), 3.0).r - 0.5;
	float dome = sqrt(max(1.0 - u * u, 0.0));
	rise = body * dome;
	vec3 p = vec3(u * w * (1.0 + 0.35 * roll), 0.10 + prof(zz + roll * 0.9) + high * mix(1.0, 1.4, smoothstep(2.0, 6.5, zz)) * power * rise * (1.0 + 1.1 * roll + 0.7 * roll2), zz + roll * 0.9);
	VERTEX = p;
}
void fragment() {
	float across = u * w;
	// mũi cuộn: khối bụi lăn tới; thân: vệt cát kéo dài theo hướng phụt
	vec2 p = vec2(across * 0.075 + seed, rel * 0.050 + TIME * 0.24);
	float n = smoke(p);
	float relief = clamp((n - smoke(p + vec2(-0.016, 0.020))) * 2.4, -1.0, 1.0);
	float st = texture(puff_tex, vec2(across * 0.21 + seed + (n - 0.5) * 0.03, zz * 0.016 - TIME * 0.42)).r * 0.6
			+ texture(puff_tex, vec2(across * 0.47 + seed, zz * 0.030 - TIME * 0.62)).r * 0.4;
	st = smoothstep(0.12, 0.88, st);
	float k = smoothstep(-3.6, -0.9, rel);                    // 0 thân · 1 mũi
	float tex = mix(st, n, k);
	float gr = sand_grain(UV.x, zz - TIME * 7.0, 90.0);
	float front = smoothstep(1.0, -0.55, rel + 1.3 * u * u - (n - 0.5) * 1.5);
	float end = smoothstep(tail, tail + 4.5, rel);
	float side = 1.0 - smoothstep(0.42, 1.0, abs(u) + (tex - 0.5) * 0.26);
	float d = front * end * side * mix(0.72, 1.0, k) * dens;
	float a = smoothstep(0.06, 0.95, d + (tex - 0.5) * 0.62 * (1.0 - 0.45 * d) + gr * 0.42 * (1.0 - 0.6 * d));
	a *= smoothstep(-6.4, -4.6, zz) * smoothstep(0.0, 0.08, UV.y);
	float light = 0.31 + relief * 0.80 * mix(0.35, 1.0, k) + (tex - 0.5) * mix(0.70, 0.62, k) + (st - 0.5) * 0.25 * k + 0.20 * rise + gr * 0.26 - 0.34 * smoothstep(-0.2, 0.9, rel);
	vec3 col = mix(dark.rgb, mid.rgb, smoothstep(0.0, 0.42, light));
	col = mix(col, lit.rgb, smoothstep(0.38, 1.0, light));
	ALBEDO = col;
	ALPHA = a * 0.95 * gate;
}
