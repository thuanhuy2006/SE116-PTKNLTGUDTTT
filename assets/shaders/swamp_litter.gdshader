// Lá mục rải trên mặt rêu (SwampScatter, mặt phẳng 1 × 1 m): lấy hình lá từ `leaves_tex` (độ lệch UV ngẫu nhiên theo
// bản – COLOR.b) rồi khoét viền tròn loang để không lộ hình vuông; màu = độ sáng lá × màu bản (nâu ô liu úa).
shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;

uniform sampler2D leaves_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform float cutoff = 0.45;

varying vec3 tint;
varying float seed;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void vertex() {
	tint = COLOR.rgb;
	seed = COLOR.b * 53.0 + COLOR.r * 17.0;
}

void fragment() {
	vec2 off = vec2(hash(vec2(seed, 1.3)), hash(vec2(2.7, seed)));
	vec4 t = texture(leaves_tex, UV * 0.6 + off);
	vec2 p = UV * 2.0 - 1.0;
	float ang = atan(p.y, p.x);
	float wob = sin(ang * 3.0 + seed) * 0.12 + sin(ang * 5.0 + seed * 2.1) * 0.08;
	float fade = smoothstep(0.95 + wob, 0.45 + wob, length(p));
	if (t.a * fade < cutoff) {
		discard;
	}
	float l = dot(t.rgb, vec3(0.3, 0.5, 0.2));
	ALBEDO = tint * (0.55 + l * 0.7);
	ROUGHNESS = 1.0;
}
