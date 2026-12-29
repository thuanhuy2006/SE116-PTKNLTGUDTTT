// Hạt cát bắn theo quỹ đạo ném thật (đài phun: vọt lên rồi rơi rào quanh hố; dòng rơi: rơi từ trần). Mỗi bản MultiMesh là một vệt
// mảnh nằm dọc hướng bay. INSTANCE_CUSTOM: x góc · y pha · z, w ngẫu nhiên
shader_type spatial;
render_mode blend_mix, unshaded, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform vec4 col_a : source_color = vec4(0.98, 0.84, 0.58, 1.0);
uniform vec4 col_b : source_color = vec4(0.84, 0.61, 0.35, 1.0);
uniform vec4 col_c : source_color = vec4(0.66, 0.45, 0.25, 1.0);
uniform vec3 tint : source_color = vec3(1.0);
uniform vec2 up = vec2(6.0, 12.0);        // vận tốc đứng lúc bắn (m/s)
uniform vec2 out_speed = vec2(0.3, 2.2);  // vận tốc ngang tỏa ra
uniform float start_r = 0.8;
uniform float start_y = 0.0;              // rơi từ độ cao này
uniform vec3 drift = vec3(0.0);           // gió thổi cả đám hạt (m/s)
uniform float g = 15.0;
uniform float len = 0.05;                // độ dài vệt = tốc độ × len + bề rộng
uniform float width = 0.055;
uniform float alpha = 0.95;
uniform float grow = 1.0;
uniform float gate = 1.0;
uniform vec3 foxy = vec3(0.0, -200.0, 0.0);

varying float fade;
varying flat vec3 tone;

float hash(float n) { return fract(sin(n * 127.1) * 43758.5453); }

void vertex() {
	vec4 c = INSTANCE_CUSTOM;
	float mid = c.z * c.z;                                         // phần lớn hạt gần trục, ít hạt văng xa
	float v0 = mix(up.y, up.x, clamp(mid * 0.75 + 0.45 * hash(c.w * 3.0), 0.0, 1.0)) * sqrt(max(grow, 0.01));
	float life = (v0 + sqrt(v0 * v0 + 2.0 * g * start_y)) / g;
	float t = fract(c.y + TIME / max(life, 0.1)) * life;
	vec2 d = vec2(cos(c.x * TAU), sin(c.x * TAU));
	float vr = mix(out_speed.x, out_speed.y, mid);
	vec3 vel = vec3(d.x * vr, v0 - g * t, d.y * vr) + drift;
	vec3 p = vec3(d.x, 0.0, d.y) * (start_r * sqrt(hash(c.w * 9.0)) + vr * t) + vec3(0.0, start_y + v0 * t - 0.5 * g * t * t, 0.0) + drift * t;
	vec3 a = (MODEL_MATRIX * vec4(p, 1.0)).xyz;
	vec3 fwd = normalize(vel + vec3(0.001));
	vec3 side = normalize(cross(fwd, normalize(CAMERA_POSITION_WORLD - a)));
	float wd = width * (0.55 + 0.9 * hash(c.w * 13.0));
	vec3 w = a + fwd * (UV.x - 0.5) * (length(vel) * len + wd) + side * (UV.y - 0.5) * wd;
	fade = alpha * gate * smoothstep(0.0, 0.08, t / life) * smoothstep(1.0, 0.86, t / life);
	vec3 dir = normalize(w - CAMERA_POSITION_WORLD);
	vec3 to = foxy - CAMERA_POSITION_WORLD;
	fade *= mix(0.25, 1.0, smoothstep(0.4, 1.1, length(to - dir * dot(to, dir))));
	float k = hash(c.w * 5.0);
	tone = (k < 0.45 ? col_a.rgb : (k < 0.86 ? col_b.rgb : col_c.rgb)) * tint;
	VERTEX = (VIEW_MATRIX * vec4(w, 1.0)).xyz;
	MODELVIEW_MATRIX = mat4(1.0);
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	ALBEDO = tone;
	ALPHA = fade * smoothstep(1.0, 0.35, abs(q.y)) * smoothstep(1.0, 0.5, abs(q.x));
}
