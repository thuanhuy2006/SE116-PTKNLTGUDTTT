shader_type spatial;
// Lưỡi lửa của Rồng Đỏ (CPUParticles3D + QuadMesh): tấm quay về camera, mép xé theo nhiễu, lõi vàng trắng → cam → đỏ sẫm → khói.
// INSTANCE_CUSTOM (CPUParticles3D): x = góc xoay, y = tuổi hạt 0..1.
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
varying float age;
varying float seed;

void vertex() {
	age = clamp(INSTANCE_CUSTOM.y, 0.0, 1.0);
	seed = fract(float(INSTANCE_ID) * 0.618);
	float a = INSTANCE_CUSTOM.x + seed * 6.28;
	float s = length(MODEL_MATRIX[0].xyz);
	vec2 q = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * VERTEX.xy * s;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(MODEL_MATRIX[3].xyz + INV_VIEW_MATRIX[0].xyz * q.x + INV_VIEW_MATRIX[1].xyz * q.y, 1.0)).xyz;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float n = texture(noise, UV * 0.55 + vec2(seed * 3.1, seed * 1.7 - age * 0.5)).r;
	float d = length(p) + (0.45 - n) * 1.15;
	float body = 1.0 - smoothstep(0.35, 0.95, d + age * age * 0.45);
	float heat = clamp(1.15 - d * 0.75 - age * 0.95, 0.0, 1.0);
	vec3 c = mix(vec3(0.20, 0.03, 0.02), vec3(0.95, 0.16, 0.02), smoothstep(0.0, 0.35, heat));
	c = mix(c, vec3(1.5, 0.62, 0.10), smoothstep(0.3, 0.65, heat));
	c = mix(c, vec3(1.9, 1.45, 0.65), smoothstep(0.62, 0.95, heat));
	float near = smoothstep(1.5, 6.0, length(VERTEX));
	ALBEDO = c;
	ALPHA = body * near * (1.0 - smoothstep(0.75, 1.0, age)) * 0.9;
}
