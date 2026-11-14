// Vỏ rễ cây (RootMesh: rễ vòm RootKnot, gân rễ RootNetwork) – cùng kiểu tô cel-shading với bushwall.gdshader:
// thớ gỗ dọc sợi (vàng nâu → nâu sẫm), rêu xanh trên mặt trên (COLOR.g + pháp tuyến hướng lên + nhiễu theo vị trí),
// `wither` 0..1 làm rễ khô sẫm, bạc màu (rễ bị chém đứt).
shader_type spatial;
render_mode specular_disabled;

uniform vec4 bark_light : source_color = vec4(0.66, 0.6, 0.32, 1.0);
uniform vec4 bark_dark : source_color = vec4(0.3, 0.24, 0.11, 1.0);
uniform vec4 moss_color : source_color = vec4(0.35, 0.68, 0.16, 1.0);
uniform vec4 moss_shade : source_color = vec4(0.1, 0.32, 0.1, 1.0);
uniform float moss_amount : hint_range(0.0, 1.0) = 0.47;
uniform float wither : hint_range(0.0, 1.0) = 0.0;
uniform float light_steps = 3.0;
uniform float rim_strength = 0.25;

varying vec3 v_world;
varying float v_up;

float hash(vec3 p) {
	return fract(sin(dot(p, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
}

float vnoise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y);
	float b = mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y);
	return mix(a, b, f.z);
}

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_up = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz).y;
}

void fragment() {
	// Thớ gỗ chạy dọc sợi rễ (UV.y = quãng đường dọc sợi, UV.x = vòng quanh sợi)
	float grain = sin(UV.x * 6.2832 * 3.0 + UV.y * 1.3 + COLOR.r * 6.0) * 0.5 + 0.5;
	grain = smoothstep(0.25, 0.85, grain);
	vec3 bark = mix(bark_dark.rgb, bark_light.rgb, grain * 0.75 + COLOR.r * 0.25);
	// Rêu: theo mặt nạ đỉnh + mặt hướng lên + mảng nhiễu
	float n = vnoise(v_world * 1.7) * 0.6 + vnoise(v_world * 4.3) * 0.4;
	float m = COLOR.g * 0.5 + v_up * 0.2 + (n - 0.5) * 1.1;
	float moss = smoothstep(1.0 - moss_amount, 1.15 - moss_amount, m);
	vec3 moss_col = mix(moss_shade.rgb, moss_color.rgb, clamp(v_up * 0.6 + n * 0.6, 0.0, 1.0));
	vec3 col = mix(bark, moss_col, moss);
	// Khô héo: bạc màu + sẫm lại
	float gray = dot(col, vec3(0.299, 0.587, 0.114));
	col = mix(col, vec3(gray) * vec3(0.62, 0.56, 0.5), wither);
	ALBEDO = col;
	ROUGHNESS = 0.95;
	SPECULAR = 0.0;
}

void light() {
	float steps = max(light_steps, 1.0);
	float diffuse = max(dot(NORMAL, LIGHT), 0.0);
	diffuse = ceil(diffuse * steps) / steps;
	DIFFUSE_LIGHT += diffuse * LIGHT_COLOR * ATTENUATION / PI;
	float rim = 1.0 - max(dot(NORMAL, VIEW), 0.0);
	rim = floor(clamp(rim, 0.0, 1.0) * steps) / steps;
	DIFFUSE_LIGHT += rim * rim * rim_strength * LIGHT_COLOR * ATTENUATION / PI;
}
