// Viền sáng nhẹ cho vật tương tác được khi Foxy đứng gần (InteractHighlight gắn vào material_overlay).
// Cộng màu (blend_add): sáng ở viền (fresnel) + phủ nhẹ toàn thân, nhấp nháy chậm.
// Vật có lay gió (grass_wind) thì đặt `sway` giống vật liệu gốc để lớp sáng lay cùng.
shader_type spatial;
render_mode blend_add, unshaded, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

global uniform vec3 wind_direction;
global uniform sampler2D wind_noise;
global uniform float wind_scale;
global uniform float wind_speed;
global uniform float wind_strength;

uniform vec4 glow_color : source_color = vec4(1.0, 0.86, 0.5, 1.0);
uniform float strength = 0.0;
uniform float sway = 0.0;

void vertex() {
	if (sway > 0.0) {
		vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		vec2 dir = normalize(wind_direction.xz + vec2(0.0001));
		float n = texture(wind_noise, wp.xz * wind_scale + dir * TIME * wind_speed).r;
		float w = UV.y * UV.y * wind_strength * sway * (n - 0.35);
		VERTEX.xz += dir * w * 0.6;
		VERTEX.y -= abs(w) * 0.15;
	}
}

void fragment() {
	float f = 1.0 - abs(dot(normalize(NORMAL), normalize(VIEW)));
	float rim = pow(f, 2.0);
	float pulse = 0.8 + 0.2 * sin(TIME * 4.0);
	ALBEDO = glow_color.rgb * (0.22 + rim * 0.6) * strength * pulse;
}
