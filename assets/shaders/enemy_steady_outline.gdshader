// Đường viền sáng quanh quái đang ĐỨNG VỮNG sau khi tỉnh choáng (ForestEnemy.steady_time): vẽ lại thân nở ra vài điểm ảnh, chỉ mặt sau.
// Bề dày tính theo màn hình nên quái to nhỏ, camera xa gần đều rõ như nhau. Vật liệu này chỉ gắn vào thân trong lúc đứng vững.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;

uniform vec4 color : source_color = vec4(1.0, 0.98, 0.88, 1.0);
uniform float width = 0.0065;	// theo chiều cao màn hình
uniform float behind = 0.32;	// lùi độ sâu ra sau thân (m): kẽ giữa các mảng thân không lộ viền, chỉ còn đường bao ngoài

void vertex() {
	vec4 view = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec4 clip = PROJECTION_MATRIX * view;
	vec4 far = PROJECTION_MATRIX * vec4(view.xyz + normalize(view.xyz) * behind, 1.0);
	vec2 n = (MODELVIEW_NORMAL_MATRIX * NORMAL).xy;
	// trộn hướng từ giữa thân ra: các mảng thân có pháp tuyến rời nhau nên chỉ dùng pháp tuyến thì viền đứt đoạn
	vec2 mid = (MODELVIEW_MATRIX * vec4(0.0, 0.5, 0.0, 1.0)).xy;
	n = n / max(length(n), 0.001) * 0.45 + normalize(view.xy - mid + vec2(0.0001));
	n /= max(length(n), 0.001);
	n.x *= VIEWPORT_SIZE.y / VIEWPORT_SIZE.x;
	n.y *= sign(PROJECTION_MATRIX[1][1]);	// Compatibility lật trục y trong ma trận chiếu
	clip.xy += n * width * 2.0 * clip.w;
	clip.z = far.z / far.w * clip.w;
	POSITION = clip;
}

void fragment() {
	ALBEDO = color.rgb * (0.9 + 0.1 * sin(TIME * 11.0));
}
