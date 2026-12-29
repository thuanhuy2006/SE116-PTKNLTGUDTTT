// Vải cờ trong bão cát: mép trên giữ nguyên, thân vải bị gió hất bay ra theo `wind` (hệ tọa độ của vật) và gợn sóng dần về đuôi.
shader_type spatial;
render_mode cull_disabled, specular_disabled;

uniform vec4 color : source_color = vec4(0.95, 0.53, 0.33, 1.0);
uniform vec3 wind = vec3(0.0, 0.0, 1.0);
uniform float top_y = 2.91;
uniform float len = 1.95;
uniform float lift = 1.0;      // góc hất (rad)
uniform float flap = 1.0;      // gợn sóng mạnh yếu (gió nhẹ ngoài bão < 1)

varying vec3 lit;

void vertex() {
	float d = max(top_y - VERTEX.y, 0.0);
	float k = d / len;
	float w = (sin(k * 6.5 - TIME * 15.0) * 0.20 * flap + sin(k * 3.0 - TIME * 8.3 + VERTEX.x * 3.0) * 0.10) * k * flap;
	float a = lift * (1.0 + 0.10 * sin(TIME * 5.3)) + w * 0.8;
	vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), wind));
	VERTEX = vec3(VERTEX.x, top_y, VERTEX.z) + wind * d * sin(a) - vec3(0.0, d * cos(a), 0.0) + side * w * 0.45 * len * k;
	NORMAL = normalize(cos(a) * wind + sin(a) * vec3(0.0, 1.0, 0.0));
	lit = MODELVIEW_NORMAL_MATRIX * NORMAL;
}

void fragment() {
	NORMAL = normalize(lit);       // hai mặt vải sáng như nhau – không lốm đốm chỗ hai mặt chồng nhau
	ALBEDO = color.rgb;
	ROUGHNESS = 0.9;
}
