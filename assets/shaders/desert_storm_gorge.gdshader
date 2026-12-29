// Mặt bão cát cuộn dưới vực khu 5 (`StormGorge`): bụi chạy vòng quanh tâm vực theo đường xoắn, nhiều lớp chồng nhau nhìn xiên thấy sâu dần.
// Sẫm hơn hẳn nền cát đi được, gợn sáng chỉ ở đỉnh các luồng → nhìn là biết không phải chỗ đứng.
shader_type spatial;
render_mode blend_mix, unshaded, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform sampler2D dust_tex : filter_linear_mipmap, repeat_enable;
uniform vec4 col_deep : source_color = vec4(0.27, 0.145, 0.09, 1.0);
uniform vec4 col_mid : source_color = vec4(0.54, 0.335, 0.195, 1.0);
uniform vec4 col_light : source_color = vec4(0.87, 0.63, 0.385, 1.0);
uniform float spin = 0.30;         // rad/s ở cách tâm 14 m, càng gần tâm càng nhanh
uniform float alpha = 1.0;
uniform float light = 1.0;         // lớp sương mỏng bên trên chỉ giữ các luồng sáng
uniform float phase = 0.0;
uniform float radius = 22.0;

varying vec3 lp;

float turn(float r) { return spin * TIME * mix(1.0, 1.9, smoothstep(16.0, 3.0, r)); }

vec2 dust(vec2 p, float k) {
	float r = max(length(p), 0.8);
	// xoắn: càng xa tâm góc càng trễ → các luồng cuộn vào giữa. Hai dãy bụi thay phiên nhau để vòng trong không bị kéo dãn mãi
	float a = atan(p.y, p.x) + 1.35 * log(r) + k * 1.7 + phase;
	vec2 o = vec2(0.0);
	float t = TIME * 0.05;
	for (int i = 0; i < 2; i++) {
		float c = fract(t + float(i) * 0.5);
		float w = 1.0 - abs(c * 2.0 - 1.0);
		float slip = (turn(r) / max(TIME, 0.001) - spin) * (c - 0.5) * 20.0;
		vec2 uv = vec2((a - spin * TIME - slip) / 6.2831853 * 2.0 + float(i) * 0.37, r * 0.082 + k * 0.31 + float(i) * 0.21);
		o += w * vec2(textureLod(dust_tex, uv, 2.6).r, textureLod(dust_tex, uv * vec2(2.0, 2.3) + 0.3, 3.0).g);
	}
	return o;
}

void vertex() {
	float r = length(VERTEX.xz);
	float a = atan(VERTEX.z, VERTEX.x);
	VERTEX.y += 0.34 * sin(a * 3.0 + r * 0.45 - TIME * 1.5 + phase * 3.0) + 0.22 * sin(a * 7.0 - r * 0.8 - TIME * 2.3);
	VERTEX.y -= 1.8 * smoothstep(9.0, 0.0, r);
	lp = VERTEX;
}

void fragment() {
	vec3 cam = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	vec3 dir = normalize(lp - cam);
	vec2 stride = dir.xz / max(-dir.y, 0.3) * 0.9;
	vec2 d0 = dust(lp.xz, 0.0);
	vec2 d1 = dust(lp.xz + stride, 0.45);
	float m0 = d0.x * 0.70 + d0.y * 0.30;
	float m1 = d1.x * 0.70 + d1.y * 0.30;
	float top = smoothstep(0.30, 0.74, m0);
	vec3 low = mix(col_deep.rgb, col_mid.rgb, smoothstep(0.16, 0.70, m1));
	vec3 high = mix(col_mid.rgb, col_light.rgb, smoothstep(0.46, 0.84, m0));
	float r = length(lp.xz);
	vec3 c = mix(low, high, top);
	c = mix(c, col_deep.rgb, 0.65 * smoothstep(8.0, 1.0, r));      // tâm xoáy sâu và tối
	ALBEDO = c;
	ALPHA = mix(top * smoothstep(0.45, 0.80, m0), 1.0, light) * alpha;
}
