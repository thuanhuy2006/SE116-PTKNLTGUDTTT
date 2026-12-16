// Biến thể có độ mờ động (fade_alpha / X-ray) của shader địa hình Núi Đá MountainRegion v2
// Dùng cho mái các hang trong lòng núi (CaveRoofFader) để lộ rõ bên trong khi Foxy bước vào.
shader_type spatial;
render_mode depth_prepass_alpha, cull_disabled;

global uniform vec3 xray_player_pos;

uniform sampler2D grass_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D base_rock_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D trail_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D paving_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D basalt_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D lava_rock_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D cliff_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D mask_noise : filter_linear, repeat_enable;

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
uniform float fade_alpha : hint_range(0.0, 1.0) = 1.0;
uniform bool clip_above_player = false;

varying vec3 wpos;
varying vec3 splat;
varying float top_edge;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	splat = COLOR.rgb;
	top_edge = UV2.x;
}

#include "res://assets/shaders/mountain_terrain_ground.gdshaderinc"

void fragment() {
	vec3 fn = normalize(cross(dFdy(wpos), dFdx(wpos)));
	if (dot(fn, CAMERA_POSITION_WORLD - wpos) < 0.0) {
		fn = -fn;
	}
	vec3 col;
	float crack = 0.0;
	float n3 = texture(mask_noise, wpos.xz * 0.09 + vec2(0.63, 0.21)).r;
	// Dốc hơn ~50° (không đứng được – floor_max_angle) tô đá, thoải hơn tô mặt đất
	if (fn.y > 0.64) {
		vec4 gres = ground(wpos.xz, wpos.y, splat);
		col = gres.rgb;
		crack = gres.a;
	} else {
		vec3 bw = pow(abs(fn), vec3(4.0));
		bw /= (bw.x + bw.y + bw.z);
		vec3 rx = texture(cliff_tex, wpos.zy * cliff_scale).rgb;
		vec3 rz = texture(cliff_tex, wpos.xy * cliff_scale).rgb;
		vec3 ry = texture(cliff_tex, wpos.xz * cliff_scale.x).rgb;
		vec3 rock = (rx * bw.x + rz * bw.z + ry * bw.y) * cliff_tint.rgb;
		rock *= (1.0 + 0.04 * sin(wpos.y * 2.4));

		float basalt_in = clamp(splat.b / 0.58, 0.0, 1.0);
		float basalt_factor = clamp(layer(basalt_in * basalt_strength, n3), 0.0, 1.0);
		vec3 bx = texture(basalt_tex, wpos.zy * basalt_scale).rgb;
		vec3 bz = texture(basalt_tex, wpos.xy * basalt_scale).rgb;
		vec3 by = texture(basalt_tex, wpos.xz * basalt_scale).rgb;
		vec3 cliff_basalt = (bx * bw.x + bz * bw.z + by * bw.y) * basalt_tint.rgb;
		vec3 charred_cliff = mix(rock * vec3(0.32, 0.31, 0.34), cliff_basalt * 0.85, 0.55);
		rock = mix(rock, charred_cliff, basalt_factor);

		float magma_in = smoothstep(0.66, 0.92, splat.b);
		float magma_factor = clamp(layer(magma_in, n3), 0.0, 1.0);
		vec3 lx = texture(lava_rock_tex, wpos.zy * lava_rock_scale).rgb;
		vec3 lz = texture(lava_rock_tex, wpos.xy * lava_rock_scale).rgb;
		vec3 ly = texture(lava_rock_tex, wpos.xz * lava_rock_scale).rgb;
		vec3 cliff_lava = (lx * bw.x + lz * bw.z + ly * bw.y) * 0.85;
		rock = mix(rock, cliff_lava, magma_factor);

		float n = texture(mask_noise, wpos.xz * 0.35 + wpos.y * 0.1).r;
		float lip = smoothstep(1.0 - rock_lip * (0.6 + n * 1.2), 1.0 - rock_lip * (0.6 + n * 1.2) + 0.04, top_edge);
		vec4 gres = ground(wpos.xz, wpos.y, splat);
		col = mix(rock, gres.rgb * 0.95, lip);

		float cliff_heat = clamp((cliff_lava.r - cliff_lava.b) * 1.65, 0.0, 1.0);
		float cliff_crack = smoothstep(0.28, 0.72, cliff_heat) * magma_factor;
		crack = mix(cliff_crack, gres.a, lip);
	}
	ALBEDO = col;
	EMISSION = vec3(1.0, 0.36, 0.06) * crack * lava_rock_emission * (0.90 + 0.10 * sin(TIME * 1.8 + wpos.y * 0.25 + n3 * 6.2831));
	NORMAL = normalize((VIEW_MATRIX * vec4(fn, 0.0)).xyz);
	ROUGHNESS = mix(0.86, 0.70, clamp(splat.g * 0.5 + splat.b * 0.3, 0.0, 1.0));
	SPECULAR = 0.20;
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
