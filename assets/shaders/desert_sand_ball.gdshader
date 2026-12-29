// Khối cát nén Thú đội sọ bắn ra: tảng cát lổn nhổn quay quanh trục bay (+Z), phía sau rã dần thành hạt. Mặt lấm tấm hạt, có sáng tối
// như một khối đặc; mép rã theo từng hạt chứ không mờ như mây.
shader_type spatial;
render_mode blend_mix, unshaded, depth_draw_never, cull_back, shadows_disabled, fog_disabled;

uniform vec4 col_light : source_color = vec4(1.0, 0.84, 0.54, 1.0);
uniform vec4 col_mid : source_color = vec4(0.86, 0.61, 0.34, 1.0);
uniform vec4 col_dark : source_color = vec4(0.50, 0.31, 0.17, 1.0);
uniform vec3 tint : source_color = vec3(1.0);
uniform float tail = 0.75;      // đuôi dài thêm mấy lần bán kính
uniform float gate = 1.0;

varying vec3 dirv;
varying vec3 wpos;

float h3(vec3 p) { p = fract(p * vec3(0.1031, 0.1030, 0.0973)); p += dot(p, p.yzx + 33.33); return fract((p.x + p.y) * p.z); }
float vn(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h3(i), h3(i + vec3(1, 0, 0)), f.x), mix(h3(i + vec3(0, 1, 0)), h3(i + vec3(1, 1, 0)), f.x), f.y),
			mix(mix(h3(i + vec3(0, 0, 1)), h3(i + vec3(1, 0, 1)), f.x), mix(h3(i + vec3(0, 1, 1)), h3(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}
// quay quanh trục bay, càng về đuôi càng trễ → vân xoắn nhẹ
vec3 spin(vec3 d) {
	float a = TIME * 9.0 + d.z * 1.1;
	return vec3(d.x * cos(a) - d.y * sin(a), d.x * sin(a) + d.y * cos(a), d.z) + 20.0;
}

void vertex() {
	vec3 d = normalize(VERTEX);
	dirv = d;
	float back = max(-d.z, 0.0);
	vec3 p = d * (0.80 + 0.36 * vn(spin(d) * 2.1));
	p.z -= back * back * tail;
	p.xy *= 1.0 - 0.35 * back * back;
	VERTEX = p * mix(0.6, 1.0, gate);
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 d = normalize(dirv);
	vec3 s = spin(d);
	float lump = vn(s * 3.2);
	float grit = vn(s * 11.0);
	float grain = h3(floor(s * 26.0));
	vec3 n = normalize(cross(dFdx(wpos), dFdy(wpos)));
	vec3 v = normalize(CAMERA_POSITION_WORLD - wpos);
	n *= sign(dot(n, v));
	float lit = clamp(dot(n, normalize(vec3(-0.5, 0.8, 0.35))) * 0.5 + 0.5, 0.0, 1.0);
	float k = lit * 0.78 + (lump - 0.5) * 0.34 + (grit - 0.5) * 0.22 + (grain - 0.5) * 0.20;
	vec3 c = mix(col_dark.rgb, col_mid.rgb, smoothstep(0.18, 0.55, k));
	ALBEDO = mix(c, col_light.rgb, smoothstep(0.55, 0.95, k)) * tint;
	// đuôi + viền rã thành hạt
	float solid = smoothstep(-1.0, -0.15, d.z) + clamp(dot(n, v), 0.0, 1.0) * 0.35;
	ALPHA = smoothstep(0.0, 0.16, solid - (grain * 0.6 + grit * 0.4) * 0.85) * gate;
}
