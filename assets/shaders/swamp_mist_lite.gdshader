// Bản nhẹ cho điện thoại của swamp_mist.gdshader (MistLite – components/fx/mist_lite.gd chọn): cùng tên tham số.
// Đo REDMI 12/2026 (Bãi Bùn Đầm lầy): bản đầy đủ đọc bộ đệm độ sâu → WebGL bắt CPU chờ GPU chép bộ đệm mỗi khung
// (~14 ms phần vẽ). Khác bản đầy đủ:
//   - mép chạm đất mờ theo độ cao mặt đất ghi sẵn ở UV2.x của từng đỉnh (MistLite dựng tấm có lưới đỉnh) thay vì depth
//   - nhiễu mây đọc từ ảnh (2 lần) thay vì fbm 2 × 4 tầng tính bằng hàm băm
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 color : source_color = vec4(0.8, 0.85, 0.76, 1.0);
uniform float density = 0.6;
uniform float speed = 0.018;
uniform float scale = 0.07;
uniform float soft_depth = 0.6;
uniform vec3 player_pos = vec3(0.0, -1000.0, 0.0);
uniform float clear_radius = 3.5;
uniform float fill = 0.0;
uniform float edge_fade = 1.0;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;

varying vec3 wpos;
varying float ground_y;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	ground_y = UV2.x;
}

void fragment() {
	vec2 uv = wpos.xz * scale * 0.25;
	float n = texture(noise_tex, uv + TIME * speed * 0.25 * vec2(1.0, 0.45)).r * 0.65
		+ texture(noise_tex, uv * 2.2 + vec2(0.37, 0.61) - TIME * speed * 0.25 * vec2(0.4, 1.2)).r * 0.45;
	float cloud = smoothstep(0.3, 0.85, n);
	vec2 e = (UV - 0.5) * 2.0;
	float edge = 1.0 - smoothstep(0.45, 1.0, length(e));
	float soft = clamp((wpos.y - ground_y) / soft_depth, 0.0, 1.0);
	float near_cam = smoothstep(3.0, 9.0, length(wpos - CAMERA_POSITION_WORLD));
	float near_foxy = smoothstep(clear_radius, clear_radius * 2.2, length(wpos.xz - player_pos.xz));
	ALBEDO = color.rgb;
	ALPHA = clamp(mix(cloud, 1.0, fill) * density * mix(1.0, edge, edge_fade) * soft * near_cam * near_foxy, 0.0, 1.0);
}
