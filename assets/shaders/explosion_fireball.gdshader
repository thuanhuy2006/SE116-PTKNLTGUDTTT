shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, unshaded;

uniform vec4 inner_color : source_color = vec4(1.0, 0.92, 0.52, 1.0);
uniform vec4 mid_color : source_color = vec4(1.0, 0.42, 0.06, 1.0);
uniform vec4 rim_color : source_color = vec4(0.75, 0.10, 0.02, 1.0);
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float noise_seed = 0.0;

float hash3(vec3 p) {
	return fract(sin(dot(p, vec3(127.1, 311.7, 74.7)) + noise_seed) * 43758.5453);
}

float noise3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float n000 = hash3(i);
	float n100 = hash3(i + vec3(1.0, 0.0, 0.0));
	float n010 = hash3(i + vec3(0.0, 1.0, 0.0));
	float n110 = hash3(i + vec3(1.0, 1.0, 0.0));
	float n001 = hash3(i + vec3(0.0, 0.0, 1.0));
	float n101 = hash3(i + vec3(1.0, 0.0, 1.0));
	float n011 = hash3(i + vec3(0.0, 1.0, 1.0));
	float n111 = hash3(i + vec3(1.0, 1.0, 1.0));
	return mix(
		mix(mix(n000, n100, f.x), mix(n010, n110, f.x), f.y),
		mix(mix(n001, n101, f.x), mix(n011, n111, f.x), f.y),
		f.z
	);
}

varying vec3 v_local_pos;

void vertex() {
	float turb = noise3(VERTEX * 3.2 - vec3(0.0, TIME * 5.5, 0.0)) - 0.5;
	VERTEX += NORMAL * (turb * (0.16 + 0.22 * progress));
	v_local_pos = VERTEX;
}

void fragment() {
	float n1 = noise3(v_local_pos * 3.6 - vec3(0.0, TIME * 5.2, 0.0));
	float n2 = noise3(v_local_pos * 7.8 + vec3(TIME * 2.8, -TIME * 4.2, 0.0));
	float flame = clamp(n1 * 0.62 + n2 * 0.38, 0.0, 1.0);

	float fresnel = pow(1.0 - abs(dot(NORMAL, VIEW)), 1.8);
	float heat = clamp(flame * (1.12 - progress * 0.48) + fresnel * 0.25, 0.0, 1.0);

	// Lõi vàng sáng -> thân cam rực -> rìa đỏ sẫm tạo độ khối 3D rõ nét
	vec3 dark_ember = rim_color.rgb * 0.35;
	vec3 col = mix(dark_ember, rim_color.rgb, smoothstep(0.18, 0.44, heat));
	col = mix(col, mid_color.rgb, smoothstep(0.42, 0.72, heat));
	col = mix(col, inner_color.rgb, smoothstep(0.72, 0.96, heat));
	col += rim_color.rgb * fresnel * 0.55;

	float erode = smoothstep(progress * 0.92, progress * 0.92 + 0.28, flame + 0.14 * (1.0 - progress));
	float life_fade = 1.0 - smoothstep(0.62, 1.0, progress);
	ALBEDO = col * (1.25 - 0.35 * progress);
	ALPHA = clamp(erode * life_fade * 0.92, 0.0, 1.0);
}
