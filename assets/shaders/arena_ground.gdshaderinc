// Nền do Boss làm biến đổi (rêu, cát, đá cháy) – phần tô của arena_overgrowth.
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float tex_scale = 0.16;
uniform vec4 tint : source_color = vec4(1.0);
uniform vec4 tint2 : source_color = vec4(1.0);      // loang màu thứ hai
uniform vec4 glow_color : source_color = vec4(1.0, 0.35, 0.05, 1.0);
uniform float glow = 0.0;                           // > 0: chỗ đỏ cam của ảnh phát sáng (dung nham trong khe đá)

varying vec2 ground_p;

vec3 ground_color(vec2 p, float n, out float hot) {
	vec3 t = texture(tex, p * tex_scale).rgb;
	hot = glow * smoothstep(0.10, 0.45, t.r - t.b) * (0.75 + 0.35 * sin(TIME * 1.3 + n * 14.0));
	return t * mix(tint.rgb, tint2.rgb, smoothstep(0.38, 0.62, n));
}
