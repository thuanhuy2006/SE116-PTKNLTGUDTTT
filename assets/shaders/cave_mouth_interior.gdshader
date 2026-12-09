// Lòng cửa hang giả chiều sâu (interior mapping): một tấm phẳng dựng trong lòng vòm, shader dò tia nhìn vào một
// đường hầm ảo dốc xuống trong núi (sàn, 2 vách, vòm trần, vách cuối) → nhìn vào thấy hầm sâu ~9 m mà không phải
// khoét địa hình. Tọa độ cục bộ của tấm: +Z quay ra ngoài, hầm chạy về −Z.
// theme: 0 hầm mỏ (khung gỗ, đèn lồng, đường ray) · 1 pha lê (tinh thể lam phát sáng) · 2 dung nham (khe nứt
// dung nham, hơi nóng) · 3 hang nước (ướt, giọt nước lóng lánh, vũng nước).
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;

uniform sampler2D rock_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D floor_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D noise_tex : filter_linear, repeat_enable;
uniform int theme = 0;
uniform vec4 glow : source_color = vec4(1.0, 0.7, 0.4, 1.0);
uniform vec4 outside : source_color = vec4(0.22, 0.25, 0.32, 1.0);
uniform float power = 1.0;
uniform vec2 card = vec2(4.9, 4.9);
uniform float depth = 9.0;
uniform float floor_drop = 0.42;
uniform float taper = 0.32;

varying vec3 lp;
varying vec3 lcam;

void vertex() {
	lp = VERTEX;
	lcam = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
}

float half_w(float s) { return card.x * 0.47 * (1.0 - taper * s / depth); }
float floor_at(float s) { return -card.y * 0.5 + 0.12 - floor_drop * s; }
float roof_at(float s, float x) {
	float w = half_w(s);
	float h = (card.y - 0.35) * (1.0 - taper * 0.6 * s / depth);
	return floor_at(s) + h * (0.66 + 0.34 * sqrt(max(0.0, 1.0 - (x / w) * (x / w))));
}
// > 0 khi điểm còn trong lòng hầm
float inside(vec3 p) {
	float s = -p.z;
	float m = half_w(s) - abs(p.x);
	m = min(m, p.y - floor_at(s));
	m = min(m, roof_at(s, p.x) - p.y);
	m = min(m, depth - s);
	return m;
}

float nz(vec2 p) { return texture(noise_tex, p).r; }
float hash1(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
vec2 hash2(vec2 p) { return fract(sin(vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)))) * 43758.5453); }
// Voronoi: x = khoảng cách tới tâm gần nhất, y = tới tâm thứ 2, z = số ngẫu nhiên của ô, w = góc tới tâm
vec4 voro(vec2 g) {
	vec2 cell = floor(g);
	vec2 f = fract(g);
	float d1 = 9.0;
	float d2 = 9.0;
	float rnd = 0.0;
	float ang = 0.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 c = cell + vec2(float(x), float(y));
			vec2 dd = vec2(float(x), float(y)) + hash2(c) - f;
			float dist = length(dd);
			if (dist < d1) { d2 = d1; d1 = dist; rnd = hash1(c); ang = atan(dd.y, dd.x); }
			else if (dist < d2) { d2 = dist; }
		}
	}
	return vec4(d1, d2, rnd, ang);
}

