// Địa hình Núi – BẢN NHẸ cho điện thoại (ForestTerrain.lite_swap), dùng chung cho bản thường
// (mountain_terrain_lite.gdshader) và bản mờ khi che Foxy (mountain_terrain_fade_lite.gdshader – định nghĩa TERRAIN_FADE).
// Cùng tên tham số với mountain_terrain_mesh.gdshader nên đổi shader vẫn giữ mọi thông số.
// Đo REDMI 12/2026 (mức Vừa, điểm xuất phát map Núi): bản đầy đủ đọc ảnh ~20 lần / điểm (vách ~30), riêng mặt đất
// chiếm ~17 ms / khung. Khác bản đầy đủ:
//   - mọi nhiễu (loang vùng, mép lớp, chọn hướng vân đá lát) tính ở ĐỈNH (lưới 0,5 m), nhuộm cỏ theo vùng cũng vậy
//   - cỏ / đất / đá lát mỗi thứ đọc 1 lần (bản đầy đủ trộn 2 cỡ / 2 hướng vân), bỏ ảnh sỏi
//   - đá đỉnh cao, bazan, đá dung nham, đá lát chỉ đọc khi chỗ đó có lớp ấy (rẽ nhánh theo vùng – cả khối điểm ảnh đi cùng nhánh)
//   - vách: 1 lần đọc theo mặt chiếu chính thay vì 3; viền cỏ mép trên chỉ tô khi có viền
//   - bỏ phản xạ bóng (SPECULAR)
// Sửa cách tô ở mountain_terrain_ground.gdshaderinc thì sửa theo ở đây (so bằng PerfBench `terrainlite=0|1 snap=<png>`).

uniform sampler2D grass_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D base_rock_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D trail_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D paving_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D basalt_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D lava_rock_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D cliff_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D mask_noise : filter_linear, repeat_enable;
// Không dùng ở bản nhẹ – khai để đổi shader không mất tham số
uniform sampler2D gravel_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform bool natural_ground = false;

uniform float grass_scale = 0.22;
uniform vec4 grass_tint : source_color = vec4(1.06, 1.12, 0.90, 1.0);
uniform float grass_dark = 0.88;
uniform float grass_light = 1.10;
uniform float region_scale = 0.022;
uniform vec4 grass_warm : source_color = vec4(1.04, 1.02, 0.94, 1.0);
uniform vec4 grass_cool : source_color = vec4(0.92, 0.98, 0.96, 1.0);
uniform float base_scale = 0.20;
uniform vec4 rock_tint : source_color = vec4(0.96, 0.95, 0.92, 1.0);
uniform float alpine_rock_start = 26.0;
uniform float alpine_rock_end = 36.0;
uniform float trail_scale = 0.24;
uniform vec4 trail_tint : source_color = vec4(1.08, 0.98, 0.90, 1.0);
uniform float paving_scale = 0.24;
uniform vec4 paving_tint : source_color = vec4(0.98, 0.99, 1.02, 1.0);
uniform float basalt_scale = 0.22;
uniform vec4 basalt_tint : source_color = vec4(0.88, 0.90, 0.94, 1.0);
uniform float lava_rock_scale = 0.20;
uniform float lava_rock_emission = 0.65;
uniform vec2 cliff_scale = vec2(0.18, 0.22);
uniform vec4 cliff_tint : source_color = vec4(0.98, 0.96, 0.92, 1.0);
uniform float trail_strength = 1.0;
uniform float paving_strength = 1.0;
uniform float basalt_strength = 1.0;
uniform float edge_breakup = 0.85;
uniform float edge_softness = 0.12;
uniform float rock_lip = 0.12;

#ifdef TERRAIN_FADE
global uniform vec3 xray_player_pos;
uniform float fade_alpha : hint_range(0.0, 1.0) = 1.0;
uniform bool clip_above_player = false;
#endif

varying vec3 wpos;
varying vec3 splat;
varying float top_edge;
varying vec3 gmul;    // nhuộm cỏ theo vùng
varying vec4 vn_a;    // r1, n1, n2, n3
varying vec4 vn_b;    // nf, chọn đá lát (độ sáng mảng), nhiễu viền vách, sáng tối mảng đá lát

