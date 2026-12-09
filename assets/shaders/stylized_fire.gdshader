shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded, shadows_disabled, skip_vertex_transform, fog_disabled;

// Ngọn lửa đứng (StylizedFire): mỗi lưỡi lửa là một tấm quay về phía camera.
// VERTEX = chân lưỡi lửa, UV = góc tấm (x ngang, y 0 chân → 1 ngọn), UV2 = rộng / cao (m), COLOR.r = hạt giống.

uniform vec3 core_color : source_color = vec3(1.0, 0.93, 0.55);
uniform vec3 mid_color : source_color = vec3(1.0, 0.58, 0.10);
uniform vec3 edge_color : source_color = vec3(0.90, 0.20, 0.03);
uniform float brightness = 1.35;
uniform float speed = 1.0;
/// Gió xô ngọn lửa (mét, trục thế giới) – gốc đứng yên, ngọn lệch nhiều nhất
uniform vec3 lean = vec3(0.0);
uniform float phase = 0.0;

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
	v_seed = COLOR.r * 37.0 + phase;
	vec3 base = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float sx = length(MODEL_MATRIX[0].xyz);
	float sy = length(MODEL_MATRIX[1].xyz);
	vec3 right = INV_VIEW_MATRIX[0].xyz;
	// Ngả bớt về phía camera để nhìn từ trên xuống ngọn lửa không bị lùn
	vec3 up = normalize(mix(vec3(0.0, 1.0, 0.0), INV_VIEW_MATRIX[1].xyz, 0.45));
	float t = TIME * speed;
	float pulse = 1.0 + 0.10 * sin(t * 7.3 + v_seed) + 0.06 * sin(t * 12.7 + v_seed * 1.7);
	float sway = (sin(t * 3.1 + v_seed) * 0.10 + sin(t * 5.9 + v_seed * 2.3) * 0.05) * UV.y * UV.y;
	vec3 pos = base + right * ((UV.x - 0.5) * UV2.x * sx + sway * UV2.y * sx)
		+ up * (UV.y * UV2.y * sy * pulse) + lean * UV.y * UV.y;
	VERTEX = (VIEW_MATRIX * vec4(pos, 1.0)).xyz;
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	// Ngọn kết thúc ở 87% chiều cao tấm – chừa chỗ cho lưỡi lửa vươn lên mà không chạm mép
	float y = UV.y * 1.15;
	float x = (UV.x - 0.5) * 2.0;
	float t = TIME * speed;
	float n1 = vnoise(vec2(x * 1.7 + v_seed, y * 2.4 - t * 2.3));
	float n2 = vnoise(vec2(x * 3.9 - v_seed, y * 5.2 - t * 3.9));
	float n = n1 * 0.66 + n2 * 0.34;
	// Uốn lượn mạnh dần về phía ngọn
	x += (n1 - 0.5) * 0.95 * y;
	// Dáng giọt lửa: phình ở 1/4 dưới, nhọn dần lên ngọn
	float w = 0.84 * pow(max(1.0 - y, 0.0), 0.75) * sqrt(clamp(y * 5.0 + 0.16, 0.0, 1.0));
	float d = w - abs(x) - max(y - 0.92, 0.0) * 2.2 + (n - 0.55) * (0.22 + 0.62 * y);
	// Tắt dần ở mép tấm – không để ngọn bị cắt phẳng
	d -= 0.7 * (smoothstep(0.93, 1.0, UV.y) + smoothstep(0.86, 1.0, abs(UV.x - 0.5) * 2.0));
	float body = smoothstep(0.02, 0.09, d);
	float mid = smoothstep(0.16, 0.26, d);
	float core = smoothstep(0.36, 0.50, d + (0.25 - y) * 0.22);
	vec3 col = mix(edge_color, mid_color, mid);
	col = mix(col, core_color, core);
	ALBEDO = col * brightness;
	ALPHA = body * mix(0.82, 1.0, mid) * smoothstep(0.0, 0.07, y);
}
