// Vải rách + dây thừng vướng quanh bệ đá khu 5: màu đỉnh, alpha = độ dính (1 = đứng yên, 0 = đuôi bay tự do) – phần tự do phần phật theo gió bắc → nam.
shader_type spatial;
render_mode cull_disabled, specular_disabled;

uniform float flap = 1.0;

varying vec3 lit;

void vertex() {
	float k = 1.0 - COLOR.a;
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float t = TIME * 7.0 - k * 5.0 + dot(at.xz, vec2(0.9, 0.5));
	vec3 off = vec3(0.16 * sin(t * 0.7 + at.x), 0.20 * sin(t) + 0.07 * sin(t * 2.3 + at.x * 3.0), 0.07 * sin(t * 0.5)) * k * flap;
	VERTEX += (inverse(MODEL_MATRIX) * vec4(off, 0.0)).xyz;
	lit = (MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
}

void fragment() {
	vec3 n = normalize(lit);
	NORMAL = n * sign(dot(n, VIEW) + 0.0001);
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.95;
}