float nzv(vec2 p) { return smoothstep(0.22, 0.78, textureLod(mask_noise, p, 0.0).r); }

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	splat = COLOR.rgb;
	top_edge = UV2.x;
	vec2 p = wpos.xz;
	float r1;
	float r2;
	if (natural_ground) {
		r1 = nzv(p * region_scale + vec2(0.17, 0.43));
		r2 = nzv(p * region_scale * 0.7 + vec2(0.71, 0.29));
		gmul = vec3(0.80, 0.86, 0.74) * mix(vec3(0.78, 0.92, 0.90), vec3(1.16, 1.06, 0.82), r2) * mix(0.82, 1.12, r1);
		vn_a = vec4(r1, nzv(p * 0.08), nzv(p * 0.11 + vec2(0.31, 0.77)), textureLod(mask_noise, p * 0.09 + vec2(0.63, 0.21), 0.0).r);
	} else {
		r1 = textureLod(mask_noise, p * region_scale + vec2(0.17, 0.43), 0.0).r;
		r2 = textureLod(mask_noise, p * region_scale * 0.7 + vec2(0.71, 0.29), 0.0).r;
		gmul = grass_tint.rgb * mix(grass_dark, grass_light, smoothstep(0.25, 0.75, r1)) * mix(grass_cool.rgb, grass_warm.rgb, smoothstep(0.3, 0.7, r2));
		r1 = smoothstep(0.25, 0.75, r1);
		vn_a = vec4(r1, textureLod(mask_noise, p * 0.08, 0.0).r, textureLod(mask_noise, p * 0.11 + vec2(0.31, 0.77), 0.0).r,
			textureLod(mask_noise, p * 0.09 + vec2(0.63, 0.21), 0.0).r);
	}
	vn_b = vec4(nzv(p * 0.31 + vec2(0.11, 0.53)), nzv(p * 0.06 + 0.2),
		textureLod(mask_noise, p * 0.35 + wpos.y * 0.1, 0.0).r, 0.0);
}

float layer(float v, float n) {
	return smoothstep(0.5 - edge_softness, 0.5 + edge_softness, v + (n - 0.5) * edge_breakup);
}
float lum(vec3 c) { return dot(c, vec3(0.299, 0.587, 0.114)); }
vec3 tone(vec3 c, float keep, vec3 tint) { return mix(vec3(lum(c)), c, keep) * tint; }
float hblend(float w, float h, float soft) { return smoothstep(0.5 - soft, 0.5 + soft, w * 1.5 - 0.25 + (h - 0.5) * 0.9 * (1.0 - abs(w * 2.0 - 1.0))); }

