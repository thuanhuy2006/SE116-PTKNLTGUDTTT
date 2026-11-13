// Shader lóa sáng dấu X khi tụ lực Hold Kiếm (luôn xoay mặt về camera để nhìn rõ từ mọi góc).
shader_type spatial;
render_mode blend_add, unshaded, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform vec4 outer_color : source_color = vec4(0.25, 0.88, 1.0, 1.0);
uniform vec4 core_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float intensity : hint_range(0.0, 4.0) = 1.5;
uniform float alpha_strength : hint_range(0.0, 2.0) = 1.0;

void vertex() {
	// Giữ scale của node nhưng luôn dựng mặt phẳng hướng về camera (billboard)
	float sx = length(MODEL_MATRIX[0].xyz);
	float sy = length(MODEL_MATRIX[1].xyz);
	float sz = length(MODEL_MATRIX[2].xyz);
	vec4 mv_origin = VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0);
	VERTEX = vec3(VERTEX.x * sx, VERTEX.y * sy, VERTEX.z * sz);
	MODELVIEW_MATRIX = mat4(
		vec4(1.0, 0.0, 0.0, 0.0),
		vec4(0.0, 1.0, 0.0, 0.0),
		vec4(0.0, 0.0, 1.0, 0.0),
		mv_origin
	);
}

void fragment() {
	vec2 p = UV - vec2(0.5);
	// Xoay 45 độ để 2 tia sáng tạo thành đúng hình dấu X sắc nét
	vec2 d = vec2(p.x + p.y, p.y - p.x) * 0.70710678;

	float taper_a = 42.0 + abs(d.y) * 125.0;
	float taper_b = 42.0 + abs(d.x) * 125.0;
	float arm_a = exp(-abs(d.x) * taper_a) * smoothstep(0.495, 0.02, abs(d.y));
	float arm_b = exp(-abs(d.y) * taper_b) * smoothstep(0.495, 0.02, abs(d.x));
	float cross_x = max(arm_a, arm_b) + min(arm_a, arm_b) * 0.55;

	float r = length(p);
	float hot_core = exp(-r * 16.0);
	float soft_halo = exp(-r * 5.8) * 0.28;
	float box_fade = smoothstep(0.50, 0.42, max(abs(p.x), abs(p.y)));

	float energy = (cross_x * 1.35 + hot_core * 1.15 + soft_halo) * box_fade;
	float white_mix = clamp(hot_core * 1.1 + cross_x * 0.45, 0.0, 1.0);
	vec3 col = mix(outer_color.rgb, core_color.rgb, white_mix);

	ALBEDO = col * (0.85 + intensity * 0.45);
	EMISSION = col * intensity * (0.7 + energy * 1.1);
	ALPHA = clamp(energy * alpha_strength, 0.0, 1.0);
}
