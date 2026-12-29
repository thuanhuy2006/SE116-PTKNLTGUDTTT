// Cục cát văng khỏi cột cát theo quỹ đạo ném thật (thay cho hàng trăm vệt hạt mảnh): khối low-poly hơi thuôn theo hướng bay.
// INSTANCE_CUSTOM: x góc · y pha · z cỡ · w ngẫu nhiên
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled, fog_disabled;

uniform vec4 col_a : source_color = vec4(0.90, 0.71, 0.44, 1.0);
uniform vec4 col_b : source_color = vec4(0.68, 0.47, 0.28, 1.0);
uniform vec3 tint : source_color = vec3(1.0);
uniform vec2 up = vec2(4.0, 9.0);
uniform vec2 out_speed = vec2(0.6, 2.4);
uniform float start_r = 0.8;
uniform float start_y = 0.0;
uniform float g = 15.0;
uniform vec2 size = vec2(0.05, 0.17);
uniform float grow = 1.0;
uniform float gate = 1.0;

varying vec3 wpos;
varying flat vec3 tone;

float hash(float n) { return fract(sin(n * 127.1) * 43758.5453); }

void vertex() {
	vec4 c = INSTANCE_CUSTOM;
	float v0 = mix(up.x, up.y, hash(c.w * 3.0)) * sqrt(max(grow, 0.01));
	float life = (v0 + sqrt(max(v0 * v0 + 2.0 * g * start_y, 0.0))) / g;
	float s = fract(c.y + TIME / max(life, 0.15));
	float t = s * life;
	vec2 d = vec2(cos(c.x * TAU), sin(c.x * TAU));
	float vr = mix(out_speed.x, out_speed.y, c.w);
	vec3 vel = vec3(d.x * vr, v0 - g * t, d.y * vr);
	vec3 p = vec3(d.x, 0.0, d.y) * (start_r * (0.4 + 0.6 * hash(c.w * 9.0)) + vr * t) + vec3(0.0, start_y + v0 * t - 0.5 * g * t * t, 0.0);
	vec3 y = normalize(vel);
	vec3 x = normalize(cross(y, vec3(0.31, 0.2, 0.93)));
	vec3 z = cross(x, y);
	float sz = mix(size.x, size.y, c.z * c.z) * gate * smoothstep(0.0, 0.12, s) * smoothstep(1.0, 0.85, s);
	vec3 q = VERTEX * sz * vec3(1.0, 1.0 + 0.09 * length(vel), 1.0);
	wpos = (MODEL_MATRIX * vec4(p + x * q.x + y * q.y + z * q.z, 1.0)).xyz;
	tone = mix(col_a.rgb, col_b.rgb, hash(c.w * 5.0)) * tint;
	VERTEX = (VIEW_MATRIX * vec4(wpos, 1.0)).xyz;
	MODELVIEW_MATRIX = mat4(1.0);
}

void fragment() {
	vec3 n = normalize(cross(dFdx(wpos), dFdy(wpos)));
	n *= sign(dot(n, CAMERA_POSITION_WORLD - wpos));
	ALBEDO = tone * (0.76 + 0.36 * clamp(dot(n, normalize(vec3(-0.5, 0.75, 0.45))), 0.0, 1.0));
}
