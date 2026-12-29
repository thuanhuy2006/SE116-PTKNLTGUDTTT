// Thân lốc cát (phố ngầm Sa mạc) kiểu vẽ tay như các vật khác trong game: mảng màu lớn 3 sắc quấn xoắn đi lên, có mặt sáng / mặt tối,
// nhìn được vào lòng phễu tối hơn; ngọn tơi thành mảng. Lưới phẳng (UV = góc, độ cao) được cuốn thành phễu ở vertex.
shader_type spatial;
render_mode blend_mix, unshaded, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

#include "desert_vortex_shape.gdshaderinc"
#include "desert_sand_grain.gdshaderinc"

uniform sampler2D smoke_tex : filter_linear_mipmap, repeat_enable;
uniform vec4 col_light : source_color = vec4(0.95, 0.79, 0.52, 1.0);
uniform vec4 col_mid : source_color = vec4(0.83, 0.62, 0.36, 1.0);
uniform vec4 col_dark : source_color = vec4(0.63, 0.43, 0.25, 1.0);
uniform vec3 tint : source_color = vec3(1.0);
uniform bool inside = false;       // vẽ mặt trong (lòng phễu) hay mặt ngoài
uniform float spin = 0.62;         // vòng / giây
uniform float alpha = 0.94;
uniform vec3 foxy = vec3(0.0, -200.0, 0.0);

varying vec3 wpos;
varying vec3 out_dir;

void vertex() {
	float a = UV.x * TAU;
	float v = 1.0 - UV.y;
	wpos = (MODEL_MATRIX * vec4(vortex_point(v, a, 0.0, TIME), 1.0)).xyz;
	out_dir = normalize(vec3(cos(a), -0.28, sin(a)));
	VERTEX = (VIEW_MATRIX * vec4(wpos, 1.0)).xyz;
	MODELVIEW_MATRIX = mat4(1.0);
}

void fragment() {
	float v = 1.0 - UV.y;
	vec3 to_cam = normalize(CAMERA_POSITION_WORLD - wpos);
	float face = dot(normalize(out_dir), to_cam);
	if ((face < 0.0) != inside) {
		discard;
	}
	float u1 = UV.x - TIME * spin;
	float u2 = UV.x - TIME * spin * 1.3;
	// dải lớn quấn xoắn (mép lượn theo nhiễu) + nét cọ dài chạy dọc theo dải
	float wob = texture(smoke_tex, vec2(u1, v * 0.8 + u1 * 1.0)).r - 0.5;
	float band = 0.5 + 0.5 * sin(TAU * (v * 3.4 + u1 * 2.0 + wob * 0.75));
	float brush = texture(smoke_tex, vec2(u2, v * 5.2 + u2 * 3.0)).r;
	float fine = texture(smoke_tex, vec2(u2 * 3.0 + 0.4, v * 8.0 + u2 * 5.0)).r;
	float gr = sand_grain(u2, v * height + u2 * 1.5, 80.0);
	float d = band * 0.26 + brush * 0.42 + fine * 0.32;
	// 3 sắc, ranh mềm như nét cọ
	float shade = dot(normalize(out_dir), normalize(vec3(-0.65, 0.25, 0.72)));
	float k = d + shade * 0.22 - 0.02 + gr * 0.20 + (inside ? -0.24 : 0.0);
	vec3 col = mix(col_dark.rgb, col_mid.rgb, smoothstep(0.20, 0.52, k));
	col = mix(col, col_light.rgb, smoothstep(0.48, 0.86, k));
	// càng lên càng tơi thành mảng, ngọn tan hẳn
	float open_ = mix(-0.32, 0.66, smoothstep(0.38, 1.0, v));
	float a = smoothstep(open_, open_ + 0.32, d + gr * 0.28) * smoothstep(1.0, 0.86, v) * smoothstep(0.0, 0.02, v);
	a *= smoothstep(0.0, 0.55, abs(face) + (d - 0.5) * 0.45 + gr * 0.22);
	a *= alpha * (inside ? 0.75 : 1.0) * smoothstep(0.03, 0.4, grow);
	a *= mix(0.18, 1.0, foxy_window(wpos, CAMERA_POSITION_WORLD, foxy));
	ALBEDO = col * tint;
	ALPHA = a;
}
