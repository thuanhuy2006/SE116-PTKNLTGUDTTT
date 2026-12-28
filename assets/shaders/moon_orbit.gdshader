// Cánh hoa Cây Trăng bay cùng đàn đom đóm của Foxy (FireflySwarm, sau khi nhận ánh trăng) – 1 MultiMesh, bay hoàn toàn trong shader.
// INSTANCE_CUSTOM: r = tốc độ / bán kính, g = pha, b = độ cao, a = còn chừng này ánh sáng (0..1) thì cánh này tắt
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

uniform float amount = 0.0;      // ánh sáng còn lại 0..1
uniform vec3 cool : source_color = vec3(0.88, 0.78, 1.0);
uniform vec3 warm : source_color = vec3(1.0, 0.94, 0.97);
uniform sampler2D tex : source_color, filter_linear_mipmap;
varying vec3 v_col;

void vertex() {
	float g = INSTANCE_CUSTOM.g * 6.28318;
	float ang = TIME * mix(0.55, 1.0, INSTANCE_CUSTOM.r) + g;
	float rr = mix(1.05, 2.1, fract(INSTANCE_CUSTOM.r * 7.3)) + 0.2 * sin(TIME * 0.8 + g * 3.0);
	vec3 at = vec3(cos(ang) * rr, 0.45 + 1.6 * INSTANCE_CUSTOM.b + 0.22 * sin(TIME * 1.4 + g * 2.0), sin(ang) * rr);
	float on = smoothstep(INSTANCE_CUSTOM.a - 0.12, INSTANCE_CUSTOM.a, amount);
	vec3 ax = normalize(vec3(sin(g), 0.7, cos(g)));
	float sp = TIME * 1.7 + g;
	vec3 v = VERTEX * cos(sp) + cross(ax, VERTEX) * sin(sp) + ax * dot(ax, VERTEX) * (1.0 - cos(sp));
	VERTEX = at + v * on;
	v_col = mix(cool, warm, INSTANCE_CUSTOM.b);
}

void fragment() {
	vec4 t = texture(tex, UV);
	ALBEDO = v_col * t.rgb;
	ALPHA = t.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
}
