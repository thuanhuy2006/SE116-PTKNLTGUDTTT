// Quầng sáng của cụm nấm phát quang LOANG TRONG SƯƠNG (map Rừng đêm): tấm tròn quay về camera, vẽ SAU các lớp sương
// (render_priority > NightFog) nên cụm nấm ĐÃ THỨC thấy được từ xa giữa sương đặc (vệt đường đã đi / đoạn đèn vừa mở); nấm ngủ thì không có quầng.
// Không khoét sương, không phải chỗ trú. INSTANCE_CUSTOM.r = mức thức, .g = 1 nếu cụm nằm trong sương (ngoài sương rất nhẹ).
shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded, shadows_disabled, fog_disabled;

uniform vec4 glow_color : source_color = vec4(0.35, 0.95, 1.0, 1.0);
uniform float strength = 0.6;
uniform float dim = 0.0;
uniform float clear_air = 0.18;
// Cụm dọc đường (alpha tuỳ biến = 0) nhạt hơn cây nấm cạnh đèn (= 1) để biết đèn ở đâu
uniform float path_gain = 0.62;

varying flat float level;

void vertex() {
	vec3 c = MODEL_MATRIX[3].xyz;
	float s = length(MODEL_MATRIX[0].xyz);
	level = mix(dim, 1.0, INSTANCE_CUSTOM.r) * mix(clear_air, 1.0, INSTANCE_CUSTOM.g) * mix(path_gain, 1.25, INSTANCE_CUSTOM.a);
	level *= 1.0 + 0.12 * sin(TIME * 1.3 + c.x * 1.7 + c.z * 2.3);
	vec4 view = VIEW_MATRIX * vec4(c, 1.0);
	view.xy += VERTEX.xy * s;
	view.z += 1.6;   // nhích về phía camera – thân nấm không cắt vào quầng
	POSITION = PROJECTION_MATRIX * view;
}

void fragment() {
	float a = clamp(1.0 - length(UV - vec2(0.5)) * 2.0, 0.0, 1.0);
	float core = a * a * a * a * a;
	ALBEDO = glow_color.rgb * (a * a * 0.45 + core * 0.8) * strength * level;
}
