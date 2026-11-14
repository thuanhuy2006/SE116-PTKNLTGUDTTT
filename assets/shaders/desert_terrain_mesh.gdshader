// Địa hình sa mạc liền khối DesertRegionV3 (ForestTerrain architecture)
//   - COLOR.r: đất nứt / đường mòn canyon (dirt_cracked_v3.png)
//   - COLOR.g: gạch lát sandstone (sandstone_paving_v3.png) cho quảng trường / tàn tích / đại lộ kim tự tháp
//   - COLOR.b: cát ẩm chân vách / bờ sông (wet_sand)
//   - Mặt đứng: đá vách cliff_rock.png chiếu 3 mặt + dải trầm tích + viền cát mép trên theo UV2.x
shader_type spatial;
render_mode cull_disabled;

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

varying vec3 wpos;
varying vec3 splat;
varying float top_edge;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	splat = COLOR.rgb;
	top_edge = UV2.x;
}

float layer(float v, float n) {
	return smoothstep(0.5 - edge_softness, 0.5 + edge_softness, v + (n - 0.5) * edge_breakup);
}

vec3 ground(vec2 p, vec3 s) {
	vec3 sand_raw = texture(sand_tex, p * sand_scale).rgb;
	float r1 = texture(mask_noise, p * region_scale + vec2(0.17, 0.43)).r;
	float r2 = texture(mask_noise, p * region_scale * 0.7 + vec2(0.71, 0.29)).r;
	vec3 sand = sand_raw * sand_tint.rgb * mix(sand_dark, sand_light, smoothstep(0.25, 0.75, r1));
	sand *= mix(sand_cool.rgb, sand_warm.rgb, smoothstep(0.3, 0.7, r2));

	vec3 dirt = texture(dirt_tex, p * dirt_scale).rgb * dirt_tint.rgb;
	vec3 paving = texture(paving_tex, p * paving_scale).rgb * paving_tint.rgb;
	vec3 wet_sand = sand_raw * wet_sand_tint.rgb;

	float n1 = texture(mask_noise, p * 0.08).r;
	float n2 = texture(mask_noise, p * 0.11 + vec2(0.31, 0.77)).r;
	float n3 = texture(mask_noise, p * 0.09 + vec2(0.63, 0.21)).r;

	vec3 col = sand;
	// Cát ẩm chân vách / bờ sông (s.b)
	float wet_factor = clamp(layer(s.b * wet_strength, n3), 0.0, 1.0);
	col = mix(col, wet_sand, wet_factor);

	// Đất nứt / đường mòn canyon (s.r)
	float sl = dot(sand, vec3(0.333));
	float dirt_factor = clamp(layer(s.r * dirt_strength, mix(n1, sl * 2.0, 0.25)), 0.0, 1.0);
	col = mix(col, dirt, dirt_factor);

	// Gạch lát sandstone (s.g)
	float paving_factor = clamp(layer(s.g * paving_strength, n2), 0.0, 1.0);
	col = mix(col, paving, paving_factor);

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
		// Đá chiếu 3 mặt: trộn theo hướng vách
		vec3 bw = pow(abs(fn), vec3(4.0));
		bw /= (bw.x + bw.y + bw.z);
		vec3 rx = texture(rock_tex, wpos.zy * rock_scale).rgb;
		vec3 rz = texture(rock_tex, wpos.xy * rock_scale).rgb;
		vec3 ry = texture(rock_tex, wpos.xz * rock_scale.x).rgb;
		vec3 rock = (rx * bw.x + rz * bw.z + ry * bw.y) * cliff_tint.rgb;
		// Dải trầm tích sa mạc nhẹ
		rock *= (1.0 + 0.05 * sin(wpos.y * 2.8));
		// Viền cát mép trên vách (top_edge nội suy 1 -> 0 từ mép trên xuống chân vách)
		float n = texture(mask_noise, wpos.xz * 0.35 + wpos.y * 0.1).r;
		float lip = smoothstep(1.0 - sand_lip * (0.6 + n * 1.2), 1.0 - sand_lip * (0.6 + n * 1.2) + 0.04, top_edge);
		col = mix(rock, ground(wpos.xz, splat) * 0.95, lip);
	}
	ALBEDO = col;
	NORMAL = normalize((VIEW_MATRIX * vec4(fn, 0.0)).xyz);
	ROUGHNESS = mix(0.88, 0.72, clamp(splat.b * 0.6, 0.0, 1.0));
	SPECULAR = 0.18;
}
