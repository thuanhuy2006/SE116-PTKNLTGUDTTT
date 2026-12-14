// Địa hình rừng / đầm lầy – BẢN NHẸ cho điện thoại (ForestTerrain.lite_swap), dùng chung cho bản thường
// (forest_terrain_lite.gdshader) và bản mờ khi che Foxy (forest_terrain_fade_lite.gdshader – định nghĩa TERRAIN_FADE).
// Cùng tên tham số với forest_terrain_mesh.gdshader nên đổi shader vẫn giữ mọi thông số.
// Khác bản đầy đủ: mặt ngang đọc ảnh 4 lần / điểm (bản đầy đủ 9), vách 3–4 (bản đầy đủ 4–13):
//   - loang sáng tối / ấm mát theo vùng (nhiễu cỡ ~40 m) và nhiễu mép rêu tính ở ĐỈNH (lưới 0,5 m)
//   - mép đất lộ và mép lá khô dùng chung một lần đọc nhiễu (lá đảo chiều)
//   - viền cỏ mép trên vách chỉ lấy ảnh cỏ, không trộn lại cả 4 lớp
//   - bỏ phần phản xạ bóng (SPECULAR 0,2 ở ROUGHNESS 0,9 gần như không thấy)

uniform sampler2D grass_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D dirt_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D leaves_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D rock_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D mask_noise : filter_linear, repeat_enable;

uniform float grass_scale = 0.25;
uniform vec4 grass_tint : source_color = vec4(0.84, 0.86, 0.66, 1.0);
uniform float grass_dark = 0.78;
uniform float grass_light = 1.08;
uniform float region_scale = 0.025;
uniform vec4 grass_warm : source_color = vec4(1.06, 1.0, 0.82, 1.0);
uniform vec4 grass_cool : source_color = vec4(0.9, 1.0, 0.95, 1.0);
uniform vec4 moss_tint : source_color = vec4(0.62, 0.66, 0.4, 1.0);
uniform float dirt_scale = 0.25;
uniform vec4 dirt_tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float leaves_scale = 0.3;
uniform vec2 rock_scale = vec2(0.22, 0.3);
uniform float dirt_strength = 1.0;
uniform float leaves_strength = 1.0;
uniform float moss_strength = 0.65;
uniform float edge_breakup = 0.9;
uniform float edge_softness = 0.1;
uniform float grass_lip = 0.12;

#ifdef TERRAIN_FADE
uniform float fade_alpha : hint_range(0.0, 1.0) = 1.0;
uniform bool clip_above_player = true;
#endif

varying vec3 wpos;
varying vec3 splat;
varying float top_edge;
varying vec3 grass_mul;   // nhuộm cỏ theo vùng
varying vec2 vnoise;      // x: nhiễu mép rêu, y: nhiễu viền cỏ mép vách

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	splat = COLOR.rgb;
	top_edge = UV2.x;
	float r1 = textureLod(mask_noise, wpos.xz * region_scale + vec2(0.17, 0.43), 0.0).r;
	float r2 = textureLod(mask_noise, wpos.xz * region_scale * 0.7 + vec2(0.71, 0.29), 0.0).r;
	grass_mul = grass_tint.rgb * mix(grass_dark, grass_light, smoothstep(0.25, 0.75, r1))
		* mix(grass_cool.rgb, grass_warm.rgb, smoothstep(0.3, 0.7, r2));
	vnoise.x = textureLod(mask_noise, wpos.xz * 0.09 + vec2(0.63, 0.21), 0.0).r;
	vnoise.y = textureLod(mask_noise, wpos.xz * 0.35 + wpos.y * 0.1, 0.0).r;
}

float layer(float v, float n) {
	return smoothstep(0.5 - edge_softness, 0.5 + edge_softness, v + (n - 0.5) * edge_breakup);
}

vec3 ground(vec2 p, vec3 s) {
	vec3 raw = texture(grass_tex, p * grass_scale).rgb;
	vec3 dirt = texture(dirt_tex, p * dirt_scale).rgb * dirt_tint.rgb;
	vec4 leaves = texture(leaves_tex, p * leaves_scale);
	float n1 = texture(mask_noise, p * 0.08).r;
	vec3 col = raw * grass_mul;
	float gl = dot(col, vec3(0.333));
	col = mix(col, raw * moss_tint.rgb * 0.97, layer(s.b * moss_strength, vnoise.x) * 0.85);
	col = mix(col, dirt, layer(s.r * dirt_strength, mix(n1, gl * 2.0, 0.3)));
	col = mix(col, leaves.rgb, layer(s.g * leaves_strength, 1.0 - n1) * leaves.a);
	return col;
}

void fragment() {
	// Pháp tuyến mặt (thế giới), quay về phía camera
	vec3 fn = normalize(cross(dFdy(wpos), dFdx(wpos)));
	if (dot(fn, CAMERA_POSITION_WORLD - wpos) < 0.0) {
		fn = -fn;
	}
	vec3 col;
	if (fn.y > 0.6) {
		col = ground(wpos.xz, splat);
	} else {
		vec3 bw = pow(abs(fn), vec3(4.0));
		bw /= (bw.x + bw.y + bw.z);
		col = texture(rock_tex, wpos.zy * rock_scale).rgb * bw.x
			+ texture(rock_tex, wpos.xy * rock_scale).rgb * bw.z
			+ texture(rock_tex, wpos.xz * rock_scale.x).rgb * bw.y;
		float edge = 1.0 - grass_lip * (0.6 + vnoise.y * 1.2);
		col = mix(col, texture(grass_tex, wpos.xz * grass_scale).rgb * grass_mul * 0.85, smoothstep(edge, edge + 0.04, top_edge));
	}
	ALBEDO = col;
	NORMAL = normalize((VIEW_MATRIX * vec4(fn, 0.0)).xyz);
	ROUGHNESS = 0.9;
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
