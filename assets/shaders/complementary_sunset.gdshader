shader_type canvas_item;

// Shader khong khi kieu Complementary Shaders (Minecraft) cho toan bo map
// Nang vang kem diu, bong ram mem khong bi den, co cay nga xanh olive am, bloom & haze mo mang.
// Chinh truc tiep trong Inspector cua file: res://assets/shaders/complementary_sunset_mat.tres

uniform sampler2D SCREEN_TEXTURE : hint_screen_texture, filter_linear_mipmap;

// Tong cuong do hieu ung (0 = tat, 1 = day du)
uniform float intensity : hint_range(0.0, 1.5) = 0.92;

// 1. Tong nang vang kem / hoang hon kieu Complementary
uniform vec4 sunset_tint : source_color = vec4(1.0, 0.82, 0.52, 1.0);
uniform float tint_strength : hint_range(0.0, 1.0) = 0.42;

// 2. Diu xanh neon cua co/la sang xanh olive am mat nhu Minecraft Complementary
uniform float green_warm_shift : hint_range(0.0, 1.0) = 0.48;

// 3. Nang sang vang kem (Highlights) & Nang bong ram mem (Lifted Soft Shadows)
uniform vec4 highlight_tint : source_color = vec4(1.0, 0.90, 0.68, 1.0);
uniform float highlight_strength : hint_range(0.0, 1.0) = 0.45;
uniform vec4 shadow_tint : source_color = vec4(0.58, 0.52, 0.44, 1.0);
uniform float shadow_lift : hint_range(0.0, 0.25) = 0.065;
uniform float shadow_strength : hint_range(0.0, 0.6) = 0.22;

// 4. Suong nang / Quang nang hoang hon phia goc tren (Complementary Sun Haze)
uniform vec4 sun_glow_color : source_color = vec4(1.0, 0.80, 0.46, 1.0);
uniform vec2 sun_glow_pos = vec2(0.75, 0.08);
uniform float sun_glow_strength : hint_range(0.0, 0.8) = 0.30;
uniform float sun_glow_radius : hint_range(0.2, 2.0) = 1.15;

// 5. Bloom vang kem diu kieu Complementary (8-tap sieu nhe, tuong thich GL Compatibility)
uniform float bloom_strength : hint_range(0.0, 1.0) = 0.34;
uniform float bloom_threshold : hint_range(0.25, 1.0) = 0.55;
uniform float bloom_spread : hint_range(1.0, 6.0) = 3.0;

// 6. Can chinh tong the (giu mau diu, sang thoang, khong gat)
uniform float saturation : hint_range(0.5, 1.5) = 0.90;
uniform float contrast : hint_range(0.7, 1.4) = 0.98;
uniform float brightness : hint_range(0.7, 1.4) = 1.05;
uniform float vignette_strength : hint_range(0.0, 0.8) = 0.10;

float get_luma(vec3 c) {
	return dot(c, vec3(0.299, 0.587, 0.114));
}

void fragment() {
	vec3 orig = texture(SCREEN_TEXTURE, SCREEN_UV).rgb;
	vec3 col = orig;

	// 1. Soft creamy golden bloom (Complementary signature soft glow)
	if (bloom_strength > 0.001) {
		vec2 px = SCREEN_PIXEL_SIZE * bloom_spread;
		vec3 glow = vec3(0.0);
		vec2 offs[8] = vec2[8](
			vec2(1.0, 0.0), vec2(-1.0, 0.0), vec2(0.0, 1.0), vec2(0.0, -1.0),
			vec2(0.707, 0.707), vec2(-0.707, 0.707), vec2(0.707, -0.707), vec2(-0.707, -0.707)
		);
		for (int i = 0; i < 8; i++) {
			vec3 s = texture(SCREEN_TEXTURE, SCREEN_UV + offs[i] * px).rgb;
			float l = get_luma(s);
			float w = smoothstep(bloom_threshold, bloom_threshold + 0.35, l);
			glow += s * w;
		}
		glow /= 8.0;
		col += glow * highlight_tint.rgb * bloom_strength;
	}

	// 2. Diu xanh la neon sang xanh olive-vang am (giong co Minecraft Complementary)
	float green_excess = max(col.g - max(col.r, col.b), 0.0);
	if (green_excess > 0.001 && green_warm_shift > 0.001) {
		float g_mask = clamp(green_excess * 2.2, 0.0, 1.0) * green_warm_shift;
		col.r += green_excess * 0.42 * g_mask;
		col.g -= green_excess * 0.14 * g_mask;
		col.b += green_excess * 0.08 * g_mask;
	}

	// 3. Nang bong ram mem (khong bi den cung) + Vung sang vang kem
	float luma = clamp(get_luma(col), 0.0, 1.0);
	float hi_mask = smoothstep(0.30, 0.90, luma);
	float sh_mask = 1.0 - smoothstep(0.04, 0.52, luma);

	col += shadow_tint.rgb * shadow_lift * sh_mask;
	col = mix(col, mix(col, shadow_tint.rgb * (0.45 + luma), 0.35), sh_mask * shadow_strength);
	col = mix(col, col * highlight_tint.rgb * 1.04, hi_mask * highlight_strength);

	// 4. Lop am vang kem / hoang hon tong the (khong cong trang gay choi)
	vec3 warm_graded = col * mix(vec3(1.0), sunset_tint.rgb * 1.06, 0.85);
	col = mix(col, warm_graded, tint_strength);

	// 5. Quang nang + suong am phia goc tren
	float dist = length((SCREEN_UV - sun_glow_pos) * vec2(1.15, 1.0));
	float sun_haze = smoothstep(sun_glow_radius, 0.0, dist);
	sun_haze = sun_haze * sun_haze;
	col += sun_glow_color.rgb * sun_haze * sun_glow_strength * (0.50 + 0.50 * luma);

	// 6. Soft Filmic color balance (dịu mắt, thoáng sáng)
	float final_luma = get_luma(col);
	col = mix(vec3(final_luma), col, saturation);
	col = (col - 0.5) * contrast + 0.5;
	col *= brightness;

	// 7. Vignette cuc nhe + chong chay sang (soft highlight roll-off)
	vec2 v_uv = SCREEN_UV * 2.0 - 1.0;
	float vig = 1.0 - dot(v_uv, v_uv) * 0.30 * vignette_strength;
	col *= clamp(vig, 0.50, 1.0);

	col = max(col, vec3(0.0));
	col = col / (vec3(1.0) + max(col - vec3(0.82), vec3(0.0)) * 0.75);
	COLOR = vec4(mix(orig, col, clamp(intensity, 0.0, 1.5)), 1.0);
}
