// Phần tô mặt đất dùng chung của mountain_terrain_mesh.gdshader và mountain_terrain_fade.gdshader
// (include sau khối uniform của shader chính).
// natural_ground = true (map Núi ngoài trời): cỏ / đất / đá lát hòa vào nhau theo vân, đá cũ mòn, màu dịu.
// natural_ground = false (hang – mountain_caves_terrain_material): cách tô cũ, giữ nguyên.

uniform bool natural_ground = false;
// Sỏi đá vụn lẫn trong đất nện
uniform sampler2D gravel_tex : source_color, filter_linear_mipmap, repeat_enable;

float layer(float v, float n) {
	return smoothstep(0.5 - edge_softness, 0.5 + edge_softness, v + (n - 0.5) * edge_breakup);
}

vec4 ground_legacy(vec2 p, float wy, vec3 s) {
	vec3 grass_raw = texture(grass_tex, p * grass_scale).rgb;
	float r1 = texture(mask_noise, p * region_scale + vec2(0.17, 0.43)).r;
	float r2 = texture(mask_noise, p * region_scale * 0.7 + vec2(0.71, 0.29)).r;
	vec3 grass_col = grass_raw * grass_tint.rgb * mix(grass_dark, grass_light, smoothstep(0.25, 0.75, r1));
	grass_col *= mix(grass_cool.rgb, grass_warm.rgb, smoothstep(0.3, 0.7, r2));

	vec3 rock_raw = texture(base_rock_tex, p * base_scale).rgb;
	vec3 rock_col = rock_raw * rock_tint.rgb * mix(0.88, 1.08, smoothstep(0.25, 0.75, r1));
	float alt_t = smoothstep(alpine_rock_start, alpine_rock_end, wy + (r1 - 0.5) * 3.0);
	vec3 col = mix(grass_col, rock_col, alt_t);

	vec3 trail = texture(trail_tex, p * trail_scale).rgb * trail_tint.rgb;
	vec3 paving = texture(paving_tex, p * paving_scale).rgb * paving_tint.rgb;
	vec3 basalt = texture(basalt_tex, p * basalt_scale).rgb * basalt_tint.rgb;
	vec3 lava_rock = texture(lava_rock_tex, p * lava_rock_scale).rgb * 0.85;

	float n1 = texture(mask_noise, p * 0.08).r;
	float n2 = texture(mask_noise, p * 0.11 + vec2(0.31, 0.77)).r;
	float n3 = texture(mask_noise, p * 0.09 + vec2(0.63, 0.21)).r;

	// Band 1 (0..0.58): Đá bazan cháy đen / nguội (basalt_tex) cho Núi Lửa Đông Bắc & Thung Lũng Dung Nham Nam
	float basalt_in = clamp(s.b / 0.58, 0.0, 1.0);
	float basalt_factor = clamp(layer(basalt_in * basalt_strength, n3), 0.0, 1.0);
	col = mix(col, basalt * mix(0.86, 1.12, smoothstep(0.25, 0.75, r1)), basalt_factor);

	// Band 2 (0.66..1.0): Viền hẹp đá dung nham ôm sát mép dòng dung nham & chân thác
	float magma_in = smoothstep(0.66, 0.92, s.b);
	float magma_factor = clamp(layer(magma_in, n3), 0.0, 1.0);
	col = mix(col, lava_rock, magma_factor);

	// Đường mòn đất nâu ấm (s.r) - ám tro núi lửa nếu nằm trong vùng cháy
	float gl = dot(grass_raw, vec3(0.333));
	float trail_factor = clamp(layer(s.r * trail_strength, mix(n1, gl * 1.8, 0.22)), 0.0, 1.0);
	vec3 trail_scorched = mix(trail, basalt * 0.90, basalt_factor * 0.65);
	col = mix(col, trail_scorched, trail_factor);

	// Worn earth-step stairs: encoded as s.r > 0.55 and s.g in [0.22, 0.65]
	float worn_mask = smoothstep(0.50, 0.65, s.r) * smoothstep(0.18, 0.30, s.g) * (1.0 - smoothstep(0.62, 0.74, s.g));
	float step_wave = fract(wy * 2.45 + (n2 - 0.5) * 0.28);
	float step_tread = smoothstep(0.32, 0.52, step_wave) * (1.0 - smoothstep(0.78, 0.92, step_wave));
	float step_riser = 1.0 - smoothstep(0.0, 0.24, step_wave);
	vec3 worn_step_col = mix(trail_scorched * (1.0 - 0.22 * step_riser), paving * 0.86, step_tread * 0.68);
	col = mix(col, worn_step_col, worn_mask);

	// Đá lát cổ đại Dwarven (s.g >= 0.66 or outside worn_mask)
	float full_pav_in = smoothstep(0.62, 0.78, s.g) * (1.0 - worn_mask) + s.g * (1.0 - smoothstep(0.45, 0.60, s.r));
	float paving_factor = clamp(layer(clamp(full_pav_in, 0.0, 1.0) * paving_strength, n2), 0.0, 1.0);
	col = mix(col, paving, paving_factor);

	float heat = clamp((lava_rock.r - lava_rock.b) * 1.65, 0.0, 1.0);
	float crack = smoothstep(0.28, 0.72, heat) * magma_factor * (1.0 - paving_factor);

	return vec4(col, crack);
}

