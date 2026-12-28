shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled;

// Ngọn linh hỏa của checkpoint: uốn quả cầu đơn vị (SphereMesh bán kính 1) thành giọt lửa, lưỡi lửa lượn theo TIME.
// Vẽ đặc (không trong suốt) để màu xanh đậm ở viền vẫn rõ trên nền cát sáng.

uniform vec3 edge_color : source_color = vec3(0.05, 0.32, 0.98);
uniform vec3 mid_color : source_color = vec3(0.30, 0.76, 1.0);
uniform vec3 core_color : source_color = vec3(0.93, 0.99, 1.0);
/// Bừng sáng lúc kích hoạt (0..1)
uniform float flash = 0.0;

varying float s;

void vertex() {
	s = clamp(VERTEX.y * 0.5 + 0.5, 0.0, 1.0);
	vec2 dir = VERTEX.xz / max(length(VERTEX.xz), 0.0001);
	float ang = atan(dir.y, dir.x);
	float r = 0.36 * pow(sin(PI * pow(s, 0.58)), 0.85) * (1.0 - 0.30 * s);
	r *= 1.0 + 0.16 * s * sin(ang * 3.0 + s * 7.0 - TIME * 7.0);
	float ph = NODE_POSITION_WORLD.x * 1.7 + NODE_POSITION_WORLD.z;
	VERTEX.xz = dir * r + vec2(sin(TIME * 5.3 + s * 4.0 + ph), cos(TIME * 4.1 + s * 3.4 + ph)) * 0.13 * s * s;
	VERTEX.y = s * (1.12 + 0.10 * sin(TIME * 8.0 + ph));
	NORMAL = normalize(vec3(dir.x, 0.35, dir.y));
}

void fragment() {
	float face = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	vec3 c = mix(edge_color, mid_color, smoothstep(0.18, 0.62, face + (0.4 - s) * 0.25));
	c = mix(c, core_color, smoothstep(0.58, 0.92, face + (0.42 - s) * 0.55));
	ALBEDO = mix(c, vec3(1.0), flash * 0.8) * (1.25 + flash);
}
