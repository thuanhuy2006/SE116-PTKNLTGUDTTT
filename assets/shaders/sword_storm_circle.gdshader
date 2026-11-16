shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;

uniform vec4 primary_color : source_color = vec4(0.10, 0.86, 0.98, 1.0);
uniform vec4 core_color : source_color = vec4(0.90, 1.0, 1.0, 1.0);
uniform vec4 backdrop_color : source_color = vec4(0.02, 0.14, 0.24, 0.72);
uniform float spin_speed = 1.15;
uniform float fade_alpha = 1.0;
uniform float intensity = 1.15;

float hash11(float p) {
	p = fract(p * 0.1031);
	p *= p + 33.33;
	p *= p + p;
	return fract(p);
}

// Vẽ nét cổ ngữ uốn lượn trong từng ô trên vành ngoài
float ancient_rune_glyph(vec2 uv_cell, float seed) {
	float h1 = hash11(seed * 17.3 + 1.1);
	float h2 = hash11(seed * 31.7 + 4.7);
	float h3 = hash11(seed * 53.1 + 9.3);

	float sgn1 = (h1 > 0.5) ? 1.0 : -1.0;
	float sgn2 = (h2 > 0.5) ? 1.0 : -1.0;

	// Thân chữ uốn cong kiểu triện cổ
	float wave = 0.34 * sin(uv_cell.x * 3.14159 * (0.9 + 0.4 * h1) + h2 * 6.28);
	float d_spine = abs(uv_cell.y - wave);
	float mask_x = smoothstep(0.84, 0.72, abs(uv_cell.x));
	float stroke1 = smoothstep(0.15, 0.055, d_spine) * mask_x;

	// Vòng xoắn đầu nét
	vec2 curl_c = vec2(sgn1 * 0.36, sgn2 * 0.16);
	float d_curl = abs(length(uv_cell - curl_c) - (0.24 + 0.08 * h3));
	float curl_cut = step(-0.25, (uv_cell.x - curl_c.x) * sgn1 + (uv_cell.y - curl_c.y) * sgn2);
	float stroke2 = smoothstep(0.13, 0.045, d_curl) * curl_cut;

	// Nét chéo / móc cổ ngữ
	float diag = abs((uv_cell.x - 0.12 * sgn2) * 0.72 + uv_cell.y * sgn1 * 0.85);
	float mask_diag = smoothstep(0.68, 0.52, length(uv_cell));
	float stroke3 = smoothstep(0.13, 0.045, diag) * mask_diag * step(0.35, h2);

	// Chấm ngọc cổ tự
	vec2 dot_c = vec2(-sgn1 * 0.45, -sgn2 * 0.34);
	float stroke4 = smoothstep(0.16, 0.06, length(uv_cell - dot_c)) * step(0.40, h3);

	return clamp(max(max(stroke1, stroke2), max(stroke3, stroke4)), 0.0, 1.0);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float ang = atan(p.y, p.x);

	if (r > 1.0) {
		discard;
	}

	float ang_outer = ang + TIME * spin_speed * 0.55;
	float ang_inner = ang - TIME * spin_speed * 0.42;

	// 1. Nền vành cổ ngữ tối tương phản để chữ sáng nổi bật trên mọi nền đất
	float band_mask = smoothstep(0.715, 0.735, r) * smoothstep(0.945, 0.925, r);
	float inner_disc_bg = smoothstep(0.72, 0.25, r) * 0.24;

	// 2. Hai viền vòng ngoài sắc nét
	float rim_outer_1 = smoothstep(0.018, 0.004, abs(r - 0.945));
	float rim_outer_2 = smoothstep(0.014, 0.004, abs(r - 0.918));
	float rim_inner_band = smoothstep(0.018, 0.004, abs(r - 0.728));

	// 3. Vành cổ ngữ 20 ô xoay liên tục
	float cell_count = 20.0;
	float sector = mod(ang_outer, TAU) / TAU * cell_count;
	float cell_id = floor(sector);
	vec2 rune_uv = vec2(fract(sector) * 2.0 - 1.0, (r - 0.823) / 0.085);
	float rune = 0.0;
	if (abs(rune_uv.y) < 1.0) {
		rune = ancient_rune_glyph(rune_uv, cell_id);
	}

	// 4. Viền cánh sen 8 cánh (lotus crown) nằm ngay dưới vành cổ ngữ
	float petal_wave = 0.585 + 0.072 * pow(abs(cos(ang_inner * 4.0)), 0.65);
	float lotus_outer = smoothstep(0.018, 0.004, abs(r - petal_wave));
	float lotus_inner = smoothstep(0.014, 0.004, abs(r - (petal_wave - 0.042)));
	// Đỉnh nhọn hoa văn ở 8 hướng
	float finial_ang = abs(sin(ang_inner * 4.0));
	float finial = smoothstep(0.06, 0.015, finial_ang) * smoothstep(0.63, 0.66, r) * smoothstep(0.725, 0.68, r);

	// 5. Các vòng đồng tâm bên trong + sao 6 cánh huyền bí
	float ring_mid = smoothstep(0.014, 0.004, abs(r - 0.51));
	float ring_core = smoothstep(0.014, 0.004, abs(r - 0.34));
	float ring_center = smoothstep(0.012, 0.004, abs(r - 0.16));

	// Sao 6 cánh đan xen
	float hex_1 = 0.35 + 0.13 * abs(cos(ang_inner * 3.0));
	float hex_2 = 0.35 + 0.13 * abs(sin(ang_inner * 3.0));
	float star_1 = smoothstep(0.015, 0.004, abs(r - hex_1));
	float star_2 = smoothstep(0.015, 0.004, abs(r - hex_2));

	// 6. 6 hạt sáng tinh linh (celestial orbs) quay trên vòng giữa
	float orb_glow = 0.0;
	float orb_core = 0.0;
	for (int k = 0; k < 6; k++) {
		float oa = float(k) * (TAU / 6.0) - TIME * spin_speed * 0.42;
		vec2 op = vec2(cos(oa), sin(oa)) * 0.46;
		float d = length(p - op);
		orb_glow += exp(-d * d * 55.0) * 0.72;
		orb_core += smoothstep(0.048, 0.014, d);
	}

	// Quầng sáng trung tâm
	float center_halo = exp(-r * r * 18.0) * 0.55;
	float outer_halo = exp(-pow((r - 0.83) / 0.14, 2.0)) * 0.32;
	float edge_fade = smoothstep(1.0, 0.94, r);

	float line_energy = rim_outer_1 * 1.2 + rim_outer_2 * 0.95 + rim_inner_band * 1.15
		+ rune * 1.35 + lotus_outer * 1.15 + lotus_inner * 0.85 + finial * 1.1
		+ ring_mid * 0.95 + ring_core * 0.85 + ring_center * 0.9
		+ star_1 * 0.85 + star_2 * 0.85 + orb_core * 1.5;

	float glow_energy = orb_glow + center_halo + outer_halo;
	float pulse = 0.90 + 0.10 * sin(TIME * 6.0 - r * 5.0);

	float bg_alpha = clamp((band_mask * 0.74 + inner_disc_bg) * edge_fade, 0.0, 0.85);
	float fg_alpha = clamp((line_energy + glow_energy * 0.75) * edge_fade, 0.0, 1.0);
	float total_alpha = clamp(max(bg_alpha, fg_alpha) * fade_alpha, 0.0, 1.0);

	vec3 fg_col = mix(primary_color.rgb, core_color.rgb, clamp(rune * 0.88 + orb_core + rim_outer_1 * 0.65 + lotus_outer * 0.55, 0.0, 1.0));
	fg_col *= (1.28 * intensity * pulse);

	vec3 final_col = mix(backdrop_color.rgb, fg_col, clamp(fg_alpha / max(total_alpha, 0.001), 0.0, 1.0));
	ALBEDO = final_col;
	ALPHA = total_alpha;
}
