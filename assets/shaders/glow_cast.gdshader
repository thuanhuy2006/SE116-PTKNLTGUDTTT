// Ánh sáng nấm phát quang hắt lên MỌI bề mặt quanh cụm nấm (đất, cỏ, gốc cây, Foxy đi ngang) – như đèn thật nhưng không
// dùng OmniLight3D (Compatibility chỉ cho 8 đèn / mesh → mặt đất bị cắt mảng). Cùng cách với fire_glow.gdshader, bản
// MultiMesh: mỗi instance là khối hộp cạnh 2 × radius quanh một cụm, cả map một lần vẽ. INSTANCE_CUSTOM.r = mức thức.
shader_type spatial;
render_mode blend_add, depth_draw_never, depth_test_disabled, cull_front, unshaded, shadows_disabled, fog_disabled;

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler2D screen_tex : hint_screen_texture, filter_nearest, repeat_disable;
uniform vec4 glow_color : source_color = vec4(0.35, 0.95, 1.0, 1.0);
uniform float strength = 0.95;
uniform float radius = 4.2;
/// Mức sáng lúc ngủ (so với lúc thức)
uniform float dim = 0.0;

varying flat vec3 center;
varying flat float level;

void vertex() {
	center = MODEL_MATRIX[3].xyz;
	level = mix(dim, 1.0, INSTANCE_CUSTOM.r) * (1.0 + 0.1 * sin(TIME * 1.3 + center.x * 1.7 + center.z * 2.3));
}

void fragment() {
	float depth = textureLod(depth_tex, SCREEN_UV, 0.0).r;
	vec4 v = INV_PROJECTION_MATRIX * vec4(vec3(SCREEN_UV, depth) * 2.0 - 1.0, 1.0);
	vec3 world = (INV_VIEW_MATRIX * vec4(v.xyz / v.w, 1.0)).xyz;
	float fall = clamp(1.0 - distance(world, center) / radius, 0.0, 1.0);
	fall *= fall;
	vec3 surface = textureLod(screen_tex, SCREEN_UV, 0.0).rgb;
	float lum = max(surface.r, max(surface.g, surface.b));
	// nhuộm theo sắc bề mặt (đá ra đá, cỏ ra cỏ); chỗ đã sáng (chính cây nấm, trong ánh đèn) hắt nhẹ hơn
	vec3 lit = mix(vec3(lum), surface, 0.55) / (lum + 0.12);
	fall *= 1.0 - 0.85 * smoothstep(0.25, 0.7, lum);
	ALBEDO = glow_color.rgb * lit * fall * strength * level;
}
