// Shader sông/hồ/thác dung nham dải nóng chảy mượt tương thích FlowWater (MountainRegion & MountainCaves)
shader_type spatial;
render_mode cull_disabled;

uniform sampler2D lava_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;

uniform float width = 6.0;
uniform float length_m = 20.0;
uniform float flow_speed = 0.65;
uniform float start_foam = 0.0;
uniform float end_foam = 0.0;
uniform float start_fade = 0.0;
uniform float end_fade = 0.0;
uniform float bank_slowdown = 0.0;
uniform bool is_lake = false;
uniform float ripple_height = 0.015;
uniform float streak_amount = 0.25;

uniform float tex_scale = 0.22;
uniform float emission_strength = 2.0;
uniform vec4 molten_core_color : source_color = vec4(1.0, 0.88, 0.24, 1.0);
uniform vec4 bank_glow_color : source_color = vec4(1.0, 0.46, 0.05, 1.0);

varying vec2 v_uv;

void vertex() {
	v_uv = UV;
	if (ripple_height > 0.001) {
		float t_v = TIME * 1.6;
		float wave = sin(VERTEX.x * 1.1 + t_v) * cos(VERTEX.z * 1.0 - t_v * 0.85);
		VERTEX.y += wave * ripple_height;
	}
}

vec3 molten_ramp(float temp) {
	vec3 c0 = vec3(0.11, 0.018, 0.010);
	vec3 c1 = vec3(0.58, 0.055, 0.008);
	vec3 c2 = vec3(0.94, 0.28, 0.02);
	vec3 c3 = vec3(1.0, 0.68, 0.06);
	vec3 c4 = vec3(1.0, 0.88, 0.26);
	vec3 col = mix(c0, c1, smoothstep(0.00, 0.16, temp));
	col = mix(col, c2, smoothstep(0.16, 0.44, temp));
	col = mix(col, c3, smoothstep(0.44, 0.72, temp));
	col = mix(col, c4, smoothstep(0.72, 0.90, temp));
	return col;
}

void fragment() {
	float u_norm = clamp(v_uv.x / max(width, 0.001), 0.0, 1.0);
	float v_dist = v_uv.y;
	float edge_u = abs(u_norm * 2.0 - 1.0);

	float t = TIME * flow_speed * 0.65;
	float scale_fac = clamp(tex_scale / 0.22, 0.35, 3.0);
	float shear_lag = is_lake ? 0.0 : (edge_u * edge_u * 1.65);

	float warp_a = texture(noise_tex, vec2(v_uv.x * 0.12 * scale_fac, (v_dist + shear_lag) * 0.045 * scale_fac - t * 0.35)).r - 0.5;
	float warp_b = texture(noise_tex, vec2(v_uv.x * 0.22 * scale_fac + 0.37, (v_dist + shear_lag) * 0.075 * scale_fac - t * 0.55)).r - 0.5;

	float across = v_uv.x * 0.42 * scale_fac + warp_a * 0.38;
	float along = (v_dist + shear_lag) * 0.085 * scale_fac - t * 0.52 + warp_b * 0.14;

	float n_broad = texture(noise_tex, vec2(across * 0.45, along * 0.55)).r;
	float n_ribbon = texture(noise_tex, vec2(across * 1.35 + warp_b * 0.28, along * 0.90 - t * 0.18)).r;
	float n_cool = texture(noise_tex, vec2(across * 0.85 - 0.21, along * 0.72 + t * 0.08)).r;
	float cool_wisp = smoothstep(0.76, 0.92, n_cool);

	float bank_rim = is_lake ? 0.0 : smoothstep(0.68, 0.99, edge_u);
	float end_heat = 0.0;
	if (start_foam > 0.01) {
		end_heat = max(end_heat, 1.0 - smoothstep(0.0, start_foam, v_dist));
	}
	if (end_foam > 0.01) {
		end_heat = max(end_heat, 1.0 - smoothstep(0.0, end_foam, max(length_m - v_dist, 0.0)));
	}

	float filament = pow(clamp(n_ribbon, 0.0, 1.0), 1.45) * (0.75 + streak_amount * 0.85);
	float base_temp = 0.14 + 0.34 * n_broad + 0.24 * filament - cool_wisp * 0.36;
	float temp = clamp(base_temp + bank_rim * 0.34 + end_heat * 0.22, 0.0, 1.0);

	vec3 col = molten_ramp(temp);
	col = mix(col, bank_glow_color.rgb, bank_rim * 0.14);
	col = mix(col, molten_core_color.rgb, smoothstep(0.80, 0.98, temp) * 0.14);

	float pulse = 0.92 + 0.08 * sin(TIME * 2.2 + n_broad * 6.2831);

	float alpha = 1.0;
	if (start_fade > 0.01) {
		alpha *= smoothstep(0.0, start_fade, v_dist);
	}
	if (end_fade > 0.01) {
		alpha *= smoothstep(0.0, end_fade, max(length_m - v_dist, 0.0));
	}

	ALBEDO = col * 0.58;
	EMISSION = col * mix(0.28, 1.15, smoothstep(0.18, 0.95, temp)) * pulse * emission_strength;
	ROUGHNESS = mix(0.68, 0.18, smoothstep(0.15, 0.85, temp));
	SPECULAR = 0.22;
	ALPHA = alpha;
}
