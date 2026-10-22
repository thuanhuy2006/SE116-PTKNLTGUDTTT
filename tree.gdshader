shader_type spatial;
render_mode specular_disabled, cull_disabled;

// Màu ngọn tán (sáng) và màu đáy / trong tán (tối) – chuyển dần theo chiều cao, giống 3 tông của texture bụi
uniform vec4 color: source_color;
uniform vec4 shade_color: source_color = vec4(0.0, 0.427, 0.282, 1.0);
// Khoảng chiều cao (đơn vị model) để chuyển từ shade_color sang color
uniform float shade_bottom = 4.0;
uniform float shade_top = 22.0;
uniform sampler2D alpha : filter_nearest;
uniform float leaves_scale = 1.0;
uniform float leaf_bend_amount = 0.7;
uniform float light_steps = 3.0;
// Độ mạnh viền sáng (rim light); 1.0 = như bản gốc
uniform float rim_strength = 0.35;
// Mỗi cây sáng / tối ngẫu nhiên ± tỉ lệ này theo vị trí
uniform float tint_variation = 0.15;

varying vec4 view_pos;
varying vec4 world_pos;
varying float v_shade;
varying float v_tint;

void vertex() {
	world_pos = MODEL_MATRIX * vec4(VERTEX, 1.0);
	view_pos = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);

	v_shade = clamp((VERTEX.y - shade_bottom) / max(shade_top - shade_bottom, 0.001), 0.0, 1.0);
	vec3 o = MODEL_MATRIX[3].xyz;
	v_tint = (fract(sin(dot(o.xz, vec2(12.9898, 78.233))) * 43758.5453) * 2.0 - 1.0) * tint_variation;

	//Leaves Billboard
	vec4 new_position = vec4(UV.y, UV.x, 0.0, 1.0);
	new_position = new_position *2. - 1.;
	new_position = normalize(new_position);
	new_position *= leaves_scale;


	new_position *= MODELVIEW_MATRIX;


	VERTEX += new_position.xyz;
}

void fragment() {
	ALBEDO = mix(shade_color.rgb, color.rgb, v_shade) * (1.0 + v_tint);
	ALPHA = texture(alpha, UV).r;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	ROUGHNESS = 0.0;
	SPECULAR = 0.0;
	LIGHT_VERTEX = view_pos.xyz;
}

void light() {
	// Cel shaded diffuse lighting
	float light = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	light = ceil(light * light_steps) / light_steps;
	DIFFUSE_LIGHT += light * (LIGHT_COLOR / PI) * ATTENUATION;

	// Rim Lighting
	float rim = 1.0 - dot(NORMAL, VIEW);
	rim *= light;
	rim = round(rim * light_steps) / light_steps;
	rim = rim * rim * rim_strength;
	DIFFUSE_LIGHT += rim * ATTENUATION * LIGHT_COLOR / PI;

}
