shader_type canvas_item;

uniform vec4 shimmer_color : source_color = vec4(1.0, 0.91, 0.62, 1.0);
uniform vec4 border_color : source_color = vec4(1.0, 0.74, 0.22, 1.0);
uniform float pulse_speed : hint_range(0.0, 6.0) = 2.6;
uniform float sweep_speed : hint_range(0.0, 3.0) = 0.72;
uniform float active_strength : hint_range(0.0, 2.0) = 1.0;

void fragment() {
	vec2 uv = UV;
	float pulse = 0.55 + 0.45 * sin(TIME * pulse_speed);

	// Sweeping golden diagonal highlight band
	float cycle = fract(TIME * sweep_speed);
	float sweep_pos = -0.35 + cycle * 2.0;
	float diag = uv.x * 0.7 + uv.y * 0.4;
	float band = max(0.0, 1.0 - abs(diag - sweep_pos) * 7.0);
	float sweep = pow(band, 2.2) * 0.58;

	// Animated inner border highlight
	float edge = min(min(uv.x, 1.0 - uv.x), min(uv.y, 1.0 - uv.y));
	float rim = smoothstep(0.055, 0.003, edge) * (0.45 + 0.45 * pulse);

	vec3 col = mix(border_color.rgb, shimmer_color.rgb, clamp(sweep * 1.4, 0.0, 1.0));
	float alpha = (sweep + rim * 0.65) * active_strength;

	COLOR = vec4(col, clamp(alpha, 0.0, 0.85) * COLOR.a);
}
