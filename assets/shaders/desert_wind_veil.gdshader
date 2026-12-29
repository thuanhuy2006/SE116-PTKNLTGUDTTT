// Màn bụi mỏng bị gió kéo qua, che nhẹ màn hình (`SandWind`): một tấm ngang trên đầu Foxy, hoa văn theo tọa độ thế giới nên không dính ống kính.
// Chỉ là những dải rất mềm kéo dài theo gió – không vân cuộn, không khối. Quanh Foxy mỏng hơn hẳn.
shader_type spatial;
render_mode blend_mix, unshaded, depth_test_disabled, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform sampler2D dust_tex : filter_linear_mipmap, repeat_enable;
uniform vec4 col : source_color = vec4(0.99, 0.82, 0.55, 1.0);
uniform vec3 wind = vec3(-0.42, 0.0, 0.91);
uniform vec3 foxy;
uniform float dist = 0.0;
uniform float amount = 0.1;          // chỗ dày nhất che bao nhiêu
uniform float clear_mid = 0.3;       // giữa khung hình còn bao nhiêu phần

varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float u = dot(at, wind);
	float v = dot(at, vec3(wind.z, 0.0, -wind.x));
	float bend = 1.6 * sin(u * 0.11 + dist * 0.02);
	float a = textureLod(dust_tex, vec2((u - dist * 0.80) * 0.011, (v + bend) * 0.040), 3.0).r;
	float b = textureLod(dust_tex, vec2((u - dist * 1.15) * 0.020 + 0.37, (v + bend * 1.4) * 0.095), 2.6).g;
	float k = smoothstep(0.30, 0.74, a * 0.62 + b * 0.38);
	vec2 q = SCREEN_UV * 2.0 - 1.0;
	float mid = mix(clear_mid, 1.0, smoothstep(0.15, 0.95, length(q * vec2(1.0, 0.92))));
	ALBEDO = col.rgb;
	ALPHA = amount * (0.22 + 0.78 * k) * mid;
}
