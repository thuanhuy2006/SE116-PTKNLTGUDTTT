shader_type canvas_item;

uniform vec4 base_top : source_color = vec4(0.043, 0.102, 0.149, 0.96);
uniform vec4 base_bottom : source_color = vec4(0.020, 0.047, 0.075, 0.98);
uniform vec4 glow_color : source_color = vec4(0.18, 0.72, 0.65, 1.0);
uniform vec4 rim_color : source_color = vec4(0.784, 0.667, 0.431, 1.0);
uniform float glow_intensity : hint_range(0.0, 2.0) = 0.34;
uniform float sheen_speed : hint_range(0.0, 3.0) = 0.38;
uniform float sheen_strength : hint_range(0.0, 1.0) = 0.22;
uniform float sheen_offset : hint_range(0.0, 1.0) = 0.0;
uniform float rim_strength : hint_range(0.0, 1.5) = 0.28;
uniform float bg_opacity : hint_range(0.0, 1.0) = 1.0;
uniform float radial_mask : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 uv = UV;
	// Base obsidian dark-teal vertical gradient
	vec4 bg = mix(base_top, base_bottom, clamp(uv.y * 1.05, 0.0, 1.0));

	// Bottom-up radial aura glow + subtle upper halo
	float bottom_dist = length(vec2((uv.x - 0.5) * 1.15, (1.0 - uv.y) * 1.25));
	float bottom_glow = exp(-bottom_dist * 3.1) * glow_intensity;
	float top_glow = exp(-length(vec2((uv.x - 0.5) * 1.4, uv.y * 1.6)) * 4.2) * (glow_intensity * 0.45);
	vec3 fx_glow = glow_color.rgb * (bottom_glow + top_glow);

	// Crisp 45-degree diagonal holographic sheen sweep
	float cycle = fract(TIME * sheen_speed + sheen_offset);
	float sweep_pos = -0.5 + cycle * 2.4;
	float diag = uv.x * 0.65 + uv.y * 0.55;
	float band = max(0.0, 1.0 - abs(diag - sweep_pos) * 6.5);
	float sheen = pow(band, 2.6) * sheen_strength;
	float band_thin = max(0.0, 1.0 - abs(diag - (sweep_pos - 0.10)) * 18.0);
	sheen += pow(band_thin, 2.0) * (sheen_strength * 0.45);
	vec3 fx_sheen = mix(rim_color.rgb, vec3(1.0, 0.97, 0.88), 0.45) * sheen;

	// Subtle inner metallic rim sheen near edges
	float edge_x = min(uv.x, 1.0 - uv.x);
	float edge_y = min(uv.y, 1.0 - uv.y);
	float edge = min(edge_x, edge_y);
	float rim = smoothstep(0.045, 0.002, edge) * rim_strength;
	float rim_pulse = 0.82 + 0.18 * sin(TIME * 2.0 + uv.x * 4.0 + uv.y * 4.0);
	vec3 fx_rim = rim_color.rgb * rim * rim_pulse;

	float edge_mask = 1.0;
	if (radial_mask > 0.5) {
		edge_mask = smoothstep(0.01, 0.14, edge);
	}
	vec3 final_rgb = mix(vec3(0.0), bg.rgb, bg_opacity) + fx_glow + fx_sheen + fx_rim;
	float final_a = clamp(bg.a * bg_opacity + (bottom_glow + top_glow + sheen + rim) * 0.85, 0.0, 1.0) * edge_mask;

	COLOR = vec4(final_rgb, final_a * COLOR.a);
}
