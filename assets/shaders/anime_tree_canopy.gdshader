shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha;

// Shader tán lá cây anime phân tầng sáng-tối 3D rõ nét (trên sáng, dưới & lõi tán tối đậm) + đung đưa nhẹ
// Tương thích GL Compatibility.

uniform sampler2D albedo_texture : source_color, filter_linear_mipmap, repeat_disable;
uniform float alpha_scissor : hint_range(0.1, 0.9) = 0.48;

uniform vec4 color_top : source_color = vec4(0.28, 0.74, 0.25, 1.0);
uniform vec4 color_bottom : source_color = vec4(0.09, 0.28, 0.11, 1.0);
uniform vec4 color_alt_top : source_color = vec4(0.32, 0.77, 0.27, 1.0);
uniform vec4 color_alt_bottom : source_color = vec4(0.10, 0.30, 0.12, 1.0);

uniform float height_min = 6.0;
uniform float height_max = 46.0;
uniform float canopy_radius = 22.0;

uniform float wind_strength : hint_range(0.0, 1.5) = 0.28;
uniform float wind_speed : hint_range(0.1, 6.0) = 1.6;
uniform float flutter_strength : hint_range(0.0, 0.8) = 0.12;
uniform float flutter_speed : hint_range(0.5, 10.0) = 3.6;
uniform vec2 wind_dir = vec2(0.85, 0.52);

varying float v_height_grad;
varying float v_radial_ao;
varying float v_up_face;
varying float v_tree_var;

float hash_xz(vec2 p) {
	vec2 q = fract(p * vec2(0.1031, 0.1030));
	q += dot(q, q.yx + 33.33);
	return fract((q.x + q.y) * q.x);
}

void vertex() {
	vec3 world_origin = NODE_POSITION_WORLD;
	float tree_seed = hash_xz(floor(world_origin.xz * 0.5));
	v_tree_var = tree_seed;

	float h_grad = clamp((VERTEX.y - height_min) / max(height_max - height_min, 1.0), 0.0, 1.0);
	v_height_grad = h_grad;

	// Lõi tán gần thân tối đậm hơn, mép ngoài tán bắt sáng rõ hơn (3D Canopy AO)
	float r_norm = clamp(length(VERTEX.xz) / max(canopy_radius, 1.0), 0.0, 1.0);
	v_radial_ao = mix(0.72, 1.0, smoothstep(0.08, 0.85, r_norm));

	// Mặt lá ngửa lên trời sáng hơn, mặt úp xuống tối đậm hơn
	v_up_face = clamp(NORMAL.y * 0.5 + 0.5, 0.0, 1.0);

	float sway_weight = h_grad * h_grad;
	float phase = TIME * wind_speed + world_origin.x * 0.23 + world_origin.z * 0.19 + tree_seed * 6.2831;
	float primary_sway = sin(phase) * 0.68 + sin(phase * 1.73 + 1.3) * 0.32;

	float leaf_phase = TIME * flutter_speed + VERTEX.x * 0.35 + VERTEX.z * 0.31 + VERTEX.y * 0.22 + tree_seed * 12.0;
	float flutter = sin(leaf_phase) * flutter_strength * (0.35 + 0.65 * h_grad);

	vec2 dir = normalize(wind_dir);
	vec2 lateral = vec2(-dir.y, dir.x);
	float disp_main = primary_sway * wind_strength * (0.25 + 0.75 * sway_weight);

	VERTEX.x += dir.x * disp_main + lateral.x * flutter;
	VERTEX.z += dir.y * disp_main + lateral.y * flutter;
	VERTEX.y += cos(leaf_phase * 0.85) * flutter_strength * 0.4 * h_grad;
}

void fragment() {
	vec4 tex = texture(albedo_texture, UV);
	ALPHA = tex.a;
	ALPHA_SCISSOR_THRESHOLD = alpha_scissor;

	float tex_luma = clamp(dot(tex.rgb, vec3(0.299, 0.587, 0.114)), 0.30, 1.15);
	vec3 top_col = mix(color_top.rgb, color_alt_top.rgb, v_tree_var);
	vec3 bot_col = mix(color_bottom.rgb, color_alt_bottom.rgb, v_tree_var);

	// Kết hợp độ cao + góc ngửa của mặt lá + độ sâu lõi tán để phân tầng sáng/tối rõ rệt
	float layer_factor = clamp(
		smoothstep(0.08, 0.92, v_height_grad) * 0.62
		+ smoothstep(0.20, 0.88, v_up_face) * 0.24
		+ v_radial_ao * 0.14,
		0.0, 1.0
	);
	float depth_shade = mix(0.74, 1.20, layer_factor) * mix(0.88, 1.06, v_radial_ao);
	vec3 foliage = mix(bot_col, top_col, smoothstep(0.10, 0.86, layer_factor));

	ALBEDO = foliage * depth_shade * mix(0.84, 1.16, tex_luma);
	ROUGHNESS = 0.84;
	SPECULAR = 0.08;
	BACKLIGHT = top_col * 0.24 * smoothstep(0.28, 0.92, layer_factor);
}
