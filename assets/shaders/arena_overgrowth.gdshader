shader_type spatial;
// Lớp phủ trên mép sàn Đấu trường lúc đánh Boss: lan từ tường vào (`grow` 0 → 1), mép loang theo nhiễu. Giữa sân để trống cho
// vòng báo đòn. `water` = 1: nước nông tràn vào sân (Vua Đầm Lầy). Không đọc bộ đệm màn hình.
render_mode blend_mix, depth_draw_never, diffuse_lambert, specular_schlick_ggx;
#include "res://assets/shaders/arena_ground.gdshaderinc"
uniform float edge_r = 13.5;
uniform float wobble = 6.0;
uniform float soft = 0.5;
uniform float grow = 1.0;
uniform float opacity = 1.0;
uniform float water = 0.0;
uniform vec4 rim : source_color = vec4(0.0, 0.0, 0.0, 0.0);      // màu viền mép loang (a = độ đậm)
uniform float rim_width = 0.5;

void vertex() {
	ground_p = VERTEX.xz;
}

void fragment() {
	float n = texture(noise_tex, ground_p * 0.045).r * 0.62 + texture(noise_tex, ground_p * 0.16 + 0.3).r * 0.38;
	float e = mix(20.5, edge_r, grow) + (n - 0.5) * wobble;
	float r = length(ground_p);
	float d = r - e;
	float k = smoothstep(0.0, soft, d);
	float hot = 0.0;
	vec3 c;
	if (water > 0.5) {
		float a = texture(tex, ground_p * 0.10 + vec2(TIME * 0.022, TIME * 0.012)).r;
		float b = texture(tex, ground_p * 0.17 - vec2(TIME * 0.016, TIME * 0.027)).r;
		c = mix(tint2.rgb, tint.rgb, smoothstep(0.0, 3.5, d)) + rim.rgb * smoothstep(0.35, 0.8, a * b * 2.4) * 0.35;
		ROUGHNESS = 0.18;
		SPECULAR = 0.45;
	} else {
		c = ground_color(ground_p, n, hot);
		ROUGHNESS = 0.95;
		SPECULAR = 0.1;
	}
	float edge = (1.0 - smoothstep(0.0, rim_width, d)) * rim.a;
	ALBEDO = mix(c, rim.rgb, edge);
	EMISSION = glow_color.rgb * hot * smoothstep(0.1, 1.6, d);
	ALPHA = k * mix(opacity * 0.72, opacity, smoothstep(0.0, 2.5, d));
}
