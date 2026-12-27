// Bóng ảo giác lướt trong sương khi Foxy hết ánh sáng quá lâu (map Rừng đêm) – chỉ để nhìn, không va chạm, không phải quái.
// Tấm đứng quay về camera, vẽ SAU sương: bóng người gù loang như khói, hai mắt lờ mờ. `fade` 0..1 = độ hiện.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform float fade = 0.0;
uniform float seed = 0.0;
uniform float lean = 0.0;   // −1..1: vệt khói kéo ngược hướng lướt
uniform vec4 body : source_color = vec4(0.02, 0.015, 0.05, 1.0);
uniform vec4 eye : source_color = vec4(0.72, 0.8, 1.0, 1.0);

void vertex() {
	vec3 c = MODEL_MATRIX[3].xyz;
	vec4 v = VIEW_MATRIX * vec4(c, 1.0);
	v.xy += VERTEX.xy * vec2(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz));
	POSITION = PROJECTION_MATRIX * v;
}

void fragment() {
	vec2 p = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y * 2.0);   // y hướng lên
	float t = TIME + seed * 7.0;
	p.x += 0.10 * sin(p.y * 5.0 + t * 2.3) * (0.6 - p.y * 0.4) + 0.05 * sin(p.y * 13.0 - t * 3.1);
	p.x += lean * 0.35 * max(0.0, 0.3 - p.y);                                    // phần dưới kéo lê phía sau
	float head = length((p - vec2(0.0, 0.52)) / vec2(0.24, 0.27));
	float shoulder = length((p - vec2(0.0, 0.02)) / vec2(0.44, 0.44));
	float tail = length((p - vec2(0.0, -0.5)) / vec2(0.32, 0.55));
	float d = min(min(head, shoulder), tail);
	float a = 1.0 - smoothstep(0.55, 1.12, d);
	a *= smoothstep(-0.98, -0.35, p.y);                                            // chân tan vào sương
	vec2 e = vec2(abs(p.x) - 0.09, p.y - 0.54);
	float eyes = exp(-dot(e, e) * 900.0) + 0.35 * exp(-dot(e, e) * 160.0);
	eyes *= 0.75 + 0.25 * sin(t * 9.0);
	ALBEDO = mix(body.rgb, eye.rgb, clamp(eyes, 0.0, 1.0));
	ALPHA = clamp(a * 0.72 + eyes * 0.9, 0.0, 1.0) * fade;
}
