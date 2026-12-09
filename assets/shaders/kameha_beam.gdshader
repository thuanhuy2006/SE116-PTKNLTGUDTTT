shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 core_color : source_color = vec4(0.92, 0.99, 1.0, 1.0);
uniform vec4 outer_color : source_color = vec4(0.14, 0.78, 1.0, 1.0);
uniform float intensity : hint_range(0.2, 8.0) = 3.6;
uniform float fade_alpha : hint_range(0.0, 1.0) = 1.0;
uniform float scroll_speed : hint_range(0.5, 14.0) = 6.5;
uniform float fresnel_power : hint_range(0.0, 5.0) = 1.4;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.5);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

void fragment() {
	vec2 uv = UV;
	float plasma_a = vnoise(vec2(uv.x * 7.0 + uv.y * 2.5, uv.y * 8.0 - TIME * scroll_speed));
	float plasma_b = vnoise(vec2(uv.x * 13.0 - uv.y * 3.0, uv.y * 14.0 - TIME * (scroll_speed * 1.45)));
	float lightning = smoothstep(0.42, 0.88, mix(plasma_a, plasma_b, 0.5));

	float fres = 1.0;
	if (fresnel_power > 0.01) {
		float ndotv = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
		fres = mix(0.55, 1.25, pow(1.0 - ndotv, fresnel_power));
	}

	vec3 col = mix(outer_color.rgb, core_color.rgb, clamp(lightning * 0.85, 0.0, 1.0));
	float alpha = (0.42 + 0.58 * lightning) * fade_alpha * fres;
	ALBEDO = col * intensity * (0.75 + 0.65 * lightning);
	ALPHA = clamp(alpha, 0.0, 1.0);
}
