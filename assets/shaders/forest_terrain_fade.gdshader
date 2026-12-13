// Biến thể mờ đồng đều (fade_alpha) của shader địa hình rừng ForestTerrainMesh
shader_type spatial;
render_mode depth_prepass_alpha, cull_disabled;

global uniform vec3 xray_player_pos;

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
uniform float leaves_scale = 0.3;
uniform vec4 leaves_tint : source_color = vec4(0.16, 0.36, 0.12, 1.0);
uniform vec2 rock_scale = vec2(0.22, 0.3);
uniform float dirt_strength = 1.0;
uniform float leaves_strength = 1.0;
uniform float moss_strength = 0.65;
uniform float edge_breakup = 0.9;
uniform float edge_softness = 0.1;
uniform float grass_lip = 0.12;
uniform float fade_alpha : hint_range(0.0, 1.0) = 1.0;
uniform bool clip_above_player = true;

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
	vec3 dirt = texture(dirt_tex, p * dirt_scale).rgb;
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
		vec3 rx = texture(rock_tex, wpos.zy * rock_scale).rgb;
		vec3 rz = texture(rock_tex, wpos.xy * rock_scale).rgb;
		vec3 ry = texture(rock_tex, wpos.xz * rock_scale.x).rgb;
		col = rx * bw.x + rz * bw.z + ry * bw.y;
		float n = texture(mask_noise, wpos.xz * 0.35 + wpos.y * 0.1).r;
		float lip = smoothstep(1.0 - grass_lip * (0.6 + n * 1.2), 1.0 - grass_lip * (0.6 + n * 1.2) + 0.04, top_edge);
		col = mix(col, ground(wpos.xz, splat) * 0.85, lip);
	}
	ALBEDO = col;
	NORMAL = normalize((VIEW_MATRIX * vec4(fn, 0.0)).xyz);
	ROUGHNESS = 0.9;
	SPECULAR = 0.2;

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
}
