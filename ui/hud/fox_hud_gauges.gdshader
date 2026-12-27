shader_type canvas_item;

// Shader lớp đổ màu phía sau khung HUD cáo ngang 8 tinh thể (GL Compatibility).
// Kênh mask_tex (957x403): R = rãnh HP, G = huy hiệu chân cáo (nộ), B = 8 tinh thể năng lượng.

uniform sampler2D mask_tex : source_color, filter_linear;
uniform sampler2D ult_potion_tex : source_color, filter_linear;

// Thanh HP ngang
uniform float hp_ratio : hint_range(0.0, 1.0) = 1.0;
uniform float hp_damage_ratio : hint_range(0.0, 1.0) = 1.0;
uniform float hp_damage_alpha : hint_range(0.0, 1.0) = 1.0;
uniform float hp_heal_flash : hint_range(0.0, 1.0) = 0.0;
uniform vec4 hp_fill_color : source_color = vec4(0.88, 0.14, 0.20, 1.0);
uniform vec4 hp_damage_color : source_color = vec4(0.45, 0.09, 0.13, 1.0);
uniform vec4 hp_bg_color : source_color = vec4(0.11, 0.05, 0.06, 0.92);

// Huy hiệu nộ chân cáo
uniform float ult_ratio : hint_range(0.0, 1.0) = 0.0;
uniform float ult_glow_enabled : hint_range(0.0, 1.0) = 1.0;
uniform vec4 ult_bg_color : source_color = vec4(0.09, 0.11, 0.13, 0.90);

// 8 tinh thể năng lượng vũ khí (hiển thị tỷ lệ 0..8 tinh thể cho toàn bộ thanh năng lượng)
uniform float weapon_crystals : hint_range(0.0, 8.0) = 8.0;
uniform float crystal_glow_enabled : hint_range(0.0, 1.0) = 1.0;
uniform vec4 crystal_color : source_color = vec4(0.22, 0.72, 1.0, 1.0);
uniform vec4 crystal_empty_color : source_color = vec4(0.13, 0.18, 0.24, 0.88);
// Cho phép xem trước từng tinh thể độc lập khi giá trị >= 0
uniform float override_c0 = -1.0;
uniform float override_c1 = -1.0;
uniform float override_c2 = -1.0;
uniform float override_c3 = -1.0;
uniform float override_c4 = -1.0;
uniform float override_c5 = -1.0;
uniform float override_c6 = -1.0;
uniform float override_c7 = -1.0;

// Tọa độ UV chuẩn hóa từ frame_player_fox_8c.webp (957x403)
const vec4 HP_RECT = vec4(0.3459, 0.5285, 0.5496, 0.1365);
const vec2 PAW_CENTER = vec2(0.1087, 0.7407);
const vec2 PAW_RAD = vec2(0.0630, 0.1495);
const float CRYST_Y0 = 0.3375;
const float CRYST_Y1 = 0.4814;
const float CRYST_HALF_W = 0.0188;

float crystal_fill_for(int idx) {
	float ov = -1.0;
	if (idx == 0) ov = override_c0;
	else if (idx == 1) ov = override_c1;
	else if (idx == 2) ov = override_c2;
	else if (idx == 3) ov = override_c3;
	else if (idx == 4) ov = override_c4;
	else if (idx == 5) ov = override_c5;
	else if (idx == 6) ov = override_c6;
	else if (idx == 7) ov = override_c7;
	if (ov >= 0.0) {
		return clamp(ov, 0.0, 1.0);
	}
	return clamp(weapon_crystals - float(idx), 0.0, 1.0);
}

