// Hạt cát bay trong bão: mỗi bản MultiMesh là một đốm nhỏ mờ, cùng màu bụi, lao dọc gió (+Z) – chỉ để mắt thấy có hạt, không thành
// nét kẻ như mưa.
// INSTANCE_CUSTOM: x ngang 0..1 · y pha · z độ cao · w ngẫu nhiên
shader_type spatial;
render_mode blend_mix, unshaded, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform vec4 col_a : source_color = vec4(0.99, 0.88, 0.66, 1.0);
uniform vec4 col_b : source_color = vec4(0.58, 0.40, 0.24, 1.0);
uniform vec2 size = vec2(18.0, 48.0);
uniform float speed = 20.0;
uniform sampler2D height_tex : filter_linear, repeat_disable;
uniform float len = 0.30;
uniform float width = 0.045;
uniform float alpha = 0.5;
uniform vec3 foxy = vec3(0.0, -200.0, 0.0);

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

varying float fade;
varying flat vec3 tone;

float hash(float n) { return fract(sin(n * 127.1) * 43758.5453); }

vec3 path(vec4 c, float z) {
	float x = (c.x - 0.5) * size.x * 0.92 + 1.1 * sin(z * 0.23 - TIME * 1.4 + c.w * 6.0) + 0.35 * sin(z * 0.71 + c.w * 23.0);
	return vec3(x, 0.10 + 3.4 * c.z * c.z + 0.35 * sin(z * 0.8 + c.w * 40.0), z);
}

void vertex() {
	vec4 c = INSTANCE_CUSTOM;
	float k = 0.75 + 0.6 * hash(c.w * 3.0);
	float t = fract(c.y + TIME * speed * k / size.y);
	float l = len * (0.45 + 1.1 * hash(c.w * 7.0));
	float z = (t - 0.5) * size.y + (UV.x - 0.5) * l;
	vec3 a = (MODEL_MATRIX * vec4(path(c, z), 1.0)).xyz;
	vec3 b = (MODEL_MATRIX * vec4(path(c, z + 0.3), 1.0)).xyz;
	vec3 side = normalize(cross(normalize(b - a), normalize(CAMERA_POSITION_WORLD - a)));
	vec3 w = a + side * (UV.y - 0.5) * width * (0.6 + 0.9 * hash(c.w * 11.0));
	float edge = smoothstep(0.46, 0.18, abs(c.x - 0.5));
	fade = alpha * smoothstep(0.5, 0.38, abs(z) / size.y) * edge;
	fade *= smoothstep(-0.5, 2.5, eye_out(a.xz - MODEL_MATRIX[3].xz)) * strength;
	fade *= 1.0 - smoothstep(1.2, 3.2, textureLod(height_tex, vec2(path(c, z).x, z) / size + 0.5, 0.0).g);
	vec3 dir = normalize(w - CAMERA_POSITION_WORLD);
	vec3 to = foxy - CAMERA_POSITION_WORLD;
	fade *= mix(0.35, 1.0, smoothstep(0.8, 2.0, length(to - dir * dot(to, dir))));
	tone = mix(col_a.rgb, col_b.rgb, step(0.68, hash(c.w * 5.0)));
	VERTEX = (VIEW_MATRIX * vec4(w, 1.0)).xyz;
	MODELVIEW_MATRIX = mat4(1.0);
}

void fragment() {
	ALBEDO = tone;
	ALPHA = fade * smoothstep(0.0, 0.7, UV.x) * smoothstep(1.0, 0.55, UV.x) * smoothstep(0.5, 0.2, abs(UV.y - 0.5));
}
