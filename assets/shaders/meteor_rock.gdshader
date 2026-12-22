shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled;
// Viên thiên thạch rơi (DragonMeteorRain): vị trí mỗi viên đặt sẵn ở chỗ rơi, shader tự đưa viên đá từ trên trời xuống theo `t`
// (giống vòng báo) – không phải gửi lại vị trí mỗi khung hình. INSTANCE_CUSTOM.x = trễ riêng của viên.
uniform float t = -10.0;
uniform float warn = 1.2;
uniform float fall = 0.7;
uniform vec3 from = vec3(9.0, 38.0, -6.0);
varying vec3 lp;

void vertex() {
	float q = (t - INSTANCE_CUSTOM.x - warn + fall) / fall;
	lp = VERTEX;
	float a = t * 7.0 + INSTANCE_CUSTOM.x * 40.0;
	vec3 k = normalize(from);
	vec3 v = VERTEX * cos(a) + cross(k, VERTEX) * sin(a) + k * dot(k, VERTEX) * (1.0 - cos(a));
	VERTEX = (q < 0.0 || q >= 1.0) ? vec3(0.0, -6.0, 0.0) : v + from * (1.0 - q) + vec3(0.0, 0.8, 0.0);
}

void fragment() {
	// đá đen nứt, dung nham rực trong khe
	float c = sin(lp.x * 5.1 + sin(lp.y * 4.3) * 1.7) * sin(lp.y * 4.7 + lp.z * 3.9) * sin(lp.z * 5.3 + sin(lp.x * 3.7));
	float hot = 1.0 - smoothstep(0.03, 0.22, abs(c));
	ALBEDO = mix(vec3(0.34, 0.09, 0.03), vec3(1.9, 0.85, 0.2), hot);
}