// rgb màu, a = vết nứt dung nham (phát sáng)
vec4 ground_lite(vec2 p, float wy, vec3 s) {
	float r1 = vn_a.x;
	float n1 = vn_a.y;
	float n2 = vn_a.z;
	float n3 = vn_a.w;
	float nf = vn_b.x;
	vec3 grass_raw = texture(grass_tex, p * grass_scale).rgb;
	vec3 grass_col;
	vec3 under;
	vec3 col;
	float alt_t = smoothstep(alpine_rock_start, alpine_rock_end, wy + (r1 - 0.5) * 3.0);
	float basalt_factor = clamp(layer(clamp(s.b / 0.58, 0.0, 1.0) * basalt_strength, n3), 0.0, 1.0);
	float magma_factor = clamp(layer(smoothstep(0.66, 0.92, s.b), n3), 0.0, 1.0);
	float worn_mask = smoothstep(0.50, 0.65, s.r) * smoothstep(0.18, 0.30, s.g) * (1.0 - smoothstep(0.62, 0.74, s.g));
	float step_wave = fract(wy * 2.45 + (n2 - 0.5) * 0.28);
	float step_tread = smoothstep(0.32, 0.52, step_wave) * (1.0 - smoothstep(0.78, 0.92, step_wave));
	float step_riser = 1.0 - smoothstep(0.0, 0.24, step_wave);
	vec3 dirt_raw = texture(trail_tex, p * trail_scale).rgb;
	if (natural_ground) {
		grass_col = tone(grass_raw, 0.62, vec3(1.0)) * gmul;
		vec3 earth = tone(dirt_raw, 0.40, vec3(1.62, 1.66, 1.42)) * mix(0.86, 1.14, r1);
		col = mix(grass_col, earth, hblend(smoothstep(0.92, 1.10, nf * 0.5 + r1 * 0.62), 1.0 - lum(grass_raw), 0.25) * 0.85);
		under = earth;
	} else {
		grass_col = grass_raw * gmul;
		col = grass_col;
		under = dirt_raw * trail_tint.rgb;
	}
	if (alt_t > 0.001) {
		vec3 rock_col = texture(base_rock_tex, p * base_scale).rgb * rock_tint.rgb * mix(0.84, 1.10, r1);
		col = mix(col, rock_col, alt_t);
	}
	if (basalt_factor > 0.001) {
		vec3 basalt = texture(basalt_tex, p * basalt_scale).rgb * basalt_tint.rgb;
		col = mix(col, basalt * mix(0.86, 1.12, r1), basalt_factor);
		under = mix(under, under * vec3(0.42, 0.41, 0.44), basalt_factor * 0.75);
	}
	float crack = 0.0;
	if (magma_factor > 0.001) {
		vec3 lava_rock = texture(lava_rock_tex, p * lava_rock_scale).rgb * 0.85;
		col = mix(col, lava_rock, magma_factor);
		crack = smoothstep(0.28, 0.72, clamp((lava_rock.r - lava_rock.b) * 1.65, 0.0, 1.0)) * magma_factor;
	}
	// Đất: đường mòn / bãi đất (s.r) + vành đất nện quanh đá lát
	float e = natural_ground ? clamp(max(s.r, smoothstep(0.02, 0.42, s.g) * 0.95), 0.0, 1.0) : s.r * trail_strength;
	float ew = natural_ground ? hblend(clamp(e + (nf - 0.5) * 0.35 + (n1 - 0.5) * 0.25, 0.0, 1.0), 1.0 - lum(grass_raw) * 1.2, 0.22)
		: clamp(layer(e, mix(n1, lum(grass_raw) * 1.8, 0.22)), 0.0, 1.0);
	col = mix(col, under, ew);
	float pw = s.g * (1.0 - worn_mask);
	if (pw > 0.001 || worn_mask > 0.001) {
		vec3 pav_raw = texture(paving_tex, p * paving_scale).rgb;
		vec3 paving;
		float paving_factor;
		if (natural_ground) {
			float pav_h = smoothstep(0.10, 0.42, lum(pav_raw));
			paving = tone(pav_raw, 0.35, vec3(1.22, 1.15, 1.02)) * mix(0.90, 1.12, vn_b.y) * mix(0.95, 1.05, nf);
			paving = mix(paving, paving * vec3(0.62, 0.60, 0.62), basalt_factor * 0.8);
			vec3 gap = mix(under * 0.72, grass_col * 0.78, (1.0 - basalt_factor) * (1.0 - alt_t) * smoothstep(0.35, 0.75, n1));
			paving = mix(gap, paving, smoothstep(0.15, 0.55, pav_h + 0.25 - n1 * 0.3));
			pw = clamp(pw * 1.12 - 0.12 - smoothstep(0.70, 0.98, nf * 0.40 + n1 * 0.66) * 0.75, 0.0, 1.0);
			paving_factor = hblend(clamp(pw + (n2 - 0.5) * 0.30 * step(0.02, pw), 0.0, 1.0), pav_h, 0.14);
		} else {
			paving = pav_raw * paving_tint.rgb;
			float full_pav_in = smoothstep(0.62, 0.78, s.g) * (1.0 - worn_mask) + s.g * (1.0 - smoothstep(0.45, 0.60, s.r));
			paving_factor = clamp(layer(clamp(full_pav_in, 0.0, 1.0) * paving_strength, n2), 0.0, 1.0);
		}
		col = mix(col, mix(under * (1.0 - 0.22 * step_riser), paving * 0.88, step_tread * 0.68), worn_mask);
		col = mix(col, paving, paving_factor);
		crack *= 1.0 - paving_factor;
	}
	return vec4(col, crack);
}

