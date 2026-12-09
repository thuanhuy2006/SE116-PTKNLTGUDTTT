shader_type spatial;
render_mode cull_disabled, specular_disabled;

// Màu lá
uniform vec4 color : source_color = vec4(0.35, 0.68, 0.16, 1.0);
uniform vec4 shade_color : source_color = vec4(0.04, 0.22, 0.10, 1.0);

// Chuyển màu theo chiều cao của model
uniform float shade_bottom = 0.0;
uniform float shade_top = 2.0;

// Ánh sáng cel-shading
uniform float light_steps = 3.0;
uniform float rim_strength = 0.25;

// Độ chênh màu giữa các bụi cây
uniform float tint_variation = 0.08;

// Sử dụng cách khai báo texture giống hệt shader tree đang chạy tốt
uniform sampler2D alpha : filter_nearest;

varying float v_shade;
varying float v_tint;

void vertex() {
	float height_range = max(shade_top - shade_bottom, 0.001);

	v_shade = clamp(
		(VERTEX.y - shade_bottom) / height_range,
		0.0,
		1.0
	);

	vec3 object_pos = MODEL_MATRIX[3].xyz;

	v_tint = (
		fract(sin(dot(object_pos.xz,
		vec2(12.9898, 78.233))) * 43758.5453)
		* 2.0 - 1.0
	) * tint_variation;
	
	// Giữ nguyên VERTEX của mesh gốc, KHÔNG dùng code billboard của tree để tránh làm méo khối tường
}

void fragment() {
	ALBEDO = mix(shade_color.rgb, color.rgb, v_shade) * (1.0 + v_tint);
	
	// Dùng cấu trúc lấy alpha y hệt như shader tree
	ALPHA = texture(alpha, UV).r; 
	// Lưu ý: Nếu file alpha của bạn dùng kênh Alpha của PNG thay vì kênh đỏ (.r), bạn có thể đổi thành texture(alpha, UV).a
	
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	ROUGHNESS = 0.9;
	SPECULAR = 0.0;
}

void light() {
	float steps = max(light_steps, 1.0);

	float diffuse = max(dot(NORMAL, LIGHT), 0.0);
	diffuse = ceil(diffuse * steps) / steps;

	DIFFUSE_LIGHT +=
		diffuse * LIGHT_COLOR * ATTENUATION / PI;

	float rim = 1.0 - max(dot(NORMAL, VIEW), 0.0);
	rim = clamp(rim, 0.0, 1.0);
	rim = floor(rim * steps) / steps;
	rim = rim * rim * rim_strength;

	DIFFUSE_LIGHT +=
		rim * LIGHT_COLOR * ATTENUATION / PI;
}