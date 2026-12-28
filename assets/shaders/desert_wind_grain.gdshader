// Hạt cát mịn bị gió cuốn qua khắp khung hình (`SandWind`): mỗi bản MultiMesh là một hạt, chỗ đứng tính hết ở đỉnh nên cả nghìn hạt là một lần vẽ.
// Hạt nằm trong cảnh (hộp quấn vòng quanh Foxy) nên Foxy chạy thì hạt trôi đúng theo mặt đất. Hạt tụ thành luồng theo nhiễu rồi tản ra,
// mỗi hạt một tốc độ, bay lượn nhẹ – không đều như mưa. `power` 0..1: nhiều hạt hơn, kéo dài hơn (tốc độ do `dist` ở script).
// INSTANCE_CUSTOM: 4 số ngẫu nhiên (dọc gió, ngang gió, độ cao, riêng)
shader_type spatial;
render_mode blend_mix, unshaded, depth_test_disabled, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform sampler2D dust_tex : filter_linear_mipmap, repeat_enable;
uniform vec4 col_light : source_color = vec4(1.0, 0.87, 0.62, 1.0);
uniform vec4 col_dark : source_color = vec4(0.68, 0.45, 0.26, 1.0);
uniform vec3 wind = vec3(-0.42, 0.0, 0.91);
uniform vec3 foxy;
uniform float dist = 0.0;            // gió đã thổi được bao nhiêu mét
uniform float power = 0.2;
uniform vec2 box = vec2(44.0, 46.0);  // dọc gió, ngang gió (m)

varying vec4 tint;

void vertex() {
	vec4 r = INSTANCE_CUSTOM;
	float rnd = fract(r.w * 7.13 + r.x * 3.7);
	vec3 side = vec3(wind.z, 0.0, -wind.x);
	float fu = dot(foxy, wind);
	float fv = dot(foxy, side);
	float fast = 0.75 + 0.6 * r.w;
	float u = mod(r.x * box.x + dist * fast - fu + box.x * 0.5, box.x) - box.x * 0.5;
	float v = mod(r.y * box.y - fv + box.y * 0.5, box.y) - box.y * 0.5;
	// lượn theo luồng
	float wu = u + fu;
	float wv = v + fv;
	v += 0.55 * sin(wu * 0.33 + rnd * 6.28 + dist * 0.05) + 0.22 * sin(wu * 0.9 + r.z * 6.28);
	float h = 0.15 + 3.6 * r.z * r.z + 0.25 * sin(wu * 0.7 + r.y * 6.28);
	vec3 p = foxy + wind * u + side * v + vec3(0.0, h, 0.0);
	// chỉ bay trong các luồng bụi – cùng hoa văn với màn bụi (desert_wind_veil)
	float bend = 1.6 * sin(wu * 0.11 + dist * 0.02);
	float lane = textureLod(dust_tex, vec2((wu - dist * 0.80) * 0.011, (wv + bend) * 0.040), 3.0).r * 0.62
			+ textureLod(dust_tex, vec2((wu - dist * 1.15) * 0.020 + 0.37, (wv + bend * 1.4) * 0.095), 2.6).g * 0.38;
	float on = smoothstep(0.0, 0.10, (0.10 + 0.95 * power) * (0.10 + 1.5 * smoothstep(0.36, 0.66, lane)) - fract(r.w * 13.7 + r.y));
	vec3 pv = (VIEW_MATRIX * vec4(p, 1.0)).xyz;
	vec2 d = normalize((VIEW_MATRIX * vec4(wind + side * 0.18 * cos(wu * 0.33 + rnd * 6.28), 0.0)).xy);
	float big = mix(0.016, 0.044, rnd * rnd) * (1.0 + 0.25 * power);
	float len = big * (1.5 + 3.6 * power * fast);
	vec2 o = d * (UV.x - 0.5) * len + vec2(-d.y, d.x) * (UV.y - 0.5) * big;
	VERTEX = pv + vec3(o * step(0.01, on) * 1.6, 0.0);
	MODELVIEW_MATRIX = mat4(1.0);
	// quanh thân Foxy thưa hơn để luôn nhìn rõ
	float gap = length((p - foxy).xz);
	tint = vec4(mix(col_light.rgb, col_dark.rgb, step(0.70, r.y * 0.5 + r.w * 0.5)), on * mix(0.25, 1.0, smoothstep(0.8, 3.2, gap)));
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float a = 1.0 - smoothstep(0.25, 1.0, dot(q, q));
	ALBEDO = tint.rgb;
	ALPHA = a * tint.a * 0.85;
}
