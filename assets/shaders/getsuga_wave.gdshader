shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never;

uniform vec4 core_color : source_color = vec4(0.95, 1.0, 1.0, 1.0);
uniform vec4 mid_color : source_color = vec4(0.22, 0.78, 1.0, 1.0);
uniform vec4 tail_color : source_color = vec4(0.08, 0.25, 0.95, 1.0);
uniform float intensity : hint_range(0.2, 8.0) = 3.2;
uniform float fade_alpha : hint_range(0.0, 1.0) = 1.0;
uniform float scroll_speed : hint_range(0.5, 12.0) = 5.5;
uniform float edge_soft_sides : hint_range(0.0, 1.0) = 0.0;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash12(i);
	float b = hash12(i + vec2(1.0, 0.0));
	float c = hash12(i + vec2(0.0, 1.0));
	float d = hash12(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void fragment() {
	// UV.x = dọc theo cánh cung (0 = đáy/đầu, 1 = đầu kia); UV.y = từ mép lưỡi chém (0) về đuôi năng lượng (1)
	float arc_t = UV.x;
	float tail_t = UV.y;

	// Mép lưỡi chém cực sắc ở tail_t ~ 0, mỏng dần ở hai đầu sừng liềm
	float horn_taper = sin(clamp(arc_t, 0.0, 1.0) * PI);
	horn_taper = pow(max(horn_taper, 0.0), 0.38);

	// Các dải tia năng lượng phóng ra phía sau theo dòng chảy Getsuga
	float streak_noise = vnoise(vec2(arc_t * 18.0, tail_t * 6.0 - TIME * scroll_speed));
	float fine_noise = vnoise(vec2(arc_t * 36.0 + 3.7, tail_t * 11.0 - TIME * (scroll_speed * 1.35)));
	float streaks = smoothstep(0.25, 0.85, mix(streak_noise, fine_noise, 0.45));

	// Mép trước chói lọi + phần thân ánh xanh cuộn chảy
	float razor_edge = exp(-tail_t * 14.0) * (0.8 + 0.4 * horn_taper);
	float body_band = exp(-tail_t * 2.8) * (0.45 + 0.75 * streaks) * horn_taper;
	float wisp_tail = (1.0 - smoothstep(0.18, 0.98, tail_t)) * streaks * horn_taper;

	vec3 col = mix(tail_color.rgb, mid_color.rgb, clamp(1.0 - tail_t * 1.15, 0.0, 1.0));
	col = mix(col, core_color.rgb, clamp(razor_edge * 1.35, 0.0, 1.0));

	float alpha = (razor_edge * 1.25 + body_band * 0.85 + wisp_tail * 0.5) * fade_alpha;
	if (edge_soft_sides > 0.5) {
		alpha *= horn_taper;
	}
	alpha = clamp(alpha, 0.0, 1.0);
	ALBEDO = col * intensity * (0.65 + razor_edge * 1.4 + body_band * 0.6);
	ALPHA = alpha;
}
