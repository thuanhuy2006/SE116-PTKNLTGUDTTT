// Biển cát lún quanh các mái nhà (khu hầm cuối): cát sụt chậm về phía nam, vài chỗ xoáy trũng – nhìn là biết không đứng được.
// Mép tan về đúng màu cát nền. COLOR.r của lưới = độ sâu (0 sát bờ, 1 giữa biển).
shader_type spatial;
render_mode cull_disabled;

#include "desert_sand_ground.gdshaderinc"

uniform float speed = 0.55;
uniform float cell = 11.0;          // cỡ ô đặt xoáy (m)

varying vec3 wpos;
varying float mid;

vec2 hash2(vec2 p) {
	return fract(sin(vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)))) * 43758.5453);
}

void vertex() {
	mid = COLOR.r;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += (texture(mask_noise, wpos.xz * 0.018 + vec2(0.0, -TIME * 0.012)).r - 0.5) * 0.5 * mid;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = wpos.xz;
	// xoáy: mỗi ô một tâm lệch ngẫu nhiên
	vec2 id = floor(p / cell);
	vec2 c = (id + 0.28 + 0.44 * hash2(id)) * cell;
	vec2 d = p - c;
	float r = length(d) / (1.5 + 1.3 * hash2(id + 7.0).x);
	float swirl = (1.0 - smoothstep(0.25, 1.0, r)) * step(0.35, hash2(id + 3.0).y);
	float a = swirl * 1.7;
	vec2 q = c + mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * d;
	vec2 drift = vec2(0.06, -1.0) * TIME * speed;
	vec3 still = sand_at(p);
	vec3 col = sand_at(q + drift);
	// gờ cát sụt: lưỡi cong rộng, mép mềm, trôi về nam
	float bend = (texture(mask_noise, p * vec2(0.020, 0.012)).r - 0.5) * 9.0;
	float w = (q.y + drift.y) * 1.5 + bend + 1.2 * sin(q.x * 0.22 + bend);
	float brk = smoothstep(0.40, 0.62, texture(mask_noise, vec2(q.x * 0.045, (q.y + drift.y) * 0.03) + 0.2).r);
	col *= 1.0 + brk * (0.13 * pow(0.5 + 0.5 * sin(w), 3.0) - 0.20 * pow(0.5 + 0.5 * sin(w - 1.4), 3.0));
	// lòng xoáy: vòng cát trôi vào tâm
	float ring = sin(log(max(r, 0.05)) * 9.0 + TIME * 1.6 + atan(d.y, d.x) * 2.0);
	col *= 1.0 + swirl * 0.14 * ring;
	col *= 1.0 - 0.55 * swirl * (1.0 - smoothstep(0.0, 0.7, r));
	float deep = smoothstep(0.05, 0.7, mid);
	col *= mix(1.0, 0.84, deep);
	col = mix(still, col, deep);
	ALBEDO = col * sand_region(p);
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	ROUGHNESS = 0.95;
	SPECULAR = 0.08;
}
