// Hoa Cây Trăng: mỗi tấm vuông quay về camera mang một đống cánh hoa anh đào rời (ảnh 2 × 2 ô, tools/build_moon_blossom_art.py), tự sáng (không tính đèn). Mesh: tools/moon_tree_builder.gd
//   bloom 0..1: hoa nở lan từ thân ra đầu cành (UV2.x = thứ tự), mỗi nhúm nảy quá cỡ rồi về
//   sáng tối theo khối tán (COLOR.r, tính sẵn): trong / dưới tím lam, mép trên kem hồng
//   eye_from → eye_to: đoạn thẳng camera – Foxy; hoa nằm sát đoạn này rẽ ra (thu nhỏ) để không che Foxy
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

uniform float bloom = 0.0;
uniform vec3 light : source_color = vec3(1.0, 0.95, 0.9);
uniform vec3 mid : source_color = vec3(0.70, 0.55, 0.98);
uniform vec3 dark : source_color = vec3(0.20, 0.17, 0.52);
uniform vec3 blush : source_color = vec3(1.0, 0.74, 0.88);
uniform sampler2D atlas : source_color, filter_linear_mipmap;
uniform vec3 eye_from = vec3(0.0, -999.0, 0.0);
uniform vec3 eye_to = vec3(0.0, -998.0, 0.0);
varying vec3 v_col;
varying vec2 v_uv;

void vertex() {
	float t = clamp((bloom * 1.35 - UV2.x) / 0.35, 0.0, 1.0);
	float s = t * (1.0 + 2.2 * (1.0 - t) * t);
	vec3 c = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 ab = eye_to - eye_from;
	float k = clamp(dot(c - eye_from, ab) / max(dot(ab, ab), 0.001), 0.0, 1.0);
	s *= smoothstep(2.6, 4.6, distance(c, eye_from + ab * k));
	float ph = COLOR.b * 6.28;
	c += vec3(sin(TIME * 0.8 + ph + c.x * 0.3), 0.0, cos(TIME * 0.7 + ph)) * 0.06;
	vec2 q = (UV - 0.5) * UV2.y * 2.0 * s * length(MODEL_MATRIX[1].xyz);
	float a = (COLOR.b - 0.5) * 1.6 + 0.08 * sin(TIME * 1.1 + ph);
	q = vec2(q.x * cos(a) - q.y * sin(a), q.x * sin(a) + q.y * cos(a));
	c += INV_VIEW_MATRIX[0].xyz * q.x + INV_VIEW_MATRIX[1].xyz * q.y;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(c, 1.0)).xyz;
	float i = floor(COLOR.a * 3.0 + 0.5);
	v_uv = (vec2(UV.x, 1.0 - UV.y) + vec2(mod(i, 2.0), floor(i / 2.0))) * 0.5;
	vec3 hi = mix(light, blush, COLOR.g * 0.55);
	v_col = mix(mix(dark, mid, smoothstep(0.2, 0.62, COLOR.r)), hi, smoothstep(0.62, 0.93, COLOR.r));
	v_col *= 1.28 * (1.0 + 0.8 * (1.0 - t));      // vừa bung ra thì chói rồi dịu lại
}

void fragment() {
	vec4 t = texture(atlas, v_uv);
	ALBEDO = v_col * t.rgb;
	ALPHA = t.a;
	ALPHA_SCISSOR_THRESHOLD = 0.45;
}
