shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;

group_uniforms Lotus_Gradient_Colors;
// Tâm lá: xanh rêu sẫm/trầm hơn
uniform vec3 center_color : source_color = vec3(0.24, 0.44, 0.20);
// Vùng giữa: xanh lá cây tươi
uniform vec3 mid_color : source_color = vec3(0.38, 0.65, 0.22);
// Rìa ngoài: xanh nõn chuối sáng đặc trưng
uniform vec3 rim_color : source_color = vec3(0.56, 0.82, 0.24);

group_uniforms Soft_Veins;
// Các tia gân chìm mờ
uniform vec3 vein_color : source_color = vec3(0.20, 0.38, 0.16);
uniform float vein_count : hint_range(8.0, 36.0) = 20.0;
uniform float vein_intensity : hint_range(0.0, 0.5) = 0.12;

group_uniforms Dimensions;
uniform float leaf_radius : hint_range(0.1, 5.0) = 1.0;

group_uniforms Water_Motion;
uniform bool enable_wave = true;
uniform float wave_speed : hint_range(0.0, 10.0) = 1.5;
uniform float wave_frequency : hint_range(0.0, 10.0) = 2.0;
uniform float wave_height : hint_range(0.0, 0.5) = 0.02;

varying vec3 v_local_pos;

void vertex() {
	v_local_pos = VERTEX;
	if (enable_wave) {
		float wave = sin(TIME * wave_speed + (VERTEX.x + VERTEX.z) * wave_frequency) * wave_height;
		VERTEX.y += wave;
	}
}

void fragment() {
	// Tính khoảng cách từ tâm mesh ra rìa theo bán kính
	float dist = clamp(length(v_local_pos.xz) / leaf_radius, 0.0, 1.0);
	float angle = atan(v_local_pos.z, v_local_pos.x);
	
	// Gradient 2 tầng: Tâm sẫm -> Thân lá tươi -> Rìa xanh non
	vec3 base_color;
	if (dist < 0.4) {
		base_color = mix(center_color, mid_color, dist / 0.4);
	} else {
		base_color = mix(mid_color, rim_color, (dist - 0.4) / 0.6);
	}
	
	// Nan gân lá mờ tỏa nhẹ từ tâm (dạng sóng sin mềm)
	float veins = sin(angle * vein_count) * 0.5 + 0.5;
	float vein_mask = smoothstep(0.1, 0.7, dist); // Gân rõ dần khi ra xa tâm
	base_color = mix(base_color, vein_color, veins * vein_intensity * vein_mask);
	
	ALBEDO = base_color;
	ROUGHNESS = 0.75;
	SPECULAR = 0.15;
}