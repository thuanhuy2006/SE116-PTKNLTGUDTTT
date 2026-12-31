// Vách đá có cát tràn (fall_cliff_*): đá vách hang chiếu 3 mặt + cát đọng. COLOR: R = cát phủ, G = sáng tối, B = chìm vào bóng tối (mặt trên lùi vào trong).
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D rock_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D sand_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec4 cliff_tint : source_color = vec4(0.74, 0.58, 0.46, 1.0);
uniform vec4 sand_tint : source_color = vec4(1.18, 0.82, 0.66, 1.0);
varying vec3 wp; varying vec3 wn;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = normalize(MODEL_NORMAL_MATRIX * NORMAL); }
void fragment() {
	vec3 k = pow(COLOR.rgb, vec3(1.0 / 2.2));
	vec3 b = pow(abs(wn), vec3(4.0)); b /= b.x + b.y + b.z;
	vec3 r = texture(rock_tex, wp.zy * vec2(0.22, 0.28)).rgb * b.x + texture(rock_tex, wp.xy * vec2(0.22, 0.28)).rgb * b.z + texture(rock_tex, wp.xz * 0.22).rgb * b.y;
	r *= cliff_tint.rgb * k.g * 1.5;
	float n = texture(noise_tex, wp.xz * 0.12).r;
	// vệt cát trượt theo dốc
	float st = texture(noise_tex, vec2(wp.x * 0.16 + 0.05 * sin(wp.z * 0.9) + 0.02 * wp.y, wp.z * 0.06 + wp.y * 0.05)).r;
	vec3 s = texture(sand_tex, wp.xz * 0.22).rgb * sand_tint.rgb * 0.86 * (0.90 + 0.12 * n) * mix(1.0, 0.88 + 0.2 * st, smoothstep(0.98, 0.75, wn.y));
	float m = smoothstep(0.42, 0.58, k.r + (n - 0.5) * 0.35);
	vec3 c = mix(r, s, m);
	ALBEDO = c * (1.0 - smoothstep(0.0, 0.92, k.b));
	ROUGHNESS = 0.95;
	SPECULAR = 0.05;
}
