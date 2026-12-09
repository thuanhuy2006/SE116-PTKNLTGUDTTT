shader_type spatial;
render_mode blend_add, depth_draw_opaque, cull_disabled, unshaded;

uniform vec4 rim_color : source_color = vec4(1.0, 0.58, 0.16, 1.0);
uniform vec4 band_color : source_color = vec4(1.0, 0.90, 0.52, 1.0);
uniform float fade_alpha = 1.0;

void fragment() {
	float ndv = abs(dot(NORMAL, VIEW));
	float fresnel = pow(1.0 - clamp(ndv, 0.0, 1.0), 2.3);

	// Dải sóng năng lượng xoắn quanh vòm cầu
	float sweep = sin(UV.y * 28.0 - TIME * 7.0 + sin(UV.x * 16.0) * 1.5);
	float lattice = smoothstep(0.62, 0.98, sweep) * 0.45;
	float diag = smoothstep(0.75, 0.99, sin((UV.x * 18.0 + UV.y * 12.0) + TIME * 4.0)) * 0.25;

	float energy = fresnel * 0.85 + lattice * (0.35 + fresnel * 0.65) + diag;
	vec3 col = mix(rim_color.rgb, band_color.rgb, clamp(fresnel * 0.5 + lattice, 0.0, 1.0));

	ALBEDO = col * 2.4;
	ALPHA = clamp(energy * 0.52 * fade_alpha, 0.0, 0.72);
}