void fragment() {
	vec3 fn = normalize(cross(dFdy(wpos), dFdx(wpos)));
	if (dot(fn, CAMERA_POSITION_WORLD - wpos) < 0.0) {
		fn = -fn;
	}
	vec3 col;
	float crack = 0.0;
	if (fn.y > 0.64) {
		vec4 g = ground_lite(wpos.xz, wpos.y, splat);
		col = g.rgb;
		crack = g.a;
	} else {
		// Mặt chiếu chính: vách quay về X đọc theo zy, quay về Z theo xy
		vec2 uv = abs(fn.x) > abs(fn.z) ? wpos.zy : wpos.xy;
		vec3 rock = texture(cliff_tex, uv * cliff_scale).rgb * cliff_tint.rgb * (1.0 + 0.04 * sin(wpos.y * 2.4));
		float n3 = vn_a.w;
		float basalt_factor = clamp(layer(clamp(splat.b / 0.58, 0.0, 1.0) * basalt_strength, n3), 0.0, 1.0);
		if (basalt_factor > 0.001) {
			vec3 cb = texture(basalt_tex, uv * basalt_scale).rgb * basalt_tint.rgb;
			rock = mix(rock, mix(rock * vec3(0.32, 0.31, 0.34), cb * 0.85, 0.55), basalt_factor);
		}
		float magma_factor = clamp(layer(smoothstep(0.66, 0.92, splat.b), n3), 0.0, 1.0);
		if (magma_factor > 0.001) {
			vec3 cl = texture(lava_rock_tex, uv * lava_rock_scale).rgb * 0.85;
			rock = mix(rock, cl, magma_factor);
			crack = smoothstep(0.28, 0.72, clamp((cl.r - cl.b) * 1.65, 0.0, 1.0)) * magma_factor;
		}
		float edge = 1.0 - rock_lip * (0.6 + vn_b.z * 1.2);
		float lip = smoothstep(edge, edge + 0.04, top_edge);
		col = rock;
		if (lip > 0.001) {
			vec4 g = ground_lite(wpos.xz, wpos.y, splat);
			col = mix(rock, g.rgb * 0.95, lip);
			crack = mix(crack, g.a, lip);
		}
	}
	ALBEDO = col;
	EMISSION = vec3(1.0, 0.36, 0.06) * crack * lava_rock_emission * (0.90 + 0.10 * sin(TIME * 1.8 + wpos.y * 0.25 + vn_a.w * 6.2831));
	NORMAL = normalize((VIEW_MATRIX * vec4(fn, 0.0)).xyz);
	ROUGHNESS = mix(0.86, 0.70, clamp(splat.g * 0.5 + splat.b * 0.3, 0.0, 1.0));
	SPECULAR = 0.0;
#ifdef TERRAIN_FADE
	if (!clip_above_player) {
		ALPHA = fade_alpha;
	} else {
		vec3 cam_to_p = xray_player_pos - CAMERA_POSITION_WORLD;
		vec3 cam_fwd_xz = vec3(cam_to_p.x, 0.0, cam_to_p.z);
		float fwd_len = length(cam_fwd_xz);
		cam_fwd_xz = (fwd_len > 0.001) ? (cam_fwd_xz / fwd_len) : vec3(0.0, 0.0, -1.0);
		vec3 feet_pos = xray_player_pos - vec3(0.0, 1.0, 0.0);
		float horiz_front = dot(xray_player_pos - wpos, cam_fwd_xz);
		float in_front = smoothstep(-0.05, 0.35, horiz_front);
		float not_floor = 1.0 - smoothstep(0.55, 0.75, fn.y) * (1.0 - smoothstep(feet_pos.y + 0.15, feet_pos.y + 0.55, wpos.y));
		ALPHA = mix(1.0, fade_alpha, in_front * not_floor);
	}
#endif
}
