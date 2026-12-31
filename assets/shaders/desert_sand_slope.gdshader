// Mặt cát trên sườn vách (SandFalls): cát nằm yên + các dòng cát chảy xuống. UV.x ngang 0..1 · UV.y mét dọc dòng.
shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha;
#include "res://assets/shaders/desert_sand_grain.gdshaderinc"
uniform sampler2D sand_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D puff_tex : filter_linear_mipmap, repeat_enable;
uniform float flow = 0.35;      // 0 cát nằm yên · 1 cả dốc đang đổ
uniform float run = 0.0;        // quãng đường cát đã trượt (m)
uniform vec4 sand_tint : source_color = vec4(1.18, 0.82, 0.66, 1.0);
uniform vec4 lit : source_color = vec4(0.90, 0.70, 0.45, 1.0);
varying vec3 wp; varying float deep;
void vertex() { deep = VERTEX.z; wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float u = UV.x * 2.0 - 1.0;
	float s = UV.y;                                    // mét dọc dốc, 0 = đầu dốc
	float n = texture(puff_tex, wp.xz * 0.12).r;
	vec3 col = texture(sand_tex, wp.xz * 0.22).rgb * sand_tint.rgb * 0.86 * (0.90 + 0.12 * n);
	float a1 = texture(puff_tex, vec2(wp.x * 0.24 + 0.1 * sin(s * 0.7), (s - run) * 0.024)).r;
	float a2 = texture(puff_tex, vec2(wp.x * 0.62, (s - run * 1.3) * 0.045 + 0.4)).r;
	float st = smoothstep(0.15, 0.85, a1 * 0.6 + a2 * 0.4);
	float gr = sand_grain(UV.x, s - run, 70.0);
	float mid = 1.0 - smoothstep(mix(0.05, 0.75, flow), mix(0.42, 1.05, flow), abs(u + 0.12 * sin(s * 1.1)));
	float live = mid * mix(smoothstep(0.25, 1.05, st + gr * 0.5) * mix(0.55, 0.9, flow), smoothstep(0.0, 0.7, st + gr * 0.4 + 0.2), smoothstep(0.35, 1.0, flow)) * smoothstep(16.4, 12.6, s + st * 1.5);
	col = mix(col * mix(1.0, 0.88, mid * 0.6), lit.rgb * vec3(1.10, 0.86, 0.70) * (0.74 + 0.42 * st + gr * 0.3), live * 0.9);
	ALBEDO = col * smoothstep(-7.2, -5.0, deep);      // đầu dòng ở sâu trong bóng tối, không thấy chỗ bắt đầu
	ALPHA = smoothstep(0.2, 2.6, s) * smoothstep(17.4, 14.4, s + 1.6 * (n - 0.5)) * smoothstep(1.0, 0.62, abs(u) + (n - 0.5) * 0.3);
	ROUGHNESS = 0.95; SPECULAR = 0.05;
}
