// Bụi mỏng tỏa quanh một tâm (miệng hố, chỗ đáp đất, chân cột / chân lốc): mỗi bản MultiMesh là một mảng bụi mờ mép tan hẳn,
// không có bóng khối. Tuổi chạy theo TIME (`loop`) hoặc `clock` 0..1 (nổ một lần).
// INSTANCE_CUSTOM: x góc 0..1 · y pha 0..1 · z ngẫu nhiên · w kiểu
shader_type spatial;
render_mode blend_mix, unshaded, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform sampler2D flow_tex : filter_linear_mipmap, repeat_enable;
uniform vec4 col_light : source_color = vec4(0.97, 0.83, 0.58, 1.0);
uniform vec4 col_dark : source_color = vec4(0.80, 0.59, 0.36, 1.0);
uniform vec3 tint : source_color = vec3(1.0);
uniform bool loop = true;
uniform float period = 1.0;
uniform float clock = 0.0;
uniform vec2 radius = vec2(0.5, 1.6);     // đầu → cuối đời
uniform vec2 rise = vec2(0.0, 0.5);
uniform vec2 puff = vec2(0.7, 1.8);       // cỡ đầu → cuối đời
uniform vec3 drift = vec3(0.0);           // gió thổi cả đám bụi (m/s)
uniform float swirl = 0.0;                // số vòng quấn quanh tâm trong một đời
uniform float alpha = 0.5;
uniform float gate = 1.0;                 // 0..1 tắt dần cả cụm
uniform vec2 ground = vec2(-0.1, 0.6);    // độ cao (so với gốc) bụi tan hết → hiện đủ: không lộ đường cắt với mặt đất
uniform vec3 foxy = vec3(0.0, -200.0, 0.0);

varying float fade;
varying float high;
varying flat vec2 seed;

float hash(float n) { return fract(sin(n * 127.1) * 43758.5453); }

void vertex() {
	vec4 c = INSTANCE_CUSTOM;
	float t = loop ? fract(c.y + TIME / period) : clamp((clock - c.y * 0.15) / 0.85, 0.0, 1.0);
	float e = 1.0 - (1.0 - t) * (1.0 - t);
	float ang = (c.x + t * swirl) * TAU;
	float r = mix(radius.x, radius.y, e) * (0.75 + 0.5 * c.z);
	vec3 p = vec3(cos(ang) * r, mix(rise.x, rise.y, t), sin(ang) * r) + drift * t * period;
	float s = mix(puff.x, puff.y, e) * (0.8 + 0.4 * hash(c.w * 4.0)) * 1.5;
	fade = alpha * gate * smoothstep(0.0, 0.15, t) * (1.0 - smoothstep(0.25, 1.0, t));
	vec3 w = (MODEL_MATRIX * vec4(p, 1.0)).xyz;
	vec3 dir = normalize(w - CAMERA_POSITION_WORLD);
	vec3 to = foxy - CAMERA_POSITION_WORLD;
	fade *= mix(0.4, 1.0, smoothstep(0.5, 1.6, length(to - dir * dot(to, dir))));
	w += INV_VIEW_MATRIX[0].xyz * VERTEX.x * s * 1.25 + INV_VIEW_MATRIX[1].xyz * VERTEX.y * s;
	high = w.y - MODEL_MATRIX[3].y;
	seed = vec2(c.x * 7.0, c.w * 5.0);
	VERTEX = (VIEW_MATRIX * vec4(w, 1.0)).xyz;
	MODELVIEW_MATRIX = mat4(1.0);
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float body = clamp(1.0 - dot(q, q), 0.0, 1.0);
	float n = texture(flow_tex, UV.yx * vec2(0.30, 0.17) + seed + vec2(0.0, TIME * 0.05)).r;
	float a = body * body * smoothstep(0.05, 0.95, n * 0.7 + body * 0.55);
	ALBEDO = mix(col_dark.rgb, col_light.rgb, clamp(0.25 + n * 0.75, 0.0, 1.0)) * tint;
	ALPHA = a * fade * smoothstep(ground.x, ground.y, high);
}
