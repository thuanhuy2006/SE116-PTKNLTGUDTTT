shader_type canvas_item;

uniform vec4 aura_color : source_color = vec4(0.18, 0.82, 0.72, 1.0);
uniform vec4 accent_color : source_color = vec4(0.94, 0.80, 0.44, 1.0);
uniform float spin_speed : hint_range(-2.0, 2.0) = 0.35;
uniform float intensity : hint_range(0.0, 2.0) = 0.85;
uniform float rays_count : hint_range(4.0, 16.0) = 8.0;

void fragment() {
	vec2 p = UV - vec2(0.5);
	float r = length(p);
	float theta = atan(p.y, p.x);

	// Soft edge mask so shader never shows hard square corners
	float edge_fade = smoothstep(0.50, 0.18, r);

	// Radiant center orb
	float core = exp(-r * 6.5) * 0.9;

	// Rotating arcane mandala rays
	float ray_wave = 0.5 + 0.5 * cos(theta * rays_count + TIME * spin_speed);
	float rays = pow(ray_wave, 4.0) * smoothstep(0.49, 0.06, r) * 0.55;

	// Outer & inner segmented rune rings
	float ring1_dist = abs(r - 0.34);
	float ring1_ticks = 0.45 + 0.55 * smoothstep(-0.2, 0.5, cos(theta * 12.0 - TIME * spin_speed * 1.4));
	float ring1 = smoothstep(0.016, 0.002, ring1_dist) * ring1_ticks * 0.72;

	float ring2_dist = abs(r - 0.24);
	float ring2_ticks = 0.55 + 0.45 * sin(theta * 8.0 + TIME * spin_speed * 1.8);
	float ring2 = smoothstep(0.012, 0.002, ring2_dist) * ring2_ticks * 0.60;

	// Diamond compass ticks along 45-degree diagonals
	float diag_wave = pow(max(0.0, cos(theta * 4.0)), 14.0);
	float ticks = diag_wave * smoothstep(0.03, 0.004, abs(r - 0.41)) * 0.85;

	vec3 col = mix(aura_color.rgb, accent_color.rgb, clamp(core * 0.55 + ring2 * 0.65 + ticks, 0.0, 1.0));
	float alpha = (core + rays + ring1 + ring2 + ticks) * edge_fade * intensity;

	COLOR = vec4(col, clamp(alpha, 0.0, 1.0) * COLOR.a);
}
