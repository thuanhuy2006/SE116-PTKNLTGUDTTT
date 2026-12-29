// Bão cát chảy dưới vực khu 5 (`StormGorge`) – cùng chất với cơn bão khu 1 (`desert_storm_veil`): cùng ảnh bụi, bảng màu, tốc độ, cách đi xuyên
// nhiều lớp bụi mỏng. Khác: chạy theo dòng từ bắc xuống nam, tách qua hai bên cột đá, và bên dưới là đáy vực tối nên chỗ bụi mỏng thấy sâu hun hút.
// UV của lưới = tọa độ theo dòng chảy (mét) – builder tính sẵn. COLOR: r cát dồn trước cột đá, g vệt khuất sau cột, b càng gần vách càng lớn, a sát vật chắn.
shader_type spatial;
render_mode blend_mix, unshaded, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform sampler2D dust_tex : filter_linear_mipmap, repeat_enable;
uniform vec4 col_light : source_color = vec4(0.95, 0.75, 0.46, 1.0);
uniform vec4 col_dark : source_color = vec4(0.64, 0.41, 0.23, 1.0);
uniform vec4 col_floor : source_color = vec4(0.23, 0.13, 0.075, 1.0);
uniform float speed = 13.0;
uniform float top = 4.5;           // bụi dày bao nhiêu mét
uniform float density = 1.0;
uniform float solid = 1.0;         // 1 = mặt bão (kín, thấy đáy vực tối) · 0 = lớp bụi mỏng bay bên trên
uniform float phase = 0.0;
uniform int layers = 6;

varying vec3 lp;

void vertex() {
	float w = sin(UV.y * 0.30 - TIME * speed * 0.30 + 1.3 * sin(UV.x * 0.16) + phase);
	VERTEX.y += (0.30 * w + 0.16 * sin(UV.x * 0.55 + UV.y * 0.42 - TIME * 4.2)) * (1.0 - 0.7 * COLOR.b) + 0.55 * COLOR.r;
	lp = VERTEX;
}

void fragment() {
	vec3 cam = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	vec3 dir = normalize(lp - cam);
	float n = float(layers);
	vec2 stride = dir.xz * (top / n / max(-dir.y, 0.35));
	vec2 p = UV + stride * 0.5;
	// cơn giật: từng đợt bụi đậm nối nhau chạy xuống phía nam
	float gust = texture(dust_tex, vec2(p.x * 0.013 + 0.1, p.y * 0.015 - TIME * speed * 0.0125)).b;
	float gust2 = texture(dust_tex, vec2(p.x * 0.026 + 0.7, p.y * 0.021 - TIME * speed * 0.0145)).b;
	gust = smoothstep(0.18, 0.80, gust * 0.6 + gust2 * 0.4);
	vec3 col = vec3(0.0);
	float left = 1.0;
	for (int i = 0; i < layers; i++) {
		float k = float(i) / n;                    // 0 mặt trên → 1 sâu
		float fast = speed * (1.15 - 0.45 * k);
		float bend = 0.9 * sin(p.y * 0.13 + k * 5.0 + phase - TIME * 0.8);
		float a = texture(dust_tex, vec2((p.x + bend) * 0.047 + k * 0.37 + phase * 0.17, p.y * 0.0205 - TIME * fast * 0.0205 + k * 0.61)).r;
		float b = texture(dust_tex, vec2((p.x - bend) * 0.083 + k * 0.83, p.y * 0.034 - TIME * fast * 1.25 * 0.034 + k * 0.29 + phase * 0.23)).g;
		float wide = texture(dust_tex, vec2((p.x + bend * 1.6) * 0.026 + k * 0.21 + phase * 0.31, p.y * 0.0085 - TIME * fast * 0.0085 + k * 0.17)).r;   // dải lớn: dễ thấy dòng chảy
		float m = a * 0.36 + b * 0.18 + wide * 0.46;
		float d = (0.05 + 1.05 * smoothstep(0.32, 0.72, m)) * mix(0.45, 1.6, gust) * (1.0 + 0.9 * COLOR.r) * (1.0 - 0.55 * COLOR.g);
		float al = 1.0 - exp(-d * density * 4.2 / n);
		vec3 c = mix(col_dark.rgb, col_light.rgb, clamp(0.36 + 2.1 * (m - 0.5) + 0.55 * (gust - 0.5) - 0.85 * k + 0.25 * COLOR.r, 0.0, 1.0));
		col += c * al * left;
		left *= 1.0 - al;
		p += stride;
	}
	if (solid > 0.5) {
		col = col * 0.92 + col_floor.rgb * left;
		col *= 1.0 - 0.50 * COLOR.b - 0.12 * COLOR.g;      // chân vách khuất nắng
		ALBEDO = col;
		ALPHA = 1.0;
	} else {
		ALPHA = (1.0 - left) * (1.0 - 0.75 * COLOR.b) * (1.0 - COLOR.a);
		ALBEDO = col / max(1.0 - left, 0.001);
	}
}
