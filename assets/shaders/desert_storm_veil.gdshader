// Màn bụi của bão (12/2026): một tấm phẳng ở nóc dải bão; mỗi điểm ảnh đi xuyên lớp bụi dày `top` mét dọc tia nhìn, cộng dồn
// `layers` lớp bụi mỏng. Dáng bụi lấy từ ảnh mô phỏng (bụi bị gió xoáy kéo, gập – mềm, không viền); mỗi lớp bay một tốc độ nên
// dáng đổi liên tục chứ không trượt nguyên khối. Đậm ở tim dải, loang mờ dần ra hai bên, mỏng đi trên tia nhìn tới Foxy.
shader_type spatial;
render_mode blend_mix, unshaded, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform sampler2D dust_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D height_tex : filter_linear, repeat_disable;
uniform vec4 col_light : source_color = vec4(0.95, 0.75, 0.46, 1.0);
uniform vec4 col_dark : source_color = vec4(0.64, 0.41, 0.23, 1.0);
uniform vec2 size = vec2(18.0, 48.0);
uniform float core = 8.0;           // nửa bề ngang phần đậm – ra ngoài thì loang dần tới mép `size`
uniform float top = 5.0;
uniform float speed = 13.0;
uniform float density = 1.0;
uniform int layers = 7;
uniform vec3 foxy = vec3(0.0, -200.0, 0.0);

// Mắt bão: khoảng lặng giữa bão. eye = tâm (x, z so với gốc dải, trục thế giới), bán kính x, z · lane = nửa bề rộng lối vào từ phía nam
uniform vec4 eye = vec4(0.0);
uniform float lane = 0.0;
uniform float south = 1000.0;      // quá tâm mắt bão về phía nam bấy nhiêu mét thì hết bão
uniform float strength = 1.0;       // 0 = bão đã tan

/** Sâu trong bão bao nhiêu mét tính từ mép mắt bão (âm = đang ở khoảng lặng). q: x, z thế giới so với gốc dải */
float eye_out(vec2 q) {
	if (eye.z <= 0.0) { return 100.0; }
	q -= eye.xy;
	float d = (length(q / eye.zw) - 1.0) * min(eye.z, eye.w);
	if (q.y > 0.0) { d = min(d, abs(q.x) - lane); }
	d = min(d, south - q.y);
	return d;
}

varying vec3 lp;       // điểm trên nóc
varying vec3 lcam;     // camera trong hệ tọa độ dải bão
varying vec3 wp;
varying flat mat2 turn;      // hệ của dải → thế giới (mặt bằng)

void vertex() {
	turn = mat2(MODEL_MATRIX[0].xz, MODEL_MATRIX[2].xz);
	mat3 inv = transpose(mat3(MODEL_MATRIX));
	VERTEX.y = top;
	lp = VERTEX;
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	lcam = inv * (CAMERA_POSITION_WORLD - MODEL_MATRIX[3].xyz);
}

void fragment() {
	vec3 dir = normalize(lp - lcam);
	vec3 to = foxy - CAMERA_POSITION_WORLD;
	vec3 wdir = normalize(wp - CAMERA_POSITION_WORLD);
	float ray = length(to - wdir * dot(to, wdir));
	float thin = mix(0.10, 1.0, smoothstep(0.5, 3.2, ray));
	float n = float(layers);
	if (eye.z > 0.0 && max(eye_out(turn * lp.xz), eye_out(turn * (lp + dir * (top / max(-dir.y, 0.25))).xz)) < -2.5) {
		discard;          // cả tia nhìn nằm trong mắt bão
	}
	vec3 stride = dir * (top / n / max(-dir.y, 0.25));
	vec3 p = lp + stride * 0.5;
	// cơn giật: từng đợt bụi đậm nối nhau chạy dọc gió
	vec2 mid = (lp + stride * n * 0.7).xz;
	float gust = texture(dust_tex, vec2(mid.x * 0.013 + 0.1, mid.y * 0.015 - TIME * speed * 0.0125)).b;
	float gust2 = texture(dust_tex, vec2(mid.x * 0.026 + 0.7, mid.y * 0.021 - TIME * speed * 0.0145)).b;
	gust = smoothstep(0.18, 0.80, gust * 0.6 + gust2 * 0.4);
	vec3 col = vec3(0.0);
	float left = 1.0;
	for (int i = 0; i < layers; i++) {
		float k = float(i) / n;                                     // 0 nóc → 1 sát đất
		vec2 gg = texture(height_tex, p.xz / size + 0.5).rg;         // r = mặt đất · g = vách gần đó cao tới đâu
		float g = gg.r;
		float fast = speed * (1.15 - 0.45 * k);
		float bend = 0.9 * sin(p.z * 0.13 + k * 5.0 - TIME * 0.8);
		float a = texture(dust_tex, vec2((p.x + bend) * 0.047 + k * 0.37, p.z * 0.0205 - TIME * fast * 0.0205 + k * 0.61)).r;
		float b = texture(dust_tex, vec2((p.x - bend) * 0.083 + k * 0.83, p.z * 0.034 - TIME * fast * 1.25 * 0.034 + k * 0.29)).g;
		float m = a * 0.62 + b * 0.38;
		// tim dải đậm, hai bên loang; mép do chính các dải bụi tạo ra
		float x = (abs(p.x) - core) / (size.x * 0.5 - core);
		float side = 1.0 - smoothstep(-0.55, 1.0, x + (0.5 - a) * 0.55 + (0.5 - gust) * 0.45);
		side *= smoothstep(-1.6, 3.4, eye_out(turn * p.xz) + (a - 0.5) * 3.2 + (gust - 0.5) * 2.4);
		float ends = smoothstep(0.0, 9.0, size.y * 0.5 - abs(p.z));
		float low = smoothstep(0.0, 0.7, p.y - g) * (1.0 - smoothstep(1.2, 3.2, gg.g));
		float tall = smoothstep(0.0, 0.55, k + (gust - 0.45) * 0.5 + (m - 0.5) * 0.3);       // càng gần đất càng dày
		float d = side * ends * low * tall * (0.22 + 1.15 * smoothstep(0.22, 0.88, m)) * mix(0.68, 1.75, gust);
		float al = 1.0 - exp(-d * density * strength * thin * 5.0 / n);
		// bụi dày thì sáng (tán nắng), lớp dưới bị che nên sẫm – chuyển rất êm
		vec3 c = mix(col_dark.rgb, col_light.rgb, clamp(0.44 + 1.05 * (m - 0.5) + 0.42 * (gust - 0.5) - 0.34 * (k - 0.4), 0.0, 1.0));
		col += c * al * left;
		left *= 1.0 - al;
		p += stride;
	}
	ALPHA = 1.0 - left;
	ALBEDO = col / max(ALPHA, 0.001);
}
