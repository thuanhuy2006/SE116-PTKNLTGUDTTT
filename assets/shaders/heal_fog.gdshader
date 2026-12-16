// Sương hồi máu của Nấm Hồi (12/2026) – lớp mặt phẳng nằm ngang có nhiễu trôi chậm (cùng kiểu NightFog ở cầu treo
// map Rừng) nhưng tròn, có màu, và MỎNG (density thấp) để Foxy / quái đi trong vẫn nhìn rõ.
// `fade` 0..1 (Quạt thổi tan → 0, tụ lại dần → 1), `hole` (x, z, bán kính) = lỗ do gió khoét, loang theo hướng gió.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_mix;

uniform vec4 fog_color : source_color = vec4(0.35, 0.95, 0.7, 1.0);
uniform float density = 0.32;
uniform float fade = 1.0;
uniform vec3 center = vec3(0.0);
uniform float radius = 6.0;
uniform float edge = 2.2;
uniform vec3 hole = vec3(0.0, 0.0, 0.0);
uniform sampler2D noise_tex : repeat_enable, filter_linear;
uniform float noise_offset = 0.0;

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = wpos.xz;
	float n1 = texture(noise_tex, p * 0.07 + vec2(TIME * 0.03 + noise_offset, TIME * 0.018)).r;
	float n2 = texture(noise_tex, p * 0.17 - vec2(TIME * 0.04, noise_offset)).r;
	float a = density * (0.45 + 0.55 * n1) * (0.75 + 0.25 * n2);
	float d = length(p - center.xz);
	a *= 1.0 - smoothstep(radius - edge, radius, d);
	if (hole.z > 0.01) {
		float dh = length(p - hole.xy);
		a *= smoothstep(hole.z * 0.6, hole.z, dh);
	}
	// viền sáng nhẹ ở mép sương cho dễ thấy phạm vi
	float rim = smoothstep(radius - edge, radius - edge * 0.4, d) * (1.0 - smoothstep(radius - edge * 0.4, radius, d));
	ALBEDO = fog_color.rgb * (1.0 + rim * 0.6);
	ALPHA = clamp((a + rim * 0.12 * density) * fade, 0.0, 1.0);
}
