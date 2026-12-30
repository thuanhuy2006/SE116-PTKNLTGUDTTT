// Nhà đá cổ chìm trong cát (khu hầm cuối): đá xây ảnh thật, phủ lớp vữa đất đã bong từng mảng, chân tường và mặt nằm bám cát.
// Màu đỉnh là dữ liệu: R = còn bao nhiêu vữa · G = sáng tối · B = loại (0 đá / vữa, ~0,5 gỗ, 1 lỗ tối, ~0,25 nền mái đất nện)
shader_type spatial;

uniform sampler2D brick_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D brick_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D earth_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec4 brick_tint : source_color = vec4(1.12, 0.84, 0.66, 1.0);
uniform vec4 plaster_tint : source_color = vec4(1.02, 0.80, 0.72, 1.0);
uniform vec4 dust_tint : source_color = vec4(1.08, 0.80, 0.66, 1.0);
uniform float brick_size = 3.4;
uniform float dust_top = 1.3;          // cát bám chân tường tới độ cao này (thế giới)

varying vec3 lp;
varying vec3 ln;
varying float wy;

void vertex() {
	lp = VERTEX + MODEL_MATRIX[3].xyz * vec3(0.37, 0.0, 0.61);      // mỗi nhà một chỗ vân khác nhau
	ln = NORMAL;
	wy = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
}

void fragment() {
	vec3 k = pow(COLOR.rgb, vec3(1.0 / 2.2));
	vec3 a = abs(ln);
	vec2 uv;
	vec3 t;
	vec3 b;
	if (a.y > 0.6) { uv = lp.xz; t = vec3(1.0, 0.0, 0.0); b = vec3(0.0, 0.0, 1.0); }
	else if (a.x > a.z) { uv = vec2(lp.z, -lp.y); t = vec3(0.0, 0.0, 1.0); b = vec3(0.0, -1.0, 0.0); }
	else { uv = vec2(lp.x, -lp.y); t = vec3(1.0, 0.0, 0.0); b = vec3(0.0, -1.0, 0.0); }
	float n1 = texture(noise_tex, uv * 0.060).r;
	float n2 = texture(noise_tex, uv * 0.24 + 0.37).r;
	float n3 = texture(noise_tex, uv * vec2(0.42, 0.07) + 0.71).r;
	vec3 brick = texture(brick_tex, uv / brick_size).rgb * brick_tint.rgb;
	vec3 bn = texture(brick_normal, uv / brick_size).rgb * 2.0 - 1.0;
	vec3 earth = texture(earth_tex, uv * 0.21).rgb;
	// vữa bong: mép có gờ tối vì lớp vữa dày hơn đá
	float m = n1 * 0.62 + n2 * 0.38;
	float edge = mix(0.20, 0.78, k.r);
	float pl = smoothstep(edge + 0.012, edge - 0.012, m) * step(0.02, k.r);
	float lip = smoothstep(edge + 0.05, edge, m) * (1.0 - pl) * step(0.02, k.r);
	vec3 plaster = earth * plaster_tint.rgb * (0.80 + 0.30 * n2) * (0.86 + 0.24 * n3);
	vec3 col = mix(brick * (1.0 - 0.45 * lip), plaster, pl);
	float bump = 1.1 * (1.0 - pl);
	float type = k.b;
	if (type > 0.16 && type < 0.36) {        // mái đất nện: đất sẫm, chỗ mòn lộ đá, cát loang
		float worn = smoothstep(0.66, 0.70, m);
		col = mix(earth * vec3(0.80, 0.63, 0.54) * (0.80 + 0.26 * n2), brick * 0.84, worn);
		bump = 0.9 * worn;
	} else if (type >= 0.36 && type < 0.75) {        // gỗ khô
		float g = texture(noise_tex, vec2(dot(lp, vec3(1.7, 1.1, 0.05)), dot(lp, vec3(0.05, 0.2, 0.10)))).r;
		col = mix(vec3(0.20, 0.135, 0.09), vec3(0.42, 0.31, 0.215), g);
		bump = 0.0;
	} else if (type >= 0.75) {
		col = vec3(0.012, 0.009, 0.008);
		bump = 0.0;
	}
	if (type < 0.75) {
		float foot = smoothstep(dust_top, dust_top - 1.2, wy + (n1 - 0.5) * 1.4);
		float lie = smoothstep(0.55, 0.9, ln.y) * smoothstep(0.30, 0.95, n2 * 0.4 + n1 * 0.6) * 0.62;
		vec3 dust = earth * dust_tint.rgb;
		col = mix(col, dust * 0.86, clamp(max(foot * 0.72, lie), 0.0, 1.0));
		col *= mix(0.45, 1.12, k.g);
	}
	ALBEDO = col;
	NORMAL = normalize(MODEL_NORMAL_MATRIX * normalize(ln + (t * bn.x + b * bn.y) * bump));
	NORMAL = normalize((VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz) * (FRONT_FACING ? 1.0 : -1.0);
	ROUGHNESS = 0.95;
	SPECULAR = 0.12;
}
