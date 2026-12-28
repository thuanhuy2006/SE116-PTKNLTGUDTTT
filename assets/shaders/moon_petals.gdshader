// Cánh hoa Cây Trăng (1 MultiMesh). INSTANCE_CUSTOM: r = thứ tự / pha, g = hạt giống, b = độ sáng, a = loại
//   a = 0: cánh rơi mãi quanh cây – lật vòng trong không gian, trôi chéo theo gió, chạm đất thì nằm lại một lúc. Vị trí node = chỗ rời cành
//   a = 1: luồng gió lúc cây nở (`gust` 0..1) cuốn cánh hoa từ tán bay tới cổng rồi nằm lại hai bên lối. Vị trí node = chỗ nằm
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

uniform float show = 0.0;
uniform float gust = 0.0;
uniform float life = 8.0;
uniform vec3 wind = vec3(0.55, -1.15, 1.5);
uniform float floor_y = 1.06;
uniform vec3 canopy = vec3(0.0);
uniform vec3 cool : source_color = vec3(0.82, 0.72, 1.0);
uniform vec3 warm : source_color = vec3(1.0, 0.95, 0.92);
uniform sampler2D tex : source_color, filter_linear_mipmap;
varying vec3 v_col;

mat3 turn(vec3 a, float g) {
	a = normalize(a);
	float s = sin(g), c = cos(g), o = 1.0 - c;
	return mat3(vec3(o * a.x * a.x + c, o * a.x * a.y + a.z * s, o * a.z * a.x - a.y * s),
			vec3(o * a.x * a.y - a.z * s, o * a.y * a.y + c, o * a.y * a.z + a.x * s),
			vec3(o * a.z * a.x + a.y * s, o * a.y * a.z - a.x * s, o * a.z * a.z + c));
}

void vertex() {
	float g = INSTANCE_CUSTOM.g * 6.28;
	vec3 o = MODEL_MATRIX[3].xyz;
	float size = length(MODEL_MATRIX[0].xyz);
	vec3 p;
	float s;
	float spin;
	float down;      // 1 = đã nằm trên đất
	if (INSTANCE_CUSTOM.a < 0.5) {
		float age = fract(TIME / life + INSTANCE_CUSTOM.r);
		float t = age * life;
		p = o + wind * t + vec3(sin(t * 1.1 + g) * 0.9, 0.35 * sin(t * 1.9 + g * 2.0), cos(t * 0.9 + g) * 0.8);
		down = step(p.y, floor_y);
		s = smoothstep(0.0, 0.08, age) * (1.0 - smoothstep(0.88, 1.0, age)) * show;
		spin = t * 2.2 + g;
	} else {
		float k = clamp((gust * 1.55 - INSTANCE_CUSTOM.r * 0.55), 0.0, 1.0);
		float e = k * k * (3.0 - 2.0 * k);
		vec3 from = canopy + vec3(sin(g * 3.0) * 5.0, 1.5 * cos(g * 5.0), 2.0 + 1.5 * cos(g * 2.0));
		p = mix(from, vec3(o.x, floor_y, o.z), vec3(e, k * k, e));
		p += vec3(sin(k * 9.0 + g), 0.6 * sin(k * 13.0 + g), cos(k * 8.0 + g)) * 0.9 * (1.0 - k) * smoothstep(0.0, 0.15, k);
		down = step(0.999, k);
		s = smoothstep(0.0, 0.06, k);
		spin = k * 16.0 + g;
	}
	p.y = max(p.y, floor_y);
	vec3 v = down > 0.5 ? vec3(VERTEX.x * cos(g) - VERTEX.y * sin(g), 0.0, VERTEX.x * sin(g) + VERTEX.y * cos(g))
			: turn(vec3(sin(g), 0.6, cos(g)), spin) * VERTEX;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(p + v * size * s, 1.0)).xyz;
	v_col = mix(cool, warm, INSTANCE_CUSTOM.b) * mix(1.1, 0.85, down);
}

void fragment() {
	vec4 t = texture(tex, UV);
	ALBEDO = v_col * t.rgb;
	ALPHA = t.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
}
