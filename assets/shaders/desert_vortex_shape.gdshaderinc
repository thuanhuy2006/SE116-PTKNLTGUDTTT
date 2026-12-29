// Dáng lốc cát dùng chung cho thân, dải gió và đá vụn (để mọi lớp uốn cùng nhau). v: 0 chân → 1 ngọn · a: góc (rad)
uniform float height = 6.8;
uniform vec2 radius = vec2(0.44, 1.85);       // chân, ngọn
uniform float grow : hint_range(0.0, 1.0) = 1.0;

float vortex_radius(float v, float a, float t) {
	float r = mix(radius.x, radius.y, pow(v, 1.25));
	r *= 1.0 + 0.075 * sin(v * 15.0 - t * 4.2);            // từng nấc phình chạy lên
	r *= 1.0 + 0.045 * sin(a * 2.0 - t * 4.0 + v * 5.0);
	r += 0.42 * exp(-v * 13.0);                            // chân xòe sát đất
	return r * mix(1.5, 1.0, grow);
}

vec3 vortex_point(float v, float a, float extra, float t) {
	float h = height * mix(0.06, 1.0, grow * grow);
	float r = vortex_radius(v, a, t) + extra;
	float k = v * v * grow;
	vec2 bend = vec2(sin(t * 1.3 + v * 3.6), cos(t * 1.05 + v * 3.1)) * 0.42 * k;
	return vec3(cos(a) * r + bend.x, v * h, sin(a) * r + bend.y);
}

// Cát thưa ra ngay trước mặt Foxy (lúc bay lên vẫn thấy)
float foxy_window(vec3 w, vec3 cam, vec3 foxy) {
	vec3 d = normalize(w - cam);
	vec3 to = foxy - cam;
	return smoothstep(0.5, 1.3, length(to - d * dot(to, d)));
}
