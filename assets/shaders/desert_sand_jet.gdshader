// Cột cát kiểu vẽ tay (cùng phong cách với lốc `desert_vortex`): ống mảng màu 3 sắc, nét cọ ngắn hơi xoắn chạy theo dòng, có mặt
// sáng / mặt tối; ngọn toác thành từng lưỡi cát tỏe ra rồi rủ xuống. Một cột phun = vài ống lồng nhau (xem `SandFx.spout`).
// `flow` > 0 phun lên, < 0 rơi xuống. Lưới phẳng (UV = góc, độ cao) được cuốn thành ống ở vertex. Gốc = miệng hố / chỗ rơi.
shader_type spatial;
render_mode blend_mix, unshaded, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

#include "desert_sand_grain.gdshaderinc"

uniform sampler2D flow_tex : filter_linear_mipmap, repeat_enable;
uniform vec4 col_light : source_color = vec4(0.95, 0.79, 0.52, 1.0);
uniform vec4 col_mid : source_color = vec4(0.83, 0.62, 0.36, 1.0);
uniform vec4 col_dark : source_color = vec4(0.56, 0.37, 0.20, 1.0);
uniform vec3 tint : source_color = vec3(1.0);
uniform bool inside = false;                    // vẽ mặt trong (tối) hay mặt ngoài
uniform float radius = 1.4;
uniform float height = 6.0;
uniform vec3 widths = vec3(0.62, 0.50, 0.95);   // bề rộng (× radius) ở chân · thắt · ngọn
uniform float base = 0.0;                       // chân thấp hơn gốc bao nhiêu mét (chui xuống lòng hố)
uniform float droop = 0.0;                      // ngọn rủ xuống bao nhiêu (× height)
uniform float tongue = 0.55;                    // từ phần này trở lên thì toác thành lưỡi (≥ 1 = liền tới ngọn)
uniform float flow = 1.0;
uniform float grow = 1.0;                       // 0..1 cột đang cao tới đâu
uniform float gate = 1.0;
uniform float alpha = 0.96;
uniform float seed = 0.0;
uniform vec3 foxy = vec3(0.0, -200.0, 0.0);

varying vec3 wpos;
varying vec3 out_dir;

void vertex() {
	float a = UV.x * TAU;
	float s = 1.0 - UV.y;
	float t = TIME * flow;
	float g = max(grow, 0.02);
	float up = max(s - 0.45, 0.0) / 0.55;
	float w = s < 0.3 ? mix(widths.x, widths.y, smoothstep(0.0, 0.3, s)) : mix(widths.y, widths.z, pow((s - 0.3) / 0.7, 1.7));
	float h = s * height * g;
	// từng bướu cát chạy theo dòng + ống méo nhẹ
	float r = radius * w * (1.0 + 0.06 * sin(h * 1.9 - t * 11.0 + seed * 7.0) + 0.08 * sin(a * 3.0 + h * 0.7 - t * 4.0 + seed * 30.0) + 0.05 * sin(a * 5.0 - h * 1.3 + t * 3.0));
	r *= 1.0 + 0.16 * up * sin(a * 4.0 + seed * 17.0);
	vec3 p = vec3(cos(a) * r, h - base - droop * height * g * up * up, sin(a) * r);
	out_dir = normalize(vec3(cos(a), -0.35 * up * (1.0 - droop * 4.0), sin(a)));
	wpos = (MODEL_MATRIX * vec4(p, 1.0)).xyz;
	VERTEX = (VIEW_MATRIX * vec4(wpos, 1.0)).xyz;
	MODELVIEW_MATRIX = mat4(1.0);
}

void fragment() {
	vec3 o = normalize(out_dir);
	vec3 view = CAMERA_POSITION_WORLD - wpos;
	float face = dot(o, normalize(view));
	if ((face < 0.0) != inside) {
		discard;
	}
	float s = 1.0 - UV.y;
	float t = TIME * flow;
	float run = s * height * grow;
	float u = UV.x + run * 0.035;                                   // hơi xoắn
	float n1 = texture(flow_tex, vec2(u + seed, run * 0.07 - t * 0.45)).r;
	float n2 = texture(flow_tex, vec2(u * 2.0 + seed * 1.7, run * 0.13 - t * 0.85)).r;
	float wave = 0.5 + 0.5 * sin(TAU * (u * 3.0 + n1 * 1.7 + run * 0.10 - t * 0.35));
	float n3 = texture(flow_tex, vec2(u * 4.0 + seed * 2.3, run * 0.30 - t * 1.5)).r;
	float gr = sand_grain(UV.x, run - t * 7.0, 70.0);
	float d = wave * 0.16 + n1 * 0.26 + n2 * 0.34 + n3 * 0.24;
	float k = d + dot(o, normalize(vec3(-0.62, 0.42, 0.66))) * 0.32 - 0.05 + gr * 0.20 + (inside ? -0.22 : 0.0);
	vec3 col = mix(col_dark.rgb, col_mid.rgb, smoothstep(0.20, 0.52, k));
	col = mix(col, col_light.rgb, smoothstep(0.48, 0.86, k));
	// ngọn: mỗi hướng cao thấp khác nhau, toác dần thành lưỡi
	float reach = s + (texture(flow_tex, vec2(UV.x * 3.0 + seed, 0.37 + t * 0.10)).r - 0.5) * 0.40 * step(tongue, 0.999);
	float open_ = mix(-0.35, 0.74, smoothstep(tongue - 0.12, 1.0, reach));
	float a = smoothstep(open_, open_ + 0.30, d + gr * 0.28);
	a *= flow > 0.0 ? smoothstep(0.0, 0.05, s) * smoothstep(1.0, 0.95, s) : smoothstep(1.0, 0.8, s) * smoothstep(-0.02, 0.05, s);
	a *= smoothstep(0.02, 0.52, abs(face) + (d - 0.5) * 0.6 + gr * 0.25);     // mép sần, không thành ống nhẵn
	a *= alpha * gate;
	// cát thưa ra ngay trước mặt Foxy
	vec3 dir = -normalize(view);
	vec3 to = foxy - CAMERA_POSITION_WORLD;
	float ray = length(to - dir * dot(to, dir));
	float front = step(length(view), length(to) + 0.8);
	ALBEDO = col * tint;
	ALPHA = a * mix(1.0, mix(0.10, 1.0, smoothstep(0.5, 1.3, ray)), front);
}
