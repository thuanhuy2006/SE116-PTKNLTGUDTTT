// Địa hình liền khối của ForestTerrain (components/terrain/forest_terrain.gd) – cùng nét vẽ tay với
// forest_terrain.gdshader (GridMap), nhưng:
//   - bản đồ trộn lớp nền lấy từ MÀU ĐỈNH (R đất lộ, G lá khô, B rêu – builder ghi vào ForestTerrainData)
//   - phân biệt mặt ngang / mặt đứng bằng pháp tuyến mặt tam giác (dFdx / dFdy), không cần pháp tuyến đỉnh
//   - đá vách chiếu 3 mặt (vách cong theo mọi hướng); viền cỏ mép trên vách theo UV2.x (1 = đỉnh mép trên)
shader_type spatial;
render_mode cull_disabled;

uniform sampler2D grass_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D dirt_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D leaves_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D rock_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D mask_noise : filter_linear, repeat_enable;

uniform float grass_scale = 0.25;
// Màu cỏ: nhân vào texture (đậm + ấm hơn texture gốc)
uniform vec4 grass_tint : source_color = vec4(0.84, 0.86, 0.66, 1.0);
// Loang sáng tối theo vùng (vài chục mét): hệ số sáng nhỏ nhất / lớn nhất và kích thước vùng
uniform float grass_dark = 0.78;
uniform float grass_light = 1.08;
uniform float region_scale = 0.025;
// Vùng ấm (ngả vàng) xen vùng mát (xanh đậm)
uniform vec4 grass_warm : source_color = vec4(1.06, 1.0, 0.82, 1.0);
uniform vec4 grass_cool : source_color = vec4(0.9, 1.0, 0.95, 1.0);
// Rêu = chính texture cỏ nhuộm olive tối (cùng nét vẽ, không lệch phong cách)
uniform vec4 moss_tint : source_color = vec4(0.62, 0.66, 0.4, 1.0);
uniform float dirt_scale = 0.25;
// Nhuộm lớp đất lộ (trắng = giữ nguyên texture; map Đầm lầy nhuộm nâu bùn ướt)
uniform vec4 dirt_tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float leaves_scale = 0.3;
// Nhuộm lớp lá rụng mặt đất sang xanh lá đậm đồng tông với cỏ
uniform vec4 leaves_tint : source_color = vec4(0.16, 0.36, 0.12, 1.0);
// Đá vách: lặp theo ngang / dọc (texture đá không vuông)
uniform vec2 rock_scale = vec2(0.22, 0.3);
// Độ mạnh từng lớp (nhân vào giá trị trong splat)
uniform float dirt_strength = 1.0;
uniform float leaves_strength = 1.0;
uniform float moss_strength = 0.65;
// Độ loang lổ mép giữa các lớp (theo nhiễu + vân texture)
uniform float edge_breakup = 0.9;
uniform float edge_softness = 0.1;
// Viền cỏ mép trên vách: tỉ lệ chiều cao ô vách trên cùng (ô cao 2 m → 0.12 ≈ 25 cm, có loang)
uniform float grass_lip = 0.12;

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

float n3_pre(vec2 p) {
	return texture(mask_noise, p * 0.3 + vec2(0.5, 0.2)).r;
}

vec3 ground(vec2 p, vec3 s) {
	vec3 grass_raw = texture(grass_tex, p * grass_scale).rgb;
	float r1 = texture(mask_noise, p * region_scale + vec2(0.17, 0.43)).r;
	float r2 = texture(mask_noise, p * region_scale * 0.7 + vec2(0.71, 0.29)).r;
	vec3 grass = grass_raw * grass_tint.rgb * mix(grass_dark, grass_light, smoothstep(0.25, 0.75, r1));
	grass *= mix(grass_cool.rgb, grass_warm.rgb, smoothstep(0.3, 0.7, r2));
	vec3 dirt = texture(dirt_tex, p * dirt_scale).rgb * dirt_tint.rgb;
	vec4 leaves = texture(leaves_tex, p * leaves_scale);
	float leaves_luma = clamp(dot(leaves.rgb, vec3(0.299, 0.587, 0.114)), 0.0, 1.0);
	vec3 leaves_col = mix(leaves_tint.rgb, grass * 0.56, 0.45) * mix(0.62, 1.35, leaves_luma);
	vec3 moss = grass_raw * moss_tint.rgb * mix(0.9, 1.05, n3_pre(p));
	float n1 = texture(mask_noise, p * 0.08).r;
	float n2 = texture(mask_noise, p * 0.11 + vec2(0.31, 0.77)).r;
	float n3 = texture(mask_noise, p * 0.09 + vec2(0.63, 0.21)).r;
	float gl = dot(grass, vec3(0.333));
	vec3 col = grass;
	col = mix(col, moss, layer(s.b * moss_strength, n3) * 0.85);
	col = mix(col, dirt, layer(s.r * dirt_strength, mix(n1, gl * 2.0, 0.3)));
	col = mix(col, leaves_col, layer(s.g * leaves_strength, n2) * leaves.a);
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
		col = rx * bw.x + rz * bw.z + ry * bw.y;
		// Viền cỏ ở mép trên vách (top_edge nội suy 1 → 0 từ mép trên xuống chân vách)
		float n = texture(mask_noise, wpos.xz * 0.35 + wpos.y * 0.1).r;
		float lip = smoothstep(1.0 - grass_lip * (0.6 + n * 1.2), 1.0 - grass_lip * (0.6 + n * 1.2) + 0.04, top_edge);
		col = mix(col, ground(wpos.xz, splat) * 0.85, lip);
	}
	ALBEDO = col;
	NORMAL = normalize((VIEW_MATRIX * vec4(fn, 0.0)).xyz);
	ROUGHNESS = 0.9;
	SPECULAR = 0.2;
}
