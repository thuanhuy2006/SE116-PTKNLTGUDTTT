// Mặt cát lún (12/2026, map Sa mạc làm lại): đĩa cát trũng thành phễu, cát sụt từng bậc rồi trôi về tâm.
// Cát rìa đĩa tô y như desert_terrain_mesh (cùng ảnh, cùng tọa độ thế giới) nên không thấy mép ghép với địa hình.
//   open  0 = phẳng lì như cát thường · 1 = phễu sâu `depth`
//   grow  phần đĩa đang xoáy, loang từ tâm ra rìa (cảnh lún khu 1)
//   bulge cát phồng lên khi hố phun
//   cone  1 = phễu dốc thẳng kiểu hang kiến sư tử (hố thường) · 0 = lòng chảo thoải (bãi lún khu 1, giếng)
// Mesh: SandPit.disc_mesh – đĩa bán kính 1, node tự co giãn bằng `radii`.
shader_type spatial;
render_mode cull_disabled;

#include "desert_sand_ground.gdshaderinc"

uniform vec2 radii = vec2(2.5);
uniform float depth = 1.3;
uniform float open : hint_range(0.0, 1.0) = 1.0;
uniform float grow : hint_range(0.05, 1.0) = 1.0;
uniform float bulge = 0.0;
uniform float shaft_radius = 0.0;   // > 0: lòng giếng thẳng đứng ở giữa (m)
uniform float shaft_depth = 0.0;
uniform float swirl_speed = 1.0;
uniform float cone = 0.0;
uniform float shade = 0.42;         // tâm hố tối đi bao nhiêu
uniform vec3 glow : source_color = vec3(0.0);
uniform float stir = 0.0;           // > 0: mặt cát đã xoáy nhẹ dù chưa trũng (báo trước hố sập)
// đường lát đá chạy ngang tấm cát (bãi khu 1) – cát xoáy tới đâu gạch bị nuốt tới đó
uniform float heap = 0.0;           // > 0: ụ cát bị đùn từ dưới lên (quái sắp trồi) – cát ẩm sẫm, lổn nhổn, mép vãi không đều
uniform float road = 0.0;           // 0 = không có đường
uniform sampler2D paving_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform float paving_scale = 0.24;
uniform vec4 paving_tint : source_color = vec4(1.0, 0.94, 0.82, 1.0);

varying vec3 wpos;
varying float rho;      // 0 tâm … 1 rìa đĩa
varying vec2 lpos;      // mét, quanh tâm

