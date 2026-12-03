// Viền sáng cho vật tương tác được (InteractHighlight gắn vào material_overlay): viền nền mảnh khi ở xa (`ambient`),
// sáng đậm nhấp nháy khi Foxy đứng gần (`strength`).
// Phủ màu (blend_mix, màu xanh lơ đậm – tương phản với nền cỏ / lá vàng / đất): viền đậm (fresnel) + phủ nhẹ toàn thân, nhấp nháy.
// Vật có lay gió (grass_wind) thì đặt `sway` giống vật liệu gốc để lớp sáng lay cùng.
shader_type spatial;
render_mode blend_mix, unshaded, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

global uniform vec3 wind_direction;
global uniform sampler2D wind_noise;
global uniform float wind_scale;
global uniform float wind_speed;
global uniform float wind_strength;

uniform vec4 glow_color : source_color = vec4(0.1, 0.9, 1.0, 1.0);
uniform float strength = 0.0;
// viền nền khi ở xa (0..1): viền mảnh + phủ rất nhẹ, không nhấp nháy – tách vật khỏi nền cỏ / cây
uniform float ambient = 0.0;
uniform float sway = 0.0;

uniform float grow = 0.05;

void vertex() {
	// Phình nhẹ theo pháp tuyến → viền sáng lộ ra quanh bóng vật
	VERTEX += NORMAL * grow;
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
	float rim = pow(f, 1.6);
	// 12/2026: đậm hơn (góp ý playtest – vật vẫn chìm trong nền): phủ nền 0.55, viền gần trắng
	float pulse = 0.78 + 0.22 * sin(TIME * 4.0);
	ALBEDO = mix(glow_color.rgb, vec3(1.0), rim * 0.55);
	float near_a = (0.55 + rim * 1.0) * strength * pulse;
	float amb_a = (0.12 + smoothstep(0.35, 0.9, f) * 0.85) * ambient;
	ALPHA = clamp(max(near_a, amb_a), 0.0, 0.97);
}
