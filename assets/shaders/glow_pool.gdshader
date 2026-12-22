// Quầng sáng xanh lơ trên đất dưới cụm nấm phát quang – độ sáng theo INSTANCE_CUSTOM.r (0 ngủ, 1 sáng)
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

uniform vec4 glow_color : source_color = vec4(0.35, 0.95, 1.0, 1.0);
uniform float strength = 0.5;

varying float awake;

void vertex() {
	awake = INSTANCE_CUSTOM.r;
}

void fragment() {
	float d = length(UV - vec2(0.5)) * 2.0;
	float a = clamp(1.0 - d, 0.0, 1.0);
	a = a * a * strength * awake;
	ALBEDO = glow_color.rgb * a;
	ALPHA = a;
}
