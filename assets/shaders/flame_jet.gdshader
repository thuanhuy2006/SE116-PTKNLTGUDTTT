shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded, shadows_disabled, skip_vertex_transform, fog_disabled;

// Luồng lửa phụt (FlameJet): mỗi cụm lửa là một tấm quay về camera, đầu nhọn hướng theo chiều bay.
// VERTEX = điểm cuối đường bay (đã cắt theo vách), UV = góc tấm (x dọc chiều bay, y ngang),
// UV2.x = lớp: 0 vẽ cả cụm (viền đỏ), 1 chỉ vẽ phần nóng đè lên trên – các cụm hòa thành một khối, viền đỏ chỉ ở rìa luồng.
// COLOR = (hạt giống, lúc phun / stream, cỡ / 2 m, 1 = đập vào vách). Mọi chuyển động tính theo `jet_time`.

uniform float jet_time = 0.0;
uniform float stream = 0.45;
uniform float life = 0.5;
/// Miệng lò so với gốc (m)
uniform vec3 nozzle = vec3(0.0, 0.5, 0.0);
uniform vec3 core_color : source_color = vec3(1.0, 0.95, 0.62);
uniform vec3 mid_color : source_color = vec3(1.0, 0.58, 0.10);
uniform vec3 edge_color : source_color = vec3(0.92, 0.20, 0.03);
uniform vec3 smoke_color : source_color = vec3(0.20, 0.07, 0.04);
uniform float brightness = 1.4;

varying float v_age;
varying float v_seed;

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 345.45));
	p += dot(p, p + 34.345);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	v_seed = COLOR.r * 41.0;
	v_age = (jet_time - COLOR.g * stream) / life;
	float alive = step(0.0, v_age) * step(v_age, 1.0);
	float a = clamp(v_age, 0.0, 1.0);
	// Phóng nhanh lúc đầu, khựng dần về cuối tầm
	float s = 1.0 - pow(1.0 - a, 2.2);
	vec3 path = VERTEX - nozzle;
	vec3 local = nozzle + path * s;
	// Cuối tầm lửa bốc lên; đập vào vách thì táp ngược lên cao hơn
	local.y += a * a * (0.45 + 0.9 * COLOR.a) + sin(v_seed * 7.0 + jet_time * 11.0) * 0.10 * s;
	vec3 pos = (MODEL_MATRIX * vec4(local, 1.0)).xyz;
	float size = COLOR.b * 2.0 * mix(0.42, 1.0, s) * alive;
	float len = size * mix(1.75, 1.05, a);
	vec3 view_pos = (VIEW_MATRIX * vec4(pos, 1.0)).xyz;
	vec2 fly = (VIEW_MATRIX * vec4(path + vec3(0.0, a * 1.6, 0.0), 0.0)).xy;
	fly = length(fly) > 0.001 ? normalize(fly) : vec2(0.0, 1.0);
	vec2 side = vec2(-fly.y, fly.x);
	view_pos.xy += fly * (UV.x - 0.5) * len + side * (UV.y - 0.5) * size;
	VERTEX = view_pos;
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	float a = clamp(v_age, 0.0, 1.0);
	float x = UV.x;
	float y = (UV.y - 0.5) * 2.0;
	float n1 = vnoise(vec2(x * 2.2 - jet_time * 4.5 + v_seed, y * 1.7 + v_seed * 0.7));
	float n2 = vnoise(vec2(x * 5.4 - jet_time * 7.5, y * 4.1 - v_seed));
	float n = n1 * 0.62 + n2 * 0.38;
	y += (n1 - 0.5) * 0.8 * x;
	// Non: lưỡi lửa nhọn; già: cụm tròn xoáy
	float tongue = 0.80 * pow(max(1.0 - x, 0.0), 0.65) * sqrt(clamp(x * 4.5, 0.0, 1.0));
	float puff = 0.80 * sqrt(max(1.0 - pow((x - 0.5) * 2.1, 2.0), 0.0));
	float w = mix(tongue, puff, smoothstep(0.15, 0.75, a));
	float d = w - abs(y) + (n - 0.55) * mix(0.55, 1.25, a) - smoothstep(0.45, 1.0, a) * 0.62;
	d -= 0.7 * (smoothstep(0.82, 1.0, abs(UV.x - 0.5) * 2.0) + smoothstep(0.82, 1.0, abs(UV.y - 0.5) * 2.0));
	float body = smoothstep(0.0, 0.10, d);
	float cool = smoothstep(0.35, 1.0, a);
	float mid = smoothstep(0.14 + cool * 0.30, 0.28 + cool * 0.34, d);
	float core = smoothstep(0.34 + cool * 0.6, 0.52 + cool * 0.7, d);
	vec3 col = mix(mix(edge_color, smoke_color, smoothstep(0.72, 1.0, a)), mid_color, mid);
	col = mix(col, core_color, core);
	ALBEDO = col * mix(brightness, 1.0, cool);
	float alpha = body * mix(0.80, 0.97, mid);
	if (UV2.x > 0.5) {
		// Lớp nóng: mép mềm, cam → vàng
		float hot = smoothstep(0.10 + cool * 0.30, 0.42 + cool * 0.34, d);
		ALBEDO = mix(mid_color * vec3(1.0, 0.86, 0.9), core_color, core * 0.85) * mix(brightness, 1.0, cool);
		alpha = hot * 0.9;
	}
	ALPHA = alpha * (1.0 - smoothstep(0.82, 1.0, a));
}