void fragment() {
	vec3 d = normalize(lp - lcam);
	vec3 o = lp;
	vec3 col = vec3(0.0);
	if (d.z < -0.0005) {
		// dò tia: bước đều rồi chia đôi
		float t_max = (depth + 0.5) / -d.z;
		float dt = t_max / 56.0;
		float t = 0.0;
		for (int i = 0; i < 56; i++) {
			if (inside(o + d * (t + dt)) < 0.0) { break; }
			t += dt;
		}
		float a = t;
		float b = t + dt;
		for (int i = 0; i < 6; i++) {
			float m = (a + b) * 0.5;
			if (inside(o + d * m) < 0.0) { b = m; } else { a = m; }
		}
		vec3 h = o + d * b;
		float s = clamp(-h.z, 0.0, depth);
		float w = half_w(s);
		float fl = floor_at(s);
		// mặt trúng: 0 sàn · 1 vách · 2 trần · 3 vách cuối
		float e_floor = abs(h.y - fl);
		float e_wall = abs(abs(h.x) - w);
		float e_roof = abs(roof_at(s, h.x) - h.y);
		float e_back = abs(depth - s);
		int face = 0;
		float best = e_floor;
		if (e_wall < best) { best = e_wall; face = 1; }
		if (e_roof < best) { best = e_roof; face = 2; }
		if (e_back < best) { face = 3; }

		vec2 uv = face == 0 ? vec2(h.x, s) : (face == 1 ? vec2(s, h.y) : (face == 2 ? vec2(h.x, s) : vec2(h.x, h.y)));
		vec3 rock = texture(rock_tex, uv * 0.32).rgb;
		vec3 base = face == 0 ? texture(floor_tex, uv * 0.42).rgb * 0.8 : rock * vec3(0.78, 0.74, 0.70);
		float n = nz(uv * 0.21 + vec2(0.37, 0.11));

		// ánh sáng: trời ngoài cửa (nhạt dần vào trong) + đèn / phát sáng theo kiểu hang
		vec3 light = outside.rgb * exp(-s * 0.75) * (face == 0 ? 1.15 : 0.8);
		vec3 emit = vec3(0.0);
		float depth_glow = smoothstep(2.0, depth, s);
		if (theme == 0) {
			// đèn lồng treo xen kẽ 2 bên
			for (int k = 0; k < 3; k++) {
				float ls = 2.0 + float(k) * 2.8;
				vec3 lpos = vec3((k % 2 == 0 ? 1.0 : -1.0) * (half_w(ls) - 0.35), floor_at(ls) + 2.3, -ls);
				float dd = dot(h - lpos, h - lpos);
				light += glow.rgb * 2.4 / (1.0 + dd * 1.1);
				// bầu đèn
				vec3 v = h - lpos;
				if (face == 1 && abs(v.z) < 0.18 && abs(v.y) < 0.24) { emit += glow.rgb * 2.2; }
			}
			// khung gỗ chống lò
			for (int k = 0; k < 4; k++) {
				float fs = 1.1 + float(k) * 2.6;
				float band = 1.0 - smoothstep(0.13, 0.2, abs(s - fs));
				if (face != 0 && face != 3 && band > 0.0) {
					float grain = 0.8 + 0.4 * nz(vec2(h.y * 2.0, fs));
					base = mix(base, vec3(0.42, 0.27, 0.15) * grain, band);
				}
			}
			// đường ray + tà vẹt
			if (face == 0) {
				float tie = step(fract(s * 1.4), 0.32) * step(abs(h.x), 0.85);
				base = mix(base, vec3(0.32, 0.21, 0.13), tie);
				float rail = 1.0 - smoothstep(0.03, 0.06, abs(abs(h.x) - 0.5));
				base = mix(base, vec3(0.55, 0.55, 0.58), rail);
			}
		} else if (theme == 1) {
			// tinh thể lam mọc thành mảnh nhọn (hình thoi dựng đứng, 2 mặt sáng / tối), mỗi ô lưới tối đa 1 mảnh
			vec2 g = uv * vec2(1.1, 0.9);
			float cr = 0.0;
			float facet = 0.0;
			for (int yy = -1; yy <= 1; yy++) {
				for (int xx = -1; xx <= 1; xx++) {
					vec2 c = floor(g) + vec2(float(xx), float(yy));
					float rr = hash1(c + 7.0);
					if (rr < 0.5) { continue; }
					vec2 ctr = c + 0.25 + 0.5 * hash2(c);
					vec2 q = g - ctr;
					float tilt = (hash1(c + 3.0) - 0.5) * 0.9;
					q = vec2(q.x - q.y * tilt, q.y);
					float wdt = mix(0.13, 0.24, hash1(c + 11.0));
					float hgt = mix(0.45, 0.85, rr);
					float k = abs(q.x) / wdt + abs(q.y) / hgt;
					if (k < 1.0 && k < 1.0 - cr * 0.0) {
						cr = 1.0;
						facet = (q.x > 0.0 ? 1.0 : 0.45) * (0.75 + 0.5 * hash1(c + 5.0)) + 0.6 * smoothstep(0.75, 1.0, k);
					}
				}
			}
			// trên sàn chỉ mọc sát chân vách (giữa lối để trống)
			if (face == 0) { cr *= smoothstep(w - 1.5, w - 0.7, abs(h.x)); }
			float tw = 0.85 + 0.15 * sin(TIME * 1.7 + n * 20.0);
			vec3 crystal = glow.rgb * (0.4 + 0.9 * facet) * (0.9 + 1.2 * depth_glow) * tw;
			emit += crystal * cr;
			base *= 1.0 - cr;
			base = mix(base, base * vec3(0.7, 0.85, 1.05), 0.5);
			light += glow.rgb * (0.25 + 1.1 * depth_glow);
		} else if (theme == 2) {
			// mạng khe nứt dung nham (cạnh ô Voronoi), khe rộng + nóng dần vào sâu
			vec4 v = voro(uv * 1.05 + vec2(1.3, 4.2));
			float cr = (1.0 - smoothstep(0.015, 0.04 + 0.05 * depth_glow, v.y - v.x)) * smoothstep(0.25, 0.55, nz(uv * 0.2 + vec2(0.7, 0.1)) + 0.3 * depth_glow);
			float pulse = 0.8 + 0.2 * sin(TIME * 2.1 + s * 0.9);
			emit += vec3(1.0, 0.36, 0.06) * cr * (0.8 + 2.2 * depth_glow) * pulse;
			base *= vec3(0.55, 0.5, 0.5);
			light += glow.rgb * (0.35 + 1.6 * depth_glow) * (face == 0 ? 1.0 : 0.8);
		} else {
			// hang ướt: bóng nước, giọt lóng lánh, vũng nước dưới sàn
			base *= vec3(0.7, 0.82, 0.86);
			float wet = smoothstep(0.45, 0.8, n);
			light += glow.rgb * (0.2 + 0.7 * depth_glow);
			vec4 v = voro(uv * 1.3 + vec2(0.0, -TIME * 0.12));
			float sp = step(0.9, v.z) * (1.0 - smoothstep(0.03, 0.06, v.x));
			emit += vec3(0.7, 0.95, 1.0) * sp * 1.2;
			if (face == 0) {
				float pool = smoothstep(0.45, 0.6, nz(uv * 0.12 + vec2(0.3, 0.6)));
				base = mix(base, vec3(0.05, 0.12, 0.14), pool);
				emit += glow.rgb * pool * 0.25 * (0.7 + 0.3 * sin(TIME + s));
			}
			base = mix(base, base * 1.25, wet);
		}
		col = base * light + emit;
		// vách cuối: tối hẳn, chỉ còn quầng màu kiểu hang
		if (face == 3) {
			float halo = 1.0 - smoothstep(0.0, 1.6, length(vec2(h.x, h.y - floor_at(depth) - 1.2)));
			col = col * 0.35 + glow.rgb * halo * 0.9;
		}
		// sương tối phủ dần theo độ sâu
		vec3 fog = glow.rgb * 0.05;
		col = mix(col, fog, 1.0 - exp(-s * 0.2));
	}
	ALBEDO = col * mix(0.25, 1.0, power);
}
