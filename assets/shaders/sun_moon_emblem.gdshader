// Mặt đền Nhật Nguyệt (SunMoonShrine): nền đá lát vòng tròn đồng tâm, giữa là hoa văn mặt trời (nửa trái:
// đĩa + tia) và trăng khuyết (nửa phải) trong vòng viền khắc. `glow` 0..1 làm hoa văn phát sáng (lúc nạp năng lượng).
// Tọa độ lấy từ VERTEX cục bộ (đĩa nằm ngang, tâm ở gốc) chia cho `radius`.
shader_type spatial;
render_mode diffuse_lambert_wrap, specular_disabled;

uniform float radius = 1.8;
uniform vec4 stone : source_color = vec4(0.52, 0.5, 0.42, 1.0);
uniform vec4 grout : source_color = vec4(0.28, 0.27, 0.22, 1.0);
uniform vec4 sun_color : source_color = vec4(1.0, 0.72, 0.25, 1.0);
uniform vec4 moon_color : source_color = vec4(0.62, 0.78, 1.0, 1.0);
uniform vec4 engrave : source_color = vec4(0.76, 0.62, 0.36, 1.0);
uniform float glow : hint_range(0.0, 1.0) = 0.25;

varying vec2 p;

void vertex() {
	p = VERTEX.xz / radius;
}

float band(float x, float a, float b, float aa) {
	return smoothstep(a - aa, a, x) * (1.0 - smoothstep(b, b + aa, x));
}

void fragment() {
	float r = length(p);
	float ang = atan(p.y, p.x);
	float aa = 0.012;
	// Gạch lát: vòng đồng tâm + đường hướng tâm (số viên tăng dần ra ngoài)
	float ring_i = floor(r * 7.0);
	float ring_line = 1.0 - smoothstep(0.0, 0.06, abs(fract(r * 7.0) - 0.5) * 2.0 - 0.88);
	float segs = 6.0 + ring_i * 6.0;
	float rad_line = 1.0 - smoothstep(0.0, 0.08, abs(fract(ang / 6.2832 * segs + ring_i * 0.37) - 0.5) * 2.0 - 0.9);
	float tile_noise = fract(sin(dot(vec2(ring_i, floor(ang / 6.2832 * segs + ring_i * 0.37)), vec2(12.9898, 78.233))) * 43758.5453);
	vec3 col = stone.rgb * (0.85 + tile_noise * 0.25);
	col = mix(col, grout.rgb, max(ring_line, rad_line) * step(0.52, r));
	// Vòng viền khắc ngoài + trong
	float rings = band(r, 0.86, 0.9, aa) + band(r, 0.5, 0.53, aa) + band(r, 0.46, 0.47, aa);
	// Hoa văn giữa: nền đĩa khắc trơn
	float inner = 1.0 - smoothstep(0.46, 0.46 + aa, r);
	col = mix(col, stone.rgb * 0.78, inner);
	// Mặt trời (nửa trái): đĩa + 9 tia nhọn
	vec2 sc = vec2(-0.1, 0.0);
	vec2 sp = p - sc;
	float sr = length(sp);
	float sa = atan(sp.y, sp.x);
	float sun_disc = 1.0 - smoothstep(0.13, 0.13 + aa, sr);
	float ray = abs(fract(sa / 6.2832 * 12.0) - 0.5) * 2.0;           // 0 ở giữa tia
	float ray_len = mix(0.36, 0.17, ray);
	float sun_rays = (1.0 - smoothstep(ray_len, ray_len + aa, sr)) * step(0.16, sr) * step(sp.x, 0.06);
	float sun = clamp(sun_disc + sun_rays, 0.0, 1.0) * inner;
	// Trăng khuyết (nửa phải)
	float m1 = 1.0 - smoothstep(0.27, 0.27 + aa, length(p - vec2(0.16, 0.0)));
	float m2 = 1.0 - smoothstep(0.24, 0.24 + aa, length(p - vec2(0.27, 0.07)));
	float moon = clamp(m1 - m2, 0.0, 1.0) * step(0.02, p.x) * inner;
	// Sao nhỏ bên trăng
	float stars = 0.0;
	stars += 1.0 - smoothstep(0.018, 0.03, length(p - vec2(0.33, -0.2)));
	stars += 1.0 - smoothstep(0.014, 0.026, length(p - vec2(0.38, 0.16)));
	stars *= inner;
	// Tia sáng mặt trời / trăng ra vành ngoài: 4 nhánh hoa văn
	float spokes = band(abs(sin(ang * 2.0)), 0.0, 0.05, 0.02) * band(r, 0.53, 0.86, aa);
	vec3 eng = engrave.rgb;
	col = mix(col, eng, clamp(rings + spokes * 0.8, 0.0, 1.0));
	col = mix(col, sun_color.rgb * 0.85, sun);
	col = mix(col, moon_color.rgb * 0.8, clamp(moon + stars, 0.0, 1.0));
	ALBEDO = col;
	ROUGHNESS = 0.9;
	vec3 em = sun_color.rgb * sun + moon_color.rgb * clamp(moon + stars, 0.0, 1.0) + engrave.rgb * (rings + spokes) * 0.5;
	EMISSION = em * glow * 1.6;
}
