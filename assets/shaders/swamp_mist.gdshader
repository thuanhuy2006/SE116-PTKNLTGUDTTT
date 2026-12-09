// Sương là là mặt nước / mặt đất đầm lầy (MangroveAtmosphere): tấm ngang trong suốt, đám sương loang theo nhiễu fbm
// trôi chậm, mép tấm mờ dần (tròn), chạm vào địa hình / cây thì mờ mềm (đọc depth buffer – không lộ đường cắt), mờ đi
// quanh Foxy (`player_pos` – không che nhân vật) và khi camera ở gần.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 color : source_color = vec4(0.8, 0.85, 0.76, 1.0);
uniform float density = 0.6;
uniform float speed = 0.018;
uniform float scale = 0.07;
uniform float soft_depth = 0.6;
uniform vec3 player_pos = vec3(0.0, -1000.0, 0.0);
uniform float clear_radius = 3.5;
// 0 = từng đám rời (đầm lầy), 1 = kín đều (GorgeMist – đáy hố map Núi)
uniform float fill = 0.0;
// 1 = mép tấm mờ tròn, 0 = giữ tới mép tấm
uniform float edge_fade = 1.0;
uniform sampler2D depth_texture : hint_depth_texture, filter_linear;

varying vec3 wpos;

// Không dùng sin(): sai số làm tròn trên GPU làm hai ô cạnh nhau lệch giá trị → sương lộ mảng vuông
float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int k = 0; k < 4; k++) {
		v += a * noise(p);
		p = p * 2.03 + vec2(17.1, 9.3);
		a *= 0.5;
	}
	return v;
}

float linearize_depth(mat4 inv_proj, vec2 uv, float depth) {
	vec3 ndc;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	ndc = vec3(uv, depth) * 2.0 - 1.0;
#else
	ndc = vec3(uv * 2.0 - 1.0, depth);
#endif
	vec4 view = inv_proj * vec4(ndc, 1.0);
	view.xyz /= view.w;
	return -view.z;
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv = wpos.xz * scale;
	float n = fbm(uv + TIME * speed * vec2(1.0, 0.45));
	n = n * 0.65 + fbm(uv * 2.2 - TIME * speed * vec2(0.4, 1.2)) * 0.45;
	float cloud = smoothstep(0.3, 0.85, n);
	vec2 e = (UV - 0.5) * 2.0;
	float edge = 1.0 - smoothstep(0.45, 1.0, length(e));
	float here = linearize_depth(INV_PROJECTION_MATRIX, SCREEN_UV, FRAGCOORD.z);
	float scene = linearize_depth(INV_PROJECTION_MATRIX, SCREEN_UV, texture(depth_texture, SCREEN_UV).r);
	float soft = clamp((scene - here) / soft_depth, 0.0, 1.0);
	float near_cam = smoothstep(3.0, 9.0, length(wpos - CAMERA_POSITION_WORLD));
	float near_foxy = smoothstep(clear_radius, clear_radius * 2.2, length(wpos.xz - player_pos.xz));
	ALBEDO = color.rgb;
	ALPHA = clamp(mix(cloud, 1.0, fill) * density * mix(1.0, edge, edge_fade) * soft * near_cam * near_foxy, 0.0, 1.0);
}
