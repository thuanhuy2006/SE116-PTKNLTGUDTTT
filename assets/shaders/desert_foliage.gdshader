shader_type spatial;
render_mode specular_disabled, cull_disabled;

// Shader thực vật & vật thể 3D sa mạc (GL Compatibility).
// Hỗ trợ vertex color kết hợp cel-shading (bậc sáng như tree.gdshader),
// biến thiên sắc độ theo vị trí cây và hiệu ứng gió đung đưa phần ngọn.

uniform vec4 tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float light_steps = 3.0;
uniform float rim_strength = 0.28;
uniform float tint_variation = 0.10;
uniform float wind_sway = 0.08;
uniform float sway_start_y = 0.4;
uniform vec4 emission : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float emission_energy = 0.0;

varying float v_tint;
varying vec3 v_color;

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	float rnd = fract(sin(dot(origin.xz, vec2(12.9898, 78.233))) * 43758.5453);
	v_tint = (rnd * 2.0 - 1.0) * tint_variation;
	v_color = COLOR.rgb * tint.rgb * (1.0 + v_tint);

	float h = max(VERTEX.y - sway_start_y, 0.0);
	float phase = TIME * 1.6 + origin.x * 0.35 + origin.z * 0.25 + VERTEX.y * 0.5;
	VERTEX.x += sin(phase) * wind_sway * h * 0.12;
	VERTEX.z += cos(phase * 0.8) * wind_sway * h * 0.06;
}

void fragment() {
	ALBEDO = v_color;
	ROUGHNESS = 0.85;
	SPECULAR = 0.0;
	EMISSION = emission.rgb * emission_energy;
}

void light() {
	float nl = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	float stepped = ceil(nl * light_steps) / light_steps;
	// Giữ một chút ánh sáng khuếch tán mềm để các mặt nghiêng của xương rồng/lá cọ nổi khối rõ
	float lit = mix(nl, stepped, 0.75);
	DIFFUSE_LIGHT += lit * (LIGHT_COLOR / PI) * ATTENUATION;

	float rim = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	rim *= nl;
	rim = round(rim * light_steps) / light_steps;
	rim = rim * rim * rim_strength;
	DIFFUSE_LIGHT += rim * ATTENUATION * LIGHT_COLOR / PI;
}
