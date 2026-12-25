shader_type spatial;
// Nước đầm vòng quanh đảo giữa sân (Vua Đầm Lầy pha 2 ở Vô Tận). Lưới vành khuyên: UV.x = mét dọc vòng, UV.y = 0 ở đảo..1 ở rìa.
// Cũng là con sông phía Nam của Đấu trường Hộ Vệ (GuardianArena.set_river); `glow` > 0: tự sáng (sông dung nham lúc đánh Hỏa Long).
// Không trong suốt, không đọc bộ đệm màn hình (điện thoại).
render_mode depth_draw_opaque, diffuse_lambert, specular_schlick_ggx;
uniform sampler2D foam_tex : filter_linear_mipmap, repeat_enable;
uniform vec4 deep : source_color = vec4(0.055, 0.085, 0.06, 1.0);
uniform vec4 shallow : source_color = vec4(0.17, 0.215, 0.115, 1.0);
uniform vec4 foam : source_color = vec4(0.62, 0.68, 0.5, 1.0);
uniform float flow = 1.1;
uniform float glow = 0.0;

void fragment() {
	vec2 p = vec2(UV.x, UV.y * 7.0);
	float a = texture(foam_tex, p * vec2(0.055, 0.09) - vec2(TIME * flow * 0.055, 0.0)).r;
	float b = texture(foam_tex, p * vec2(0.13, 0.17) - vec2(TIME * flow * 0.075, TIME * 0.02)).r;
	float shore = smoothstep(0.22, 0.0, UV.y) + smoothstep(0.86, 1.0, UV.y);
	float lines = smoothstep(0.42, 0.75, a * b * 1.7 + shore * 0.35);
	ALBEDO = mix(deep.rgb, shallow.rgb, clamp(a * 0.7 + shore * 0.5, 0.0, 1.0)) + foam.rgb * lines * (0.16 + 0.4 * shore);
	EMISSION = ALBEDO * glow;
	ROUGHNESS = 0.35;
	SPECULAR = 0.3;
}
