// Shader sông/hồ dung nham tương thích FlowWater (MountainRegion)
// Hỗ trợ đầy đủ uniform của FlowWater._rebuild() (width, length_m, flow_speed, start_foam, end_foam, start_fade, end_fade, is_lake...)
shader_type spatial;
render_mode cull_disabled;

uniform sampler2D lava_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D noise_tex : filter_linear, repeat_enable;

uniform float width = 6.0;
uniform float length_m = 20.0;
uniform float flow_speed = 1.2;
uniform float start_foam = 0.0;
uniform float end_foam = 0.0;
uniform float start_fade = 0.0;
uniform float end_fade = 0.0;
uniform float bank_slowdown = 0.0;
uniform bool is_lake = false;
uniform float ripple_height = 0.015;
uniform float streak_amount = 0.25;

uniform float tex_scale = 0.18;
uniform float emission_strength = 2.4;
uniform vec4 molten_core_color : source_color = vec4(1.0, 0.62, 0.12, 1.0);
uniform vec4 bank_glow_color : source_color = vec4(1.0, 0.30, 0.04, 1.0);

varying vec2 v_uv;

void vertex() {
	v_uv = UV;
	if (ripple_height > 0.001) {
		float wave = sin(VERTEX.x * 1.4 + TIME * 1.8) * cos(VERTEX.z * 1.2 - TIME * 1.3);
		VERTEX.y += wave * ripple_height;
	}
}

void fragment() {
	// UV của FlowWater là mét (UV.x: 0..width, UV.y: 0..length_m)
	float u_norm = clamp(v_uv.x / max(width, 0.001), 0.0, 1.0);
	float v_dist = v_uv.y;

	float t = TIME * flow_speed * 0.45;
	vec2 flow_uv = v_uv * tex_scale - vec2(0.0, t);

	// Biến dạng nhiệt nhẹ theo noise
	float warp_a = texture(noise_tex, v_uv * 0.09 - vec2(0.0, t * 0.6)).r;
	float warp_b = texture(noise_tex, v_uv * 0.14 + vec2(t * 0.25, -t * 0.45)).r;
	vec2 warped_uv = flow_uv + vec2(warp_a - 0.5, warp_b - 0.5) * 0.16;

	vec3 tex_main = texture(lava_tex, warped_uv).rgb;
	vec3 tex_sub = texture(lava_tex, warped_uv * 0.65 + vec2(0.37, -t * 0.35)).rgb;
	vec3 lava = mix(tex_main, tex_sub, 0.35);

	// Tách mặt nạ khe dung nham nóng (kênh đỏ cao hơn xanh lam rõ rệt)
	float heat = clamp((lava.r - lava.b) * 1.55 + (lava.g * 0.45), 0.0, 1.0);
	float molten_mask = smoothstep(0.28, 0.72, heat);
	float pulse = 0.88 + 0.12 * sin(TIME * 2.6 + warp_a * 6.2831);

	// Sáng nhẹ ở viền bờ / đầu dòng / cuối dòng
	float bank_dist = min(v_uv.x, width - v_uv.x);
	float bank_heat = (1.0 - smoothstep(0.0, 0.75, bank_dist)) * 0.45;
	float end_heat = 0.0;
	if (start_foam > 0.01) {
		end_heat = max(end_heat, 1.0 - smoothstep(0.0, start_foam, v_dist));
	}
	if (end_foam > 0.01) {
		end_heat = max(end_heat, 1.0 - smoothstep(0.0, end_foam, max(length_m - v_dist, 0.0)));
	}

	vec3 glow = mix(bank_glow_color.rgb, molten_core_color.rgb, molten_mask);
	float total_emit = max(molten_mask, max(bank_heat, end_heat * 0.75)) * pulse;

	// Alpha fade nếu có yêu cầu ở hai đầu nối hồ
	float alpha = 1.0;
	if (start_fade > 0.01) {
		alpha *= smoothstep(0.0, start_fade, v_dist);
	}
	if (end_fade > 0.01) {
		alpha *= smoothstep(0.0, end_fade, max(length_m - v_dist, 0.0));
	}

	ALBEDO = mix(lava * 0.75, molten_core_color.rgb, molten_mask * 0.35);
	EMISSION = glow * total_emit * emission_strength;
	ROUGHNESS = mix(0.92, 0.35, molten_mask);
	SPECULAR = 0.15;
	ALPHA = alpha;
}
