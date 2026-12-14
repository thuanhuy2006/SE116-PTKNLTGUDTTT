// Địa hình sa mạc liền khối DesertRegionV3 – BẢN NHẸ cho điện thoại (ForestTerrain.lite_swap),
// dùng chung cho bản thường (desert_terrain_lite.gdshader) và bản mờ khi che Foxy
// (desert_terrain_fade_lite.gdshader – định nghĩa TERRAIN_FADE).
// Cùng tên tham số với desert_terrain_mesh.gdshader nên đổi shader vẫn giữ mọi thông số.
// Khác bản đầy đủ:
//   - loang sáng tối / ấm mát và nhiễu mép lớp (n1, n2, n3, viền vách) tính ở ĐỈNH (lưới 0,5 m)
//   - mặt đất chỉ đọc dirt_tex / paving_tex khi splat tương ứng > 0,02
//   - vách: 1 lần đọc rock_tex theo mặt chiếu chính thay vì 3; viền cát mép trên chỉ tô khi lip > 0,01
//   - bỏ phản xạ bóng (SPECULAR = 0,0)

uniform sampler2D sand_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D dirt_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D paving_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D rock_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D mask_noise : filter_linear, repeat_enable;

uniform float sand_scale = 0.22;
uniform vec4 sand_tint : source_color = vec4(1.02, 0.96, 0.86, 1.0);
uniform float sand_dark = 0.86;
uniform float sand_light = 1.08;
uniform float region_scale = 0.022;
uniform vec4 sand_warm : source_color = vec4(1.05, 0.99, 0.88, 1.0);
uniform vec4 sand_cool : source_color = vec4(0.94, 0.94, 0.98, 1.0);
uniform vec4 wet_sand_tint : source_color = vec4(0.68, 0.56, 0.40, 1.0);

uniform float dirt_scale = 0.28;
uniform vec4 dirt_tint : source_color = vec4(0.98, 0.84, 0.68, 1.0);

uniform float paving_scale = 0.24;
uniform vec4 paving_tint : source_color = vec4(1.0, 0.94, 0.82, 1.0);

uniform vec2 rock_scale = vec2(0.22, 0.28);
uniform vec4 cliff_tint : source_color = vec4(1.16, 0.88, 0.62, 1.0);

uniform float dirt_strength = 1.0;
uniform float paving_strength = 1.0;
uniform float wet_strength = 0.85;

uniform float edge_breakup = 0.85;
uniform float edge_softness = 0.12;
uniform float sand_lip = 0.12;

#ifdef TERRAIN_FADE
global uniform vec3 xray_player_pos;
uniform float fade_alpha : hint_range(0.0, 1.0) = 1.0;
uniform bool clip_above_player = false;
#endif

varying vec3 wpos;
varying vec3 splat;
varying float top_edge;
varying vec3 sand_mul;   // nhuộm cát theo vùng
varying vec4 vnoise;     // n1, n2, n3, lip_n

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	splat = COLOR.rgb;
	top_edge = UV2.x;
	vec2 p = wpos.xz;
	float r1 = textureLod(mask_noise, p * region_scale + vec2(0.17, 0.43), 0.0).r;
	float r2 = textureLod(mask_noise, p * region_scale * 0.7 + vec2(0.71, 0.29), 0.0).r;
	sand_mul = sand_tint.rgb * mix(sand_dark, sand_light, smoothstep(0.25, 0.75, r1))
		* mix(sand_cool.rgb, sand_warm.rgb, smoothstep(0.3, 0.7, r2));
	vnoise = vec4(
		textureLod(mask_noise, p * 0.08, 0.0).r,
		textureLod(mask_noise, p * 0.11 + vec2(0.31, 0.77), 0.0).r,
		textureLod(mask_noise, p * 0.09 + vec2(0.63, 0.21), 0.0).r,
		textureLod(mask_noise, p * 0.35 + wpos.y * 0.1, 0.0).r
	);
}

float layer(float v, float n) {
	return smoothstep(0.5 - edge_softness, 0.5 + edge_softness, v + (n - 0.5) * edge_breakup);
}

vec3 ground(vec2 p, vec3 s) {
	vec3 sand_raw = texture(sand_tex, p * sand_scale).rgb;
	vec3 sand = sand_raw * sand_mul;
	vec3 col = sand;

	if (s.b > 0.02) {
		vec3 wet_sand = sand_raw * wet_sand_tint.rgb;
		float wet_factor = clamp(layer(s.b * wet_strength, vnoise.z), 0.0, 1.0);
		col = mix(col, wet_sand, wet_factor);
	}
	if (s.r > 0.02) {
		vec3 dirt = texture(dirt_tex, p * dirt_scale).rgb * dirt_tint.rgb;
		float sl = dot(sand, vec3(0.333));
		float dirt_factor = clamp(layer(s.r * dirt_strength, mix(vnoise.x, sl * 2.0, 0.25)), 0.0, 1.0);
		col = mix(col, dirt, dirt_factor);
	}
	if (s.g > 0.02) {
		vec3 paving = texture(paving_tex, p * paving_scale).rgb * paving_tint.rgb;
		float paving_factor = clamp(layer(s.g * paving_strength, vnoise.y), 0.0, 1.0);
		col = mix(col, paving, paving_factor);
	}
	return col;
}

void fragment() {
	vec3 fn = normalize(cross(dFdy(wpos), dFdx(wpos)));
	if (dot(fn, CAMERA_POSITION_WORLD - wpos) < 0.0) {
		fn = -fn;
	}
	vec3 col;
	if (fn.y > 0.6) {
		col = ground(wpos.xz, splat);
	} else {
		vec2 uv = abs(fn.x) >= abs(fn.z) ? wpos.zy : wpos.xy;
		vec3 rock = texture(rock_tex, uv * rock_scale).rgb * cliff_tint.rgb;
		rock *= (1.0 + 0.05 * sin(wpos.y * 2.8));
		float edge = 1.0 - sand_lip * (0.6 + vnoise.w * 1.2);
		float lip = smoothstep(edge, edge + 0.04, top_edge);
		col = rock;
		if (lip > 0.01) {
			vec3 sand_lip_col = texture(sand_tex, wpos.xz * sand_scale).rgb * sand_mul * 0.95;
			col = mix(rock, sand_lip_col, lip);
		}
	}
	ALBEDO = col;
	NORMAL = normalize((VIEW_MATRIX * vec4(fn, 0.0)).xyz);
	ROUGHNESS = mix(0.88, 0.72, clamp(splat.b * 0.6, 0.0, 1.0));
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
