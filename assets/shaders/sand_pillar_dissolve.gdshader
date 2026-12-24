// Shader bào mòn cát từ dưới lên trên cho từng mảng của Trụ Hồi Máu Cát (GL Compatibility).
// Giữ nguyên chất liệu albedo / roughness / metallic / emission của model GLB và tạo mép rã cát phát sáng bay theo chiều gió Quạt.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform bool has_albedo_tex = false;
uniform vec4 albedo_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float roughness_val : hint_range(0.0, 1.0) = 0.88;
uniform float metallic_val : hint_range(0.0, 1.0) = 0.0;

uniform bool has_emission = false;
uniform sampler2D emission_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform bool has_emission_tex = false;
uniform vec4 emission_color : source_color = vec4(0.24, 0.96, 0.84, 1.0);
uniform float emission_energy : hint_range(0.0, 6.0) = 1.0;

uniform float dissolve_progress : hint_range(0.0, 1.0) = 0.0;
uniform float y_min = 0.0;
uniform float y_max = 1.0;
uniform float edge_width : hint_range(0.02, 0.45) = 0.16;
uniform vec3 wind_dir = vec3(0.0, 0.0, 1.0);
uniform vec4 sand_edge_color : source_color = vec4(0.95, 0.78, 0.36, 1.0);
uniform vec4 magic_edge_color : source_color = vec4(0.24, 0.96, 0.84, 1.0);
uniform float flash_amount : hint_range(0.0, 1.0) = 0.0;

varying vec3 v_local_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.53);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

void vertex() {
	v_local_pos = VERTEX;
	if (dissolve_progress > 0.001) {
		float h_norm = clamp((VERTEX.y - y_min) / max(y_max - y_min, 0.001), 0.0, 1.0);
		float cutoff = mix(-0.22, 1.24, dissolve_progress);
		float drift = smoothstep(cutoff + edge_width * 1.4, cutoff - 0.12, h_norm);
		vec3 wdir = (length(wind_dir) > 0.001) ? normalize(wind_dir) : vec3(0.0, 0.0, 1.0);
		float jitter = vnoise(VERTEX.xz * 6.0 + vec2(TIME * 8.0, VERTEX.y * 4.0)) - 0.5;
		VERTEX += wdir * (drift * dissolve_progress * (0.42 + jitter * 0.14))
			+ vec3(0.0, drift * dissolve_progress * 0.18, 0.0);
	}
}

void fragment() {
	float h_norm = clamp((v_local_pos.y - y_min) / max(y_max - y_min, 0.001), 0.0, 1.0);
	// chưa tan rã thì không điểm ảnh nào dùng tới nhiễu → khỏi tính (8 lần băm / điểm ảnh, 3 trụ cao gần kín màn hình)
	bool dissolving = dissolve_progress > 0.001;
	float n_coarse = !dissolving ? 0.0 : vnoise(v_local_pos.xz * 7.5 + vec2(v_local_pos.y * 5.2, v_local_pos.z * 3.1));
	float n_fine = !dissolving ? 0.0 : vnoise(v_local_pos.xy * 21.0 + v_local_pos.zy * 17.0);
	float grain = mix(n_coarse, n_fine, 0.42);
	float height_val = h_norm + (grain - 0.5) * 0.24;
	float cutoff = mix(-0.22, 1.24, dissolve_progress);

	if (dissolve_progress > 0.001 && height_val < cutoff) {
		discard;
	}

	vec3 base_col = albedo_color.rgb;
	if (has_albedo_tex) {
		base_col *= texture(albedo_tex, UV).rgb;
	}

	float edge_band = 0.0;
	if (dissolve_progress > 0.001) {
		edge_band = 1.0 - smoothstep(cutoff, cutoff + max(edge_width, 0.02), height_val);
	}

	vec3 edge_col = mix(sand_edge_color.rgb, magic_edge_color.rgb, smoothstep(0.35, 0.95, grain));
	ALBEDO = mix(base_col, edge_col, edge_band * 0.72);
	ROUGHNESS = mix(roughness_val, 0.96, edge_band);
	METALLIC = metallic_val * (1.0 - edge_band);

	vec3 emit = vec3(0.0);
	if (has_emission) {
		vec3 em = emission_color.rgb;
		if (has_emission_tex) {
			em *= texture(emission_tex, UV).rgb;
		}
		emit += em * emission_energy;
	}
	emit += edge_col * (edge_band * 2.4);
	emit += mix(magic_edge_color.rgb, vec3(1.0), 0.45) * (flash_amount * 1.4);
	EMISSION = emit;
}
