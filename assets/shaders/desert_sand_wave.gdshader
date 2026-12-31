// Sóng cát của Nhân Sư (SandCrest): một dải cát hình cung lăn ra xa, mũi cuộn dày, phía sau thưa dần thành vệt mỏng rồi tan.
// Cùng cách tô với khối cát tràn (desert_sand_pour). Lưới phẳng: UV.x ngang cung · UV.y 0 = đuôi, 1 = mũi. Gốc = chỗ đập cánh, hướng +Z.
shader_type spatial;
render_mode blend_mix, unshaded, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform sampler2D puff_tex : filter_linear_mipmap, repeat_enable;
uniform float radius = 5.0;     // mũi sóng cách gốc
uniform float half_angle = 1.08;
uniform float back = 3.4;       // đuôi dài về phía sau
uniform float high = 1.05;
uniform float gate = 1.0;
uniform float edge = 0.62;      // từ bao nhiêu phần bề ngang thì hai mép bắt đầu tan (sóng hẹp: mép gọn, nhìn ra hình quạt)
uniform float body_a = 0.80;    // phần đuôi phía sau đậm tới đâu
uniform float seed = 0.0;
uniform vec4 lit : source_color = vec4(1.0, 0.86, 0.60, 1.0);
uniform vec4 mid : source_color = vec4(0.86, 0.63, 0.37, 1.0);
uniform vec4 dark : source_color = vec4(0.60, 0.40, 0.22, 1.0);
varying float u; varying float rel; varying float along; varying float rise;
float smoke(vec2 p) { return smoothstep(0.08, 0.92, texture(puff_tex, p).r * 0.68 + texture(puff_tex, p * 2.3 + 0.37).r * 0.32); }
void vertex() {
	u = UV.x * 2.0 - 1.0;
	rel = mix(-back, 0.55, pow(UV.y, 0.7));
	float a = u * half_angle;
	along = a * max(radius, 2.0);
	float roll = textureLod(puff_tex, vec2(along * 0.085 + seed, rel * 0.06 + TIME * 0.40), 2.5).r - 0.5;
	float lump = textureLod(puff_tex, vec2(along * 0.21 + seed, TIME * 0.22), 2.5).r - 0.5;
	// mặt trước dựng, lưng thoai thoải
	float body = smoothstep(0.50, -0.30, rel) * mix(0.10, 1.0, smoothstep(-back * 0.85, -0.35, rel));
	float ends = smoothstep(1.0, edge + 0.10, abs(u));
	rise = body * ends;
	float r = max(radius + rel + roll * 0.35, 0.2);
	float curl = 0.34 * rise * rise;                      // ngọn sóng chồm về trước
	VERTEX = vec3(sin(a) * (r + curl), 0.08 + high * rise * (1.0 + 0.45 * roll + 0.45 * lump), cos(a) * (r + curl));
}
void fragment() {
	float dist = radius + rel;
	vec2 q = vec2(along, dist - TIME * 1.6);               // cát bị cuốn chậm hơn mũi sóng
	float big = smoke(q * 0.055 + seed);
	float relief = clamp((big - smoke((q + vec2(-0.35, 0.45)) * 0.055 + seed)) * 2.2, -1.0, 1.0);
	float fine = texture(puff_tex, q * 0.31 + seed).r * 0.6 + texture(puff_tex, q.yx * 0.67).r * 0.4 - 0.5;
	// hạt tròn, không kéo sợi
	vec2 cell = floor(q * 26.0);
	float gr = fract(sin(dot(cell, vec2(127.1, 311.7))) * 43758.5453) - 0.5;
	float k = smoothstep(-1.9, -0.4, rel);                 // 0 đuôi · 1 thân sóng
	float front = smoothstep(0.50, 0.24, rel - (big - 0.5) * 0.30);
	float tail = smoothstep(-back, -0.7, rel + (big - 0.5) * 1.6);
	float side = 1.0 - smoothstep(edge, 1.0, abs(u) + (big - 0.5) * 0.24);
	float a = front * side * mix(tail * tail * body_a, 1.0, k);
	// ngọn sóng hứng nắng, chân trước khuất sáng, lưng tiệp với nền
	float crest = smoothstep(-1.1, -0.45, rel) * smoothstep(0.15, -0.25, rel);
	float foot = smoothstep(-0.12, 0.40, rel);
	float light = 0.56 + 0.36 * crest - 0.42 * foot + relief * 0.24 + fine * 0.22 + gr * 0.10;
	vec3 col = mix(dark.rgb, mid.rgb, smoothstep(0.0, 0.42, light));
	ALBEDO = mix(col, lit.rgb, smoothstep(0.36, 0.98, light));
	ALPHA = a * 0.96 * gate * smoothstep(0.0, 0.06, UV.y);
}
