// Cỏ đầm rải bằng SwampScatter (MultiMesh): như grass_wind.gdshader (màu từ vertex color, lay theo gió global)
// + làm úa: bớt bão hòa `desat`, nhân `tint`; màu từng bản (instance color) nhân sẵn vào COLOR.
shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;

global uniform vec3 wind_direction;
global uniform sampler2D wind_noise;
global uniform float wind_scale;
global uniform float wind_speed;
global uniform float wind_strength;

uniform float sway = 0.8;
uniform float normal_up = 0.7;
uniform float desat = 0.45;
uniform vec4 tint : source_color = vec4(1.0, 0.96, 0.7, 1.0);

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
	vec3 c = COLOR.rgb;
	float l = dot(c, vec3(0.3, 0.55, 0.15));
	ALBEDO = mix(c, vec3(l), desat) * tint.rgb;
	ROUGHNESS = 1.0;
}
