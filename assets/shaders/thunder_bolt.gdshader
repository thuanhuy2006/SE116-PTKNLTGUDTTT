shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, skip_vertex_transform;

// Tia sét (12/2026): mesh dựng SẴN là dải băng bề rộng 0 (tools/build_thunder_bolts.gd) – VERTEX = tim tia, NORMAL = hướng
// tia, UV2.x = nửa bề rộng (có dấu). Bề rộng và việc quay mặt về camera tính ở đây, nên không phải dựng lại từng đỉnh
// bằng script mỗi khung (trước đây ~3.800 đỉnh / khung, 80–240 ms / khung trên điện thoại).

uniform vec4 core_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 glow_color : source_color = vec4(0.28, 0.55, 1.0, 1.0);
uniform float core_width = 0.16;
uniform float energy = 1.9;
uniform float alpha : hint_range(0.0, 1.0) = 1.0;
uniform float width = 1.0;

void vertex() {
	vec3 p = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 side = cross(mat3(MODELVIEW_MATRIX) * NORMAL, p);
	float l = length(side);
	VERTEX = p + (l > 0.00001 ? side / l : vec3(1.0, 0.0, 0.0)) * UV2.x * width;
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	// UV.y chạy ngang bề rộng dải băng: giữa = lõi trắng gắt, ra mép = quầng xanh mờ dần
	float d = abs(UV.y * 2.0 - 1.0);
	float core = 1.0 - smoothstep(core_width * 0.55, core_width, d);
	float glow = pow(clamp(1.0 - d, 0.0, 1.0), 2.2);
	vec3 col = glow_color.rgb * glow * 1.35 + core_color.rgb * core * 1.3;
	ALBEDO = col * energy;
	ALPHA = clamp(max(core, glow) * COLOR.a * alpha, 0.0, 1.0);
}
