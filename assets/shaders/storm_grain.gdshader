shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
// Hạt cát bão của Rồng Gió (fan_wind_dragon_ult.gd): mỗi bản sao tự bay vòng theo TIME, script không phải dời từng hạt.
// INSTANCE_CUSTOM: x góc đầu (rad) · y bán kính (m) · z độ cao (m) · w tốc độ quay (rad/s)
uniform vec4 color : source_color = vec4(0.86, 0.72, 0.48, 0.85);

void vertex() {
	float a = INSTANCE_CUSTOM.x + INSTANCE_CUSTOM.w * TIME;
	float size = 0.6 + 1.2 * fract(INSTANCE_CUSTOM.x * 43.7);
	vec3 p = vec3(cos(a) * INSTANCE_CUSTOM.y, INSTANCE_CUSTOM.z + sin(TIME * 2.0 + INSTANCE_CUSTOM.x * 7.0) * 0.8, sin(a) * INSTANCE_CUSTOM.y);
	vec3 c = (VIEW_MATRIX * MODEL_MATRIX * vec4(p, 1.0)).xyz;
	VERTEX = c + vec3(VERTEX.xy * size * length(MODEL_MATRIX[0].xyz), 0.0);
	MODELVIEW_MATRIX = mat4(1.0);
}

void fragment() {
	ALBEDO = color.rgb * COLOR.rgb;
	ALPHA = color.a * COLOR.a;
}
