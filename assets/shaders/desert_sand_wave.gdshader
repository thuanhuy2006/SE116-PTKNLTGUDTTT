// Ngọn sóng cát Nhân Sư quạt qua khe giữa hai mái (khu hầm cuối): thân là cát thật cuộn lên, mỏng dần ở hai đầu và chân, sống sóng sáng.
// UV.x 0..1 dọc bề ngang · UV.y 0 = chân sau, ~0,6 = sống sóng, 1 = chân trước
shader_type spatial;
render_mode cull_disabled, shadows_disabled, depth_draw_opaque;

#include "desert_sand_ground.gdshaderinc"

uniform float fade = 1.0;

varying vec3 lpos;

void vertex() {
	float wob = texture(mask_noise, vec2(UV.x * 0.35, UV.y * 0.3 - TIME * 0.9)).r - 0.5;
	VERTEX += NORMAL * wob * 0.5 * smoothstep(0.05, 0.4, UV.y) * smoothstep(1.0, 0.7, UV.y);
	lpos = VERTEX;
}

void fragment() {
	vec2 q = vec2(lpos.x, UV.y * 3.4 - TIME * 3.2);
	vec3 col = sand_at(q);
	float n = texture(mask_noise, vec2(lpos.x * 0.22, UV.y * 0.55 - TIME * 0.75)).r;
	float n2 = texture(mask_noise, vec2(lpos.x * 0.5 + 0.3, UV.y * 0.9 - TIME * 1.3)).r;
	float crest = smoothstep(0.34, 0.60, UV.y) * smoothstep(0.86, 0.66, UV.y);
	float under = smoothstep(0.70, 0.84, UV.y);          // lòng sóng phía trước: tối
	float streak = smoothstep(0.38, 0.66, texture(mask_noise, vec2(lpos.x * 0.55, UV.y * 0.16 - TIME * 0.5)).r);      // cát bị cuốn ngược lên sống sóng
	col *= mix(0.85, 1.35, crest) * mix(1.0, 0.72, under) * mix(0.80, 1.22, streak) * (0.86 + 0.28 * n);
	col += vec3(0.16, 0.13, 0.08) * smoothstep(0.50, 0.75, n2) * crest;
	ALBEDO = col * sand_region(q) * 1.0;
	EMISSION = col * vec3(1.0, 0.93, 0.80) * (0.16 + 0.14 * crest);
	float side = smoothstep(0.0, 0.22, UV.x) * smoothstep(1.0, 0.78, UV.x);
	float foot = smoothstep(0.0, 0.34, UV.y) * smoothstep(1.0, 0.86, UV.y);
	ALPHA = clamp((side * foot * 1.7 - (1.0 - n) * 0.75 * (1.0 - side * foot)), 0.0, 1.0) * fade;
	ROUGHNESS = 0.95;
	SPECULAR = 0.05;
}
