// Mặt đất trong bão cát: tối đi vì mây cát che nắng + những dải cát mỏng trườn sát đất, tụ thành từng đợt rồi tan. Tấm lưới bám
// địa hình (height_tex). Dải cát trườn lan rộng hơn phần bụi bay một chút.
shader_type spatial;
render_mode blend_mix, unshaded, depth_draw_never, shadows_disabled, fog_disabled;

uniform sampler2D dust_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D height_tex : filter_linear, repeat_disable;
uniform vec4 col_shade : source_color = vec4(0.42, 0.27, 0.15, 1.0);
uniform vec4 col_sand : source_color = vec4(0.98, 0.78, 0.47, 1.0);
uniform vec2 size = vec2(18.0, 48.0);
uniform float core = 8.0;
uniform float speed = 7.0;
uniform float shade = 0.40;

// Mắt bão: khoảng lặng giữa bão. eye = tâm (x, z so với gốc dải, trục thế giới), bán kính x, z · lane = nửa bề rộng lối vào từ phía nam
uniform vec4 eye = vec4(0.0);
uniform float lane = 0.0;
uniform float south = 1000.0;      // quá tâm mắt bão về phía nam bấy nhiêu mét thì hết bão
uniform float strength = 1.0;       // 0 = bão đã tan

/** Sâu trong bão bao nhiêu mét tính từ mép mắt bão (âm = đang ở khoảng lặng). q: x, z thế giới so với gốc dải */
float eye_out(vec2 q) {
	if (eye.z <= 0.0) { return 100.0; }
	q -= eye.xy;
	float d = (length(q / eye.zw) - 1.0) * min(eye.z, eye.w);
	if (q.y > 0.0) { d = min(d, abs(q.x) - lane); }
	d = min(d, south - q.y);
	return d;
}

varying vec2 lp;
varying float gy;
varying float wall;
varying flat mat2 turn;

void vertex() {
	lp = VERTEX.xz;
	turn = mat2(MODEL_MATRIX[0].xz, MODEL_MATRIX[2].xz);
	vec2 gg = textureLod(height_tex, lp / size + 0.5, 0.0).rg;
	gy = gg.r;
	wall = gg.g;
	VERTEX.y = gy + 0.10;
}

void fragment() {
	float gust = texture(dust_tex, vec2(lp.x * 0.021 + 0.3, lp.y * 0.017 - TIME * speed * 0.013)).b;
	float x = lp.x + 1.1 * sin(lp.y * 0.21 - TIME * 0.8) + 2.2 * (gust - 0.5);
	float a = texture(dust_tex, vec2(x * 0.105, lp.y * 0.017 - TIME * speed * 0.017)).r;
	float b = texture(dust_tex, vec2(x * 0.150 + 0.3, lp.y * 0.042 - TIME * speed * 1.3 * 0.042)).g;
	float snake = smoothstep(0.46, 0.86, a * 0.62 + b * 0.38 + (gust - 0.5) * 0.28);
	float e = (abs(lp.x) - core) / (size.x * 0.5 - core) + (0.5 - a) * 0.5;
	float side = 1.0 - smoothstep(-0.3, 1.0, e);
	float gap = smoothstep(-2.6, 2.6, eye_out(turn * lp) + (a - 0.5) * 3.0) * strength;
	float ends = gap * smoothstep(0.0, 8.0, size.y * 0.5 - abs(lp.y));
	float low = 1.0 - smoothstep(0.9, 2.4, mix(gy, wall, 0.5));                 // không trườn lên mặt vách
	float dark = shade * (1.0 - smoothstep(-0.7, 0.6, e)) * ends * low;
	float sand = snake * 0.68 * side * ends * low;
	ALPHA = clamp(dark + sand * (1.0 - dark), 0.0, 0.95);
	ALBEDO = mix(col_shade.rgb, col_sand.rgb, clamp(sand / max(ALPHA, 0.001), 0.0, 1.0));
}
