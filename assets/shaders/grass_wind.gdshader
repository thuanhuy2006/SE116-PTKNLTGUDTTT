// Cỏ / hoa dại / bụi lá dựng bằng tools/build_forest_props.gd: màu lấy từ vertex color,
// lay theo gió dùng shader global wind_* của project (Project Settings → Shader Globals).
// UV.y = 0 ở gốc, 1 ở ngọn: gốc đứng yên, ngọn lay mạnh nhất.
shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;

global uniform vec3 wind_direction;
global uniform sampler2D wind_noise;
global uniform float wind_scale;
global uniform float wind_speed;
global uniform float wind_strength;

// Hệ số lay riêng của vật liệu (0 = đứng yên)
uniform float sway = 1.0;
// Kéo pháp tuyến hướng lên → cỏ sáng đều, không bị sọc tối theo từng lá
uniform float normal_up = 0.7;
uniform float brightness = 1.0;

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 dir = normalize(wind_direction.xz + vec2(0.0001));
	float n = texture(wind_noise, wp.xz * wind_scale + dir * TIME * wind_speed).r;
	float w = UV.y * UV.y * wind_strength * sway * (n - 0.35);
	VERTEX.xz += dir * w * 0.6;
	VERTEX.y -= abs(w) * 0.15;
	NORMAL = normalize(mix(NORMAL, vec3(0.0, 1.0, 0.0), normal_up));
}

void fragment() {
	ALBEDO = COLOR.rgb * brightness;
	ROUGHNESS = 1.0;
}
