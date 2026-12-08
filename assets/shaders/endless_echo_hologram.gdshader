// Hologram phát sáng cho Echo 3D của Chế độ Vô Tận (TICKET-05).
// Tương thích GL Compatibility / GLES 3.0: không dùng tính năng chỉ có ở Forward+; mọi `pow` đều có
// cơ số kẹp > 0 (GLSL không định nghĩa pow(x, y) khi x <= 0).
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_back, shadows_disabled;

uniform vec4 echo_color : source_color = vec4(0.25, 0.95, 0.9, 1.0);
uniform float base_alpha : hint_range(0.0, 1.0) = 0.22;
uniform float rim_strength : hint_range(0.0, 4.0) = 1.6;
uniform float rim_power : hint_range(0.5, 8.0) = 2.4;
uniform float scan_density = 26.0;
uniform float scan_speed = 1.6;
uniform float scan_strength : hint_range(0.0, 1.0) = 0.35;
uniform float flicker : hint_range(0.0, 1.0) = 0.08;
uniform float intensity : hint_range(0.0, 4.0) = 1.0;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float facing = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	// Cơ số luôn ≥ 0.0001 → an toàn cho pow trên GLES 3.0
	float rim = pow(max(1.0 - facing, 0.0001), rim_power) * rim_strength;
	float scan = 0.5 + 0.5 * sin(world_pos.y * scan_density - TIME * scan_speed * 6.2831);
	float flick = 1.0 - flicker * (0.5 + 0.5 * sin(TIME * 37.0 + world_pos.x * 3.0));
	float a = (base_alpha + rim + scan * scan_strength * 0.5) * flick * intensity;
	ALBEDO = echo_color.rgb * a;
}