void vertex() {
	rho = length(VERTEX.xz);
	lpos = VERTEX.xz * radii;
	VERTEX.xz = lpos;
	float r = rho / max(grow, 0.05);
	float bowl = 1.0 - smoothstep(0.0, 1.0, r);
	float c = clamp(1.0 - pow(max(r, 0.0) / 0.893, 1.25), 0.0, 1.0);
	c = c * c / (c + 0.07) * 1.07;
	float y = -depth * open * mix(bowl * 0.55 + bowl * bowl * 0.45, c, cone);
	y += bulge * bowl * bowl;
	if (shaft_radius > 0.0) {
		y -= shaft_depth * (1.0 - smoothstep(shaft_radius * 0.92, shaft_radius * 1.12, length(lpos)));
	}
	VERTEX.y += y;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

vec2 turn(vec2 p, float a) {
	float c = cos(a);
	float s = sin(a);
	return vec2(c * p.x - s * p.y, s * p.x + c * p.y);
}

void fragment() {
	vec2 origin = wpos.xz - lpos;
	float r = clamp(rho / max(grow, 0.05), 0.0, 1.6);
	float ang = atan(lpos.y, lpos.x);
	float turnv = ang / TAU;                            // nhân với số nguyên thì không lộ đường nối
	float L = log(max(r, 0.03));
	float t = TIME * swirl_speed;

	// mép hố lở lói, không tròn đều
	vec2 dir = vec2(cos(ang), sin(ang));
	float wob = texture(mask_noise, origin * 0.013 + dir * 0.11).r - 0.5;
	float wob2 = texture(mask_noise, origin * 0.017 + dir * 0.31 + 0.4).r - 0.5;
	float lip = 0.85 + 0.20 * wob + 0.07 * wob2;
	float act = max(open, stir) * (1.0 - smoothstep(lip - 0.05, lip, r));

	vec3 tint = sand_region(wpos.xz);
	vec3 still = sand_at(wpos.xz);

	// hạt cát trôi về tâm: hai pha so le hòa vào nhau (không bị kéo giãn mãi)
	vec3 moving = vec3(0.0);
	for (int i = 0; i < 2; i++) {
		float ph = fract(t * 0.30 + 0.5 * float(i));
		float w = 1.0 - abs(ph * 2.0 - 1.0);
		vec2 q = turn(lpos, -0.35 * (ph - 0.5)) * (1.0 + 0.7 * (ph - 0.5));
		moving += sand_at(origin + q * 1.3 + vec2(3.7, 1.9) * float(i)) * w;
	}
	// bậc cát sụt: vòng gờ đứt quãng trôi dần vào tâm – mặt trên sáng, chân gờ sẫm (toàn hàm mượt, không có đường gãy)
	float wav = texture(mask_noise, dir * 0.07 + vec2(L * 0.05, 0.3)).r - 0.5;
	float st = (L * 1.9 + t * 0.20 + wav * 2.6) * TAU;
	float brk = smoothstep(0.36, 0.62, texture(mask_noise, dir * 0.15 + vec2(0.7 + L * 0.12 + t * 0.013, 0.2)).r);
	float hi = pow(0.5 + 0.5 * sin(st), 3.0);
	float lo = pow(0.5 + 0.5 * sin(st + 1.9), 5.0);
	moving *= 1.0 + brk * (0.12 * hi - 0.24 * lo) * smoothstep(0.05, 0.25, r);
	// rãnh hạt chảy dọc sườn phễu
	float rill = texture(mask_noise, vec2(turnv * 6.0 + L * 0.30, L * 0.30 + t * 0.055)).r * 0.5
			+ texture(mask_noise, vec2(turnv * 13.0 + L * 0.50 + 0.3, L * 0.55 + t * 0.09)).r * 0.5;
	moving *= mix(1.0, mix(0.90, 1.06, smoothstep(0.34, 0.66, rill)), 1.0 - 0.6 * smoothstep(0.4, 0.85, r));

	vec3 col = mix(still, moving, act) * tint;
	if (road > 0.0) {
		float n0 = texture(mask_noise, wpos.xz * 0.045 + 0.13).r - 0.5;
		float n2 = texture(mask_noise, wpos.xz * 0.11 + vec2(0.31, 0.77)).r;
		float s = smoothstep(1.9, 0.7, abs(lpos.y + 0.25) + n0 * 3.4) * 0.8;
		float pv = smoothstep(0.38, 0.62, s + (n2 - 0.5) * 0.85) * (1.0 - smoothstep(0.02, 0.18, act));
		col = mix(col, texture(paving_tex, wpos.xz * paving_scale).rgb * paving_tint.rgb, pv * road);
	}
	if (heap > 0.0) {
		float lump = texture(mask_noise, wpos.xz * 0.34).r;
		float fine = texture(mask_noise, wpos.xz * 0.95 + 0.4).r;
		float rim = 0.74 + 0.5 * wob + 0.55 * (lump - 0.5);
		if (r > rim) {
			discard;
		}
		float dug = 1.0 - smoothstep(rim - 0.35, rim, r);
		col *= mix(1.0, 0.50 + 0.34 * smoothstep(0.32, 0.68, lump) + 0.22 * (fine - 0.5), heap * dug);
	}
	// gờ mép: ngoài sáng (cát đùn), trong sẫm (vừa sụt)
	float e = r - lip;
	col *= 1.0 + open * (0.10 * smoothstep(0.0, 0.015, e) * (1.0 - smoothstep(0.015, 0.09, e)) - 0.30 * smoothstep(-0.10, -0.012, e) * (1.0 - smoothstep(-0.012, 0.004, e)));
	float core = 1.0 - smoothstep(0.0, 0.85, r);
	col *= 1.0 - shade * open * mix(core * core, pow(clamp(1.0 - r / 0.9, 0.0, 1.0), 0.8), cone);
	// lỗ hút ở đáy phễu
	col *= 1.0 - 0.65 * open * (1.0 - smoothstep(0.02, 0.13, r)) * step(shaft_radius, 0.0);

	if (shaft_radius > 0.0) {
		float deep = 1.0 - smoothstep(shaft_radius * 0.8, shaft_radius * 1.25, length(lpos));
		// cát đổ xuống lòng giếng thành vệt
		float fall = texture(mask_noise, vec2(turnv * 12.0, TIME * 0.9 * swirl_speed + length(lpos) * 0.2)).r;
		col = mix(col, col * mix(0.10, 0.42, smoothstep(0.45, 0.8, fall)), deep * open);
	}
	vec3 fn = normalize(cross(dFdy(wpos), dFdx(wpos)));
	if (dot(fn, CAMERA_POSITION_WORLD - wpos) < 0.0) {
		fn = -fn;
	}
	ALBEDO = col;
	EMISSION = glow * open * core;
	NORMAL = normalize((VIEW_MATRIX * vec4(fn, 0.0)).xyz);
	ROUGHNESS = 0.9;
	SPECULAR = 0.15;
}
