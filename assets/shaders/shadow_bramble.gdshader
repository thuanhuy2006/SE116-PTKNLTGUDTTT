// Gai bóng tối (ShadowBramble): thân gai màu đỉnh, rãnh xoắn (COLOR.a) phát sáng tím thở chậm.
// `wither` 0..1: ánh đèn thiêu từ chân lên ngọn – sau lưng đường cháy là than nguội, ngay đường cháy rực cam.
shader_type spatial;
render_mode cull_disabled, specular_disabled;

uniform float wither = 0.0;
uniform float hit = 0.0;
uniform float near = 0.0;      // Foxy mang ánh sáng lại gần: rãnh tím co cụm, nhấp nháy sợ hãi
uniform vec4 vein : source_color = vec4(0.6, 0.2, 1.0, 1.0);
uniform vec4 ember : source_color = vec4(1.0, 0.45, 0.1, 1.0);

varying vec3 lp;

void vertex() {
	lp = VERTEX;
	VERTEX.x += sin(TIME * 0.9 + VERTEX.y * 0.8 + MODEL_MATRIX[3].x) * 0.035 * max(VERTEX.y - 0.8, 0.0);
}

void fragment() {
	float n = sin(lp.x * 7.0 + lp.y * 3.0) * 0.12 + sin(lp.z * 11.0 - lp.y * 5.0) * 0.08;
	float front = wither * 1.45 * 5.0;
	float d = front - lp.y - n * 2.0 - 0.6;              // > 0: đã cháy qua
	float burnt = wither <= 0.001 ? 0.0 : smoothstep(-0.05, 0.35, d);
	float line = wither <= 0.001 ? 0.0 : exp(-abs(d) * 3.2) * (1.0 - smoothstep(0.85, 1.0, wither));
	vec3 base = COLOR.rgb;
	ALBEDO = mix(base * 1.25, vec3(0.03, 0.026, 0.025), burnt);
	ROUGHNESS = 0.85;
	float breathe = 0.75 + 0.25 * sin(TIME * 1.6 + lp.y * 1.3 + MODEL_MATRIX[3].x * 0.7);
	breathe = mix(breathe, 0.55 + 0.45 * sin(TIME * 13.0 + lp.y * 4.0), near * 0.7);
	float rim = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 3.0);
	vec3 glow = vein.rgb * (pow(COLOR.a, 1.7) * (1.6 + 2.0 * hit) * breathe + rim * 0.1 + hit * 0.12) * (1.0 - burnt);
	glow += ember.rgb * line * 2.2;
	glow += ember.rgb * COLOR.a * burnt * 0.5 * (1.0 - smoothstep(0.8, 1.0, wither));      // than hồng còn âm ỉ trong rãnh
	EMISSION = glow;
}
