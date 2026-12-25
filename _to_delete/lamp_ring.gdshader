// Vòng thắp đèn dưới chân đèn lồng (map Rừng đêm): vòng mờ = "đứng vào đây", phần sáng chạy vòng theo `progress` 0..1.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform float progress = 0.0;
uniform float seen = 0.0;      // độ rõ của cả vòng
uniform float deny = 0.0;      // hết ánh sáng: vòng nháy đỏ
uniform vec4 idle_color : source_color = vec4(1.0, 0.82, 0.45, 1.0);
uniform vec4 fill_color : source_color = vec4(1.0, 0.76, 0.28, 1.0);

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = fract(atan(p.x, -p.y) / TAU + 1.0);           // 0 ở phía bắc, chạy theo chiều kim đồng hồ
	float band = smoothstep(0.80, 0.85, r) * (1.0 - smoothstep(0.93, 0.98, r));
	float thin = smoothstep(0.85, 0.87, r) * (1.0 - smoothstep(0.90, 0.92, r));
	float on = progress <= 0.001 ? 0.0 : 1.0 - smoothstep(progress - 0.004, progress + 0.004, a);
	float head = progress <= 0.001 ? 0.0 : exp(-abs(a - progress) * 60.0) * band;
	float wash = (1.0 - smoothstep(0.0, 0.9, r)) * progress * 0.35;
	vec3 idle = mix(idle_color.rgb, vec3(1.0, 0.25, 0.2), deny) * thin * (0.35 + 0.5 * deny);
	vec3 fill = fill_color.rgb * (band * on * 1.15 + head * 1.4 + wash);
	ALBEDO = (idle * (1.0 - on * 0.8) + fill) * seen;
}
