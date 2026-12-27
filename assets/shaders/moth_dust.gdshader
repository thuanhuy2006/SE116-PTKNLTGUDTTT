// Làn sóng phấn của Bướm đêm (MothDustWave): một nan quạt trên đất (crest_mode 0) + gờ phấn dựng đứng ở đầu sóng (crest_mode 1).
// Không đọc ảnh màn hình / độ sâu – dùng được trên điện thoại.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_mix;

uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec4 dust_color : source_color = vec4(0.62, 0.42, 1.0, 1.0);
uniform vec4 crest_color : source_color = vec4(0.95, 0.88, 1.0, 1.0);
uniform float crest_mode = 0.0;
uniform float front = 0.0;        // bán kính đầu sóng (m)
uniform float half_angle = 0.65;  // rad
uniform float rest_amount = 0.6; // độ đậm phấn đọng sau sóng
uniform float fade = 1.0;         // phấn đọng tan dần
uniform float wave = 1.0;         // độ mạnh đầu sóng (tắt khi chạy hết tầm)

varying vec3 lp;

void vertex() {
	lp = VERTEX;
}

void fragment() {
	float n = texture(noise_tex, UV * vec2(1.3, 0.6) + vec2(TIME * 0.05, -TIME * 0.25)).r;
	if (crest_mode > 0.5) {
		float side = smoothstep(0.0, 0.12, UV.x) * smoothstep(0.0, 0.12, 1.0 - UV.x);
		float n2 = texture(noise_tex, vec2(UV.x * 2.2, UV.y * 0.5 + TIME * 0.9)).r;
		float h = 1.0 - smoothstep(0.15, 0.55 + 0.5 * n2, UV.y);
		ALBEDO = mix(crest_color.rgb * 1.25, dust_color.rgb, UV.y);
		ALPHA = clamp(h * side * wave * 0.95, 0.0, 1.0);
	} else {
		float r = length(lp.xz);
		float a = abs(atan(lp.x, lp.z)) / half_angle;
		float side = 1.0 - smoothstep(0.78, 1.0, a + (n - 0.5) * 0.25);
		float band = smoothstep(front - 1.5, front - 0.1, r) * (1.0 - smoothstep(front - 0.1, front + 0.15, r)) * wave;
		float n3 = texture(noise_tex, lp.xz * 0.16 + vec2(TIME * 0.03, 0.0)).r;
		float rest = (1.0 - smoothstep(front - 0.6, front, r)) * smoothstep(0.8, 2.0, r) * smoothstep(0.25, 0.7, n3) * fade * rest_amount;
		ALBEDO = mix(dust_color.rgb, crest_color.rgb, clamp(band + n3 * 0.3, 0.0, 1.0));
		ALPHA = clamp(max(band, rest) * side, 0.0, 1.0);
	}
}