void fragment() {
	vec4 m = texture(mask_tex, UV);
	vec4 out_col = vec4(0.0);

	// 1. Rãnh HP ngang (kênh R)
	if (m.r > 0.1) {
		float lx = clamp((UV.x - HP_RECT.x) / HP_RECT.z, 0.0, 1.0);
		float ly = clamp((UV.y - HP_RECT.y) / HP_RECT.w, 0.0, 1.0);

		vec3 col = hp_bg_color.rgb;
		float alpha = hp_bg_color.a;

		// Gợn sóng nhẹ ở mép dẫn đầu thanh máu
		float wave = sin(ly * 9.0 + TIME * 2.6) * 0.004;
		float eff_hp = clamp(hp_ratio + wave * step(0.02, hp_ratio) * step(hp_ratio, 0.98), 0.0, 1.0);

		// Vệt mất máu dạng ống trụ tối phía sau mức HP hiện tại
		if (lx <= hp_damage_ratio) {
			float cyl_d = 1.0 - pow(abs(ly - 0.5) * 2.0, 2.0) * 0.42;
			vec3 dmg_col = hp_damage_color.rgb * cyl_d;
			col = mix(col, dmg_col, hp_damage_alpha);
			alpha = max(alpha, hp_damage_alpha);
		}

		// Phần máu hiện tại có bo khối trụ, ánh sáng bóng trên-trái và nháy xanh khi hồi
		if (lx <= eff_hp) {
			float dist_mid = abs(ly - 0.46) * 2.0;
			float bevel = mix(1.06, 0.42, clamp(dist_mid * dist_mid, 0.0, 1.0));
			float liquid_band = sin(lx * 14.0 - TIME * 1.4 + ly * 3.0) * 0.06 + 0.96;
			vec3 body = hp_fill_color.rgb * bevel * liquid_band;
			float spec = exp(-pow((ly - 0.24) / 0.13, 2.0)) * 0.36 * (1.0 - lx * 0.25);
			body += vec3(1.0, 0.72, 0.72) * spec;
			float edge_dist = abs(lx - eff_hp);
			float meniscus = smoothstep(0.022, 0.0, edge_dist) * step(0.02, hp_ratio) * step(hp_ratio, 0.99);
			body += vec3(1.0, 0.85, 0.82) * meniscus * 0.55;
			if (hp_ratio <= 0.25) {
				float pulse = 0.5 + 0.5 * sin(TIME * 6.0);
				body = mix(body, vec3(1.0, 0.35, 0.35), pulse * 0.25);
			}
			body = mix(body, vec3(0.42, 1.0, 0.52), hp_heal_flash * 0.55);
			col = body;
			alpha = 1.0;
		}

		out_col = vec4(col, alpha * m.r);
	}

	// 2. Huy hiệu nộ chân cáo (kênh G)
	if (m.g > 0.1) {
		vec2 puv = (UV - (PAW_CENTER - PAW_RAD)) / (PAW_RAD * 2.0);
		float fill_from_bot = 1.0 - clamp(puv.y, 0.0, 1.0);
		vec3 col = ult_bg_color.rgb;
		float alpha = ult_bg_color.a;

		float wave = sin(puv.x * 10.0 + TIME * 2.4) * 0.012 * step(0.03, ult_ratio) * step(ult_ratio, 0.97);
		float eff_ult = clamp(ult_ratio + wave, 0.0, 1.0);

		if (fill_from_bot <= eff_ult) {
			// Lấy mẫu UV tròn cố định để đốm sáng bokeh không trượt theo mực nước
			vec3 pot = texture(ult_potion_tex, clamp(puv, 0.0, 1.0)).rgb;
			float radial = length((puv - vec2(0.5)) * 2.0);
			float edge_shade = mix(1.08, 0.72, clamp(radial * radial, 0.0, 1.0));
			col = pot * edge_shade;
			float surf = smoothstep(0.045, 0.0, abs(fill_from_bot - eff_ult)) * step(0.02, ult_ratio) * step(ult_ratio, 0.97);
			col += vec3(1.0, 0.94, 0.68) * surf * 0.65;
			if (ult_ratio >= 0.999 && ult_glow_enabled > 0.5) {
				float pulse = 0.5 + 0.5 * sin(TIME * 3.2);
				float rim = smoothstep(0.55, 0.98, radial);
				col = mix(col, vec3(1.0, 0.88, 0.38), 0.22 + pulse * 0.10);
				col += vec3(1.0, 0.95, 0.65) * rim * (0.28 + pulse * 0.12);
			}
			alpha = 1.0;
		}
		out_col = vec4(col, alpha * m.g);
	}

	// 3. Tám tinh thể năng lượng (kênh B, mỗi viên 1/8 thanh)
	if (m.b > 0.1) {
		int c_idx = 0;
		float cx = 0.4843;
		if (UV.x < 0.5091) { c_idx = 0; cx = 0.4843; }
		else if (UV.x < 0.5589) { c_idx = 1; cx = 0.5340; }
		else if (UV.x < 0.6087) { c_idx = 2; cx = 0.5838; }
		else if (UV.x < 0.6585) { c_idx = 3; cx = 0.6336; }
		else if (UV.x < 0.7084) { c_idx = 4; cx = 0.6835; }
		else if (UV.x < 0.7582) { c_idx = 5; cx = 0.7333; }
		else if (UV.x < 0.8081) { c_idx = 6; cx = 0.7830; }
		else { c_idx = 7; cx = 0.8331; }

		float c_fill = crystal_fill_for(c_idx);
		float lx = clamp((UV.x - (cx - CRYST_HALF_W)) / (CRYST_HALF_W * 2.0), 0.0, 1.0);
		float ly_bot = clamp((CRYST_Y1 - UV.y) / (CRYST_Y1 - CRYST_Y0), 0.0, 1.0);

		float empty_facet = 0.88 + 0.24 * (1.0 - abs(lx - 0.38));
		vec3 col = crystal_empty_color.rgb * empty_facet;
		float alpha = crystal_empty_color.a;

		if (c_fill > 0.001 && ly_bot <= c_fill) {
			// Mặt cắt pha lê nghiêng theo góc khung (~16 độ) thay cho texture ngang cũ bị bẹt và bạc màu
			float sx = clamp(lx - (ly_bot - 0.5) * 0.28, 0.0, 1.0);
			vec3 deep_c = crystal_color.rgb * 0.36;
			vec3 mid_c = crystal_color.rgb * 0.96;
			vec3 hi_c = mix(crystal_color.rgb, vec3(1.0), 0.52);

			vec3 filled;
			if (sx < 0.36) {
				filled = mix(mid_c, hi_c, 0.35 + (sx / 0.36) * 0.55);
			} else if (sx < 0.66) {
				float table_t = (sx - 0.36) / 0.30;
				float band = exp(-pow((ly_bot - (0.38 + table_t * 0.34)) / 0.16, 2.0)) * 0.32;
				filled = mix(hi_c * 0.90, mid_c, table_t * 0.85) + mix(crystal_color.rgb, vec3(1.0), 0.65) * band;
			} else {
				filled = mix(mid_c * 0.85, deep_c, (sx - 0.66) / 0.34);
			}

			filled *= mix(0.84, 1.08, ly_bot);
			float ridge = exp(-pow((sx - 0.36) / 0.09, 2.0)) * 0.28;
			filled += mix(crystal_color.rgb, vec3(1.0), 0.72) * ridge;

			if (c_fill < 0.999) {
				float line = smoothstep(0.08, 0.0, abs(ly_bot - c_fill));
				filled += mix(crystal_color.rgb, vec3(1.0), 0.82) * line * 0.65;
			} else if (crystal_glow_enabled > 0.5) {
				// Chỉ phát sáng nhẹ khi tinh thể đầy hoàn toàn, giữ sắc nét mặt cắt và độ bão hòa màu
				float pulse = 0.5 + 0.5 * sin(TIME * 3.4 + float(c_idx) * 0.9);
				filled *= 1.10 + pulse * 0.07;
				float rim_hi = exp(-pow((sx - 0.26) / 0.10, 2.0)) * 0.16;
				filled += mix(crystal_color.rgb, vec3(1.0), 0.68) * rim_hi;
			}
			col = filled;
			alpha = 1.0;
		}
		out_col = vec4(col, alpha * m.b);
	}

	COLOR = out_col;
}
