// Cát bay ở mép màn hình của map Sa mạc (`SandWind`): khám phá thì mỏng và sáng, trong bão thì bụi tạt qua mép khung hình, CÙNG chiều với gió ngoài kia; càng vào sâu / ở lâu càng lấn
// vào trong, giữa màn hình luôn trong để thấy Foxy. Độ đậm tính ở đỉnh lưới thưa (OverlayGrid), điểm ảnh chỉ lấy ảnh bụi 2 lần,
// không đọc lại ảnh màn hình (điện thoại).
shader_type canvas_item;
render_mode unshaded, blend_mix;

uniform sampler2D dust_tex : filter_linear_mipmap, repeat_enable;
uniform float amount : hint_range(0.0, 1.0) = 0.0;   // 0 ngoài bão … 1 ở sâu, gió mạnh nhất
uniform vec2 flow = vec2(-0.4, 0.9);                 // hướng gió trên màn hình (đã chuẩn hóa)
uniform float aspect = 1.78;
uniform float clock = 0.0;                           // thời gian tích lũy (đổi tốc độ mà dáng bụi không giật)
uniform vec4 col_light : source_color = vec4(0.88, 0.66, 0.39, 1.0);
uniform vec4 col_dark : source_color = vec4(0.33, 0.21, 0.12, 1.0);

varying float edge;      // 0 giữa … ~1 giữa cạnh … ~1,4 góc
varying vec2 along;      // (ngang gió, dọc gió) theo chiều cao màn hình

void vertex() {
	vec2 q = UV * 2.0 - 1.0;
	vec2 p = q * vec2(aspect, 1.0) * 0.5;
	// hình chữ nhật bo tròn: ôm theo khung màn hình chứ không thành vòng tròn
	edge = pow(pow(abs(q.x), 3.0) + pow(abs(q.y), 3.0), 1.0 / 3.0);
	edge -= dot(normalize(q + vec2(0.0001)), flow) * 0.10 * length(q);   // cát tạt vào từ phía đầu gió
	along = vec2(dot(p, vec2(-flow.y, flow.x)), dot(p, flow));
}

void fragment() {
	float t = clock;
	// mảng bụi to, mềm (không thành sợi): lấy ảnh ở cỡ lớn, nhòe thêm một bậc mip
	float a = textureLod(dust_tex, vec2(along.x * 0.30, along.y * 0.15 - t * 0.40), 2.5).r;
	float b = textureLod(dust_tex, vec2(along.x * 0.55 + 0.37, along.y * 0.25 - t * 0.68), 2.0).g;
	float m = smoothstep(0.15, 0.85, a * 0.6 + b * 0.4);
	// cơn giật: rìa lấn vào rồi lùi ra
	float gust = 0.5 + 0.5 * sin(t * 2.1 + sin(t * 0.9) * 1.7);
	float inner = mix(0.92, 0.42, amount) - 0.08 * gust * amount;
	float rim = smoothstep(inner, inner + 0.58, edge + (m - 0.5) * 0.50);
	float corner = smoothstep(0.85, 1.35, edge);
	float al = rim * (0.62 + 0.38 * m) * mix(0.70, 1.0, amount);
	al = max(al, corner * 0.80 * amount);
	// sắc chuyển êm từ bụi sáng (phía trong) sang nâu sẫm (sát khung), mảng bụi chỉ làm lung linh nhẹ
	float tone = clamp(0.88 - 0.96 * smoothstep(0.15, 0.6, amount) * smoothstep(inner + 0.18, 1.16, edge) + 0.55 * (m - 0.5), 0.0, 1.0);
	COLOR = vec4(mix(col_dark.rgb, col_light.rgb, tone), clamp(al, 0.0, 0.90) * smoothstep(0.0, 0.12, amount));
}
