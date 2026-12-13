shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha;

// Shader Hoa Sen / La Sen / Cuong Sen (tuong thich GL Compatibility)
// Ban co the chinh truc tiep color_top, color_bottom, emission_strength, bob_height trong Inspector!

uniform bool use_texture = false;
uniform sampler2D albedo_texture : source_color, filter_linear_mipmap, repeat_disable;
uniform float alpha_scissor : hint_range(0.05, 0.95) = 0.45;

uniform vec4 color_top : source_color = vec4(1.0, 0.62, 0.78, 1.0);
uniform vec4 color_bottom : source_color = vec4(0.84, 0.24, 0.48, 1.0);
uniform float color_variation : hint_range(0.0, 0.35) = 0.08;

uniform float height_min = 0.0;
uniform float height_max = 4.2;

uniform float roughness : hint_range(0.0, 1.0) = 0.65;
uniform float specular : hint_range(0.0, 1.0) = 0.18;
uniform float backlight_strength : hint_range(0.0, 1.0) = 0.35;
uniform float emission_strength : hint_range(0.0, 1.5) = 0.0;

uniform float bob_height : hint_range(0.0, 0.5) = 0.07;
uniform float bob_speed : hint_range(0.0, 5.0) = 1.6;
uniform float sway_strength : hint_range(0.0, 0.6) = 0.10;
uniform float sway_speed : hint_range(0.0, 5.0) = 1.3;

varying float v_grad;
varying float v_seed;

float hash_xz(vec2 p) {
	vec2 q = fract(p * vec2(0.1031, 0.1030));
	q += dot(q, q.yx + 33.33);
	return fract((q.x + q.y) * q.x);
}

void vertex() {
	vec3 world_origin = NODE_POSITION_WORLD;
	float seed = hash_xz(floor(world_origin.xz * 0.75));
	v_seed = seed;

	float grad = clamp((VERTEX.y - height_min) / max(height_max - height_min, 0.001), 0.0, 1.0);
	v_grad = grad;

	float phase = TIME * bob_speed + world_origin.x * 0.37 + world_origin.z * 0.29 + seed * 6.2831;
	float bob = sin(phase) * bob_height;

	float sway_phase = TIME * sway_speed + world_origin.x * 0.25 + world_origin.z * 0.21 + seed * 9.42;
	float sway = sin(sway_phase) * sway_strength * grad;

	VERTEX.y += bob;
	VERTEX.x += sway;
	VERTEX.z += cos(sway_phase * 0.85) * sway_strength * 0.6 * grad;
}

void fragment() {
	float tex_luma = 1.0;
	if (use_texture) {
		vec4 tex = texture(albedo_texture, UV);
		ALPHA = tex.a;
		ALPHA_SCISSOR_THRESHOLD = alpha_scissor;
		tex_luma = clamp(dot(tex.rgb, vec3(0.299, 0.587, 0.114)), 0.35, 1.15);
	}

	vec3 base_col = mix(color_bottom.rgb, color_top.rgb, smoothstep(0.05, 0.95, v_grad));
	float tint_shift = (v_seed - 0.5) * 2.0 * color_variation;
	base_col = clamp(base_col * (1.0 + tint_shift), vec3(0.0), vec3(1.5));

	ALBEDO = base_col * mix(0.80, 1.12, tex_luma);
	ROUGHNESS = roughness;
	SPECULAR = specular;
	BACKLIGHT = color_top.rgb * backlight_strength;
	EMISSION = base_col * emission_strength;
}
