// Lớp phủ "bị nhiễm ngoài hành tinh" (12/2026) cho vật tương tác được của map Rừng (dây leo, củ rễ, gân rễ, cổng rễ…):
// nhuộm tím phủ lên vật liệu gốc + gân tím hồng phát sáng chảy chậm (nhiễu theo tọa độ thế giới) + viền tím nhạt (fresnel).
// Gắn vào material_overlay qua InfectionTint. Vật lay gió (grass_wind) thì đặt `sway` để lớp phủ lay cùng.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled, unshaded, fog_disabled;

global uniform vec3 wind_direction;
global uniform sampler2D wind_noise;
global uniform float wind_scale;
global uniform float wind_speed;
global uniform float wind_strength;

uniform vec4 tint_color : source_color = vec4(0.42, 0.12, 0.62, 1.0);
uniform vec4 vein_color : source_color = vec4(1.0, 0.35, 0.95, 1.0);
uniform float tint_amount : hint_range(0.0, 1.0) = 0.58;
uniform float vein_amount : hint_range(0.0, 1.0) = 0.9;
uniform float vein_scale = 1.6;
uniform float sway = 0.0;
uniform float grow = 0.0;

varying vec3 wpos;

float hash(vec3 p) {
	return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453);
}

float vnoise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	vec3 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), u.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), u.x), u.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), u.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), u.x), u.y), u.z);
}

void vertex() {
	VERTEX += NORMAL * grow;
	if (sway > 0.0) {
		vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		vec2 dir = normalize(wind_direction.xz + vec2(0.0001));
		float n = texture(wind_noise, wp.xz * wind_scale + dir * TIME * wind_speed).r;
		float w = UV.y * UV.y * wind_strength * sway * (n - 0.35);
		VERTEX.xz += dir * w * 0.6;
		VERTEX.y -= abs(w) * 0.15;
	}
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float f = 1.0 - abs(dot(normalize(NORMAL), normalize(VIEW)));
	vec3 p = wpos * vein_scale;
	float n = vnoise(p + vec3(0.0, TIME * 0.25, 0.0)) * 0.65 + vnoise(p * 2.3 - vec3(TIME * 0.18)) * 0.35;
	// gân: dải hẹp quanh mức 0.5 của nhiễu → mạng lưới gân ngoằn ngoèo
	float vein = 1.0 - smoothstep(0.0, 0.06, abs(n - 0.5));
	float pulse = 0.7 + 0.3 * sin(TIME * 2.2 + wpos.x * 0.7 + wpos.z * 0.5);
	vec3 col = tint_color.rgb;
	col = mix(col, vein_color.rgb, vein * vein_amount * pulse);
	col = mix(col, vec3(0.9, 0.7, 1.0), pow(f, 2.5) * 0.45);
	ALBEDO = col;
	ALPHA = clamp(tint_amount + vein * vein_amount * 0.4 * pulse + pow(f, 2.5) * 0.3, 0.0, 0.95);
}