float lum(vec3 c) { return dot(c, vec3(0.299, 0.587, 0.114)); }
vec3 tone(vec3 c, float keep, vec3 tint) { return mix(vec3(lum(c)), c, keep) * tint; }
float nz(vec2 p) { return smoothstep(0.22, 0.78, texture(mask_noise, p).r); }
vec2 rot(vec2 p, float a) { return vec2(p.x * cos(a) - p.y * sin(a), p.x * sin(a) + p.y * cos(a)); }
// Lớp trên (độ cao vân h) phủ lên lớp dưới theo độ phủ w: chỗ trũng của vân (khe đá, gốc cỏ) bị lấp trước – mép chuyển theo hình viên đá / sợi cỏ, không theo vòng tròn mờ
float hblend(float w, float h, float soft) { return smoothstep(0.5 - soft, 0.5 + soft, w * 1.5 - 0.25 + (h - 0.5) * 0.9 * (1.0 - abs(w * 2.0 - 1.0))); }

vec4 ground_natural(vec2 p, float wy, vec3 s) {
	float r1 = nz(p * region_scale + vec2(0.17, 0.43));
	float r2 = nz(p * region_scale * 0.7 + vec2(0.71, 0.29));
	float n1 = nz(p * 0.08);
	float n2 = nz(p * 0.11 + vec2(0.31, 0.77));
	float n3 = texture(mask_noise, p * 0.09 + vec2(0.63, 0.21)).r;
	float nf = nz(p * 0.31 + vec2(0.11, 0.53));

	// Cỏ: trộn 2 cỡ / 2 hướng vân (bớt lặp), giảm bão hòa, loang cỏ khô – cỏ đậm theo vùng lớn
	vec3 ga = texture(grass_tex, p * grass_scale).rgb;
	vec3 gb = texture(grass_tex, rot(p, 1.1) * grass_scale * 0.63).rgb;
	vec3 grass_raw = mix(ga, gb, smoothstep(0.35, 0.65, n1));
	vec3 grass_col = tone(grass_raw, 0.62, vec3(0.80, 0.86, 0.74));
	grass_col *= mix(vec3(0.78, 0.92, 0.90), vec3(1.16, 1.06, 0.82), r2) * mix(0.82, 1.12, r1);

	vec3 gravel = tone(texture(gravel_tex, p * 0.30).rgb, 0.8, vec3(0.50, 0.47, 0.41));
	float gravel_h = lum(gravel) * 1.5;
	vec3 da = texture(trail_tex, p * trail_scale).rgb;
	vec3 db = texture(trail_tex, rot(p, 0.8) * trail_scale * 0.57).rgb;
	vec3 dirt = tone(mix(da, db, smoothstep(0.3, 0.7, n2)), 0.40, vec3(1.62, 1.66, 1.42)) * mix(0.86, 1.14, r1);
	// Đất nện lẫn sỏi (sỏi gom thành đám)
	vec3 earth = mix(dirt, gravel, smoothstep(0.62, 0.95, n2 * 0.75 + gravel_h * 0.42) * 0.8);

	vec3 rock_raw = texture(base_rock_tex, p * base_scale).rgb;
	vec3 rock_col = rock_raw * rock_tint.rgb * mix(0.84, 1.10, r1);
	float alt_t = smoothstep(alpine_rock_start, alpine_rock_end, wy + (r1 - 0.5) * 3.0);
	vec3 col = mix(grass_col, earth, hblend(smoothstep(0.92, 1.10, nf * 0.5 + r1 * 0.62), 1.0 - lum(grass_raw), 0.25) * 0.85);
	col = mix(col, rock_col, alt_t);

	vec3 basalt = texture(basalt_tex, p * basalt_scale).rgb * basalt_tint.rgb;
	vec3 lava_rock = texture(lava_rock_tex, p * lava_rock_scale).rgb * 0.85;
	float basalt_in = clamp(s.b / 0.58, 0.0, 1.0);
	float basalt_factor = clamp(layer(basalt_in * basalt_strength, n3), 0.0, 1.0);
	col = mix(col, basalt * mix(0.86, 1.12, r1), basalt_factor);
	float magma_factor = clamp(layer(smoothstep(0.66, 0.92, s.b), n3), 0.0, 1.0);
	col = mix(col, lava_rock, magma_factor);

	// Đá lát: ghép 2 hướng vân, sáng tối từng mảng, khe lấp rêu / đất
	vec3 pa = texture(paving_tex, p * paving_scale).rgb;
	vec3 pb = texture(paving_tex, rot(p, 0.65) * paving_scale * 0.74 + 0.37).rgb;
	float pick = smoothstep(0.46, 0.54, nz(p * 0.05 + vec2(0.4, 0.9)) + (lum(pa) - lum(pb)) * 0.8);
	vec3 pav_raw = mix(pa, pb, pick);
	float pav_h = smoothstep(0.10, 0.42, lum(pav_raw));
	vec3 paving = tone(pav_raw, 0.35, vec3(1.22, 1.15, 1.02)) * mix(0.90, 1.12, nz(p * 0.06 + 0.2)) * mix(0.95, 1.05, nf);

	vec3 scorch = vec3(0.42, 0.41, 0.44);
	vec3 under = mix(earth, earth * scorch, basalt_factor * 0.75);
	paving = mix(paving, paving * vec3(0.62, 0.60, 0.62), basalt_factor * 0.8);
	vec3 gap = mix(under * 0.72, grass_col * 0.78, (1.0 - basalt_factor) * (1.0 - alt_t) * smoothstep(0.35, 0.75, n1));
	paving = mix(gap, paving, smoothstep(0.15, 0.55, pav_h + 0.25 - n1 * 0.3));

	float worn_mask = smoothstep(0.50, 0.65, s.r) * smoothstep(0.18, 0.30, s.g) * (1.0 - smoothstep(0.62, 0.74, s.g));
	// Đất: đường mòn / bãi đất (s.r) + vành đất nện quanh đá lát (s.g đã làm mềm)
	float ring = smoothstep(0.02, 0.42, s.g);
	float e = clamp(max(s.r, ring * 0.95), 0.0, 1.0);
	float ew = hblend(clamp(e + (nf - 0.5) * 0.35 + (n1 - 0.5) * 0.25, 0.0, 1.0) , 1.0 - lum(grass_raw) * 1.2, 0.22);
	col = mix(col, under, ew);

	float step_wave = fract(wy * 2.45 + (n2 - 0.5) * 0.28);
	float step_tread = smoothstep(0.32, 0.52, step_wave) * (1.0 - smoothstep(0.78, 0.92, step_wave));
	float step_riser = 1.0 - smoothstep(0.0, 0.24, step_wave);
	col = mix(col, mix(under * (1.0 - 0.22 * step_riser), paving * 0.9, step_tread * 0.68), worn_mask);

	float pw = s.g * (1.0 - worn_mask);
	// Đá lát cũ mòn: có mảng mất đá lộ đất cả ở giữa sân
	pw = clamp(pw * 1.12 - 0.12 - smoothstep(0.70, 0.98, nf * 0.40 + n1 * 0.66) * 0.75, 0.0, 1.0);
	float paving_factor = hblend(clamp(pw + (n2 - 0.5) * 0.30 * step(0.02, pw), 0.0, 1.0), pav_h, 0.14);
	col = mix(col, paving, paving_factor);

	float heat = clamp((lava_rock.r - lava_rock.b) * 1.65, 0.0, 1.0);
	float crack = smoothstep(0.28, 0.72, heat) * magma_factor * (1.0 - paving_factor);
	return vec4(col, crack);
}

vec4 ground(vec2 p, float wy, vec3 s) {
	return natural_ground ? ground_natural(p, wy, s) : ground_legacy(p, wy, s);
}

