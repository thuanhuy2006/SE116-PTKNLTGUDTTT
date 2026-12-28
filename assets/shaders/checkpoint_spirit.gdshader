shader_type spatial;
render_mode unshaded, blend_mix, cull_back, depth_draw_always, shadows_disabled, fog_disabled;

// Linh hồn cáo Hộ Vệ (CheckpointSpirit.glb): vọt ra khỏi tượng, lượn nửa vòng rồi lao vào chỗ ngọn lửa lúc kích hoạt checkpoint.

uniform vec3 glow_color : source_color = vec3(0.30, 0.74, 1.0);
uniform float power : hint_range(0.0, 1.0) = 1.0;

varying float back;

void vertex() {
	back = clamp(-VERTEX.z / 1.8, 0.0, 1.0);              // 0 = thân, 1 = chóp đuôi
	VERTEX.x += sin(TIME * 10.0 - back * 6.0) * 0.14 * back * back;
}

void fragment() {
	float rim = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	ALBEDO = mix(vec3(0.72, 0.92, 1.0), glow_color, clamp(rim * 1.5 + back * 0.6 - 0.10, 0.0, 1.0)) * 1.12;
	ALPHA = power * (0.92 - 0.55 * back);
}
