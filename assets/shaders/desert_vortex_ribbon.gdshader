// Dải gió cát quấn quanh lốc: mỗi bản MultiMesh là một dải cong thuôn hai đầu, vừa xoay vừa leo lên.
// INSTANCE_CUSTOM: x góc · y pha · z độ rộng · w ngẫu nhiên
shader_type spatial;
render_mode blend_mix, unshaded, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

#include "desert_vortex_shape.gdshaderinc"

uniform vec4 col_a : source_color = vec4(0.99, 0.87, 0.62, 1.0);
uniform vec4 col_b : source_color = vec4(0.88, 0.68, 0.41, 1.0);
uniform vec3 tint : source_color = vec3(1.0);
uniform float spin = 4.6;           // rad/s
uniform float period = 2.6;
uniform vec3 foxy = vec3(0.0, -200.0, 0.0);

varying float fade;
varying float side;
varying flat vec3 tone;
varying flat float back;

void vertex() {
	vec4 c = INSTANCE_CUSTOM;
	float s = fract(c.y + TIME / period);
	float arc = mix(1.5, 2.6, c.w);
	float along = UV.x;
	float a = c.x * TAU + TIME * spin * (0.85 + 0.3 * c.w) + along * arc;
	float mid = c.x * TAU + TIME * spin * (0.85 + 0.3 * c.w) + 0.5 * arc;
	float v = mix(0.02, 0.92, s) + along * 0.07;
	float taper = sin(along * PI);
	float wide = mix(0.022, 0.050, c.z) * taper;
	float vv = clamp(v + (UV.y - 0.5) * wide, 0.0, 1.0);
	vec3 w = (MODEL_MATRIX * vec4(vortex_point(vv, a, 0.10 + 0.28 * c.w, TIME), 1.0)).xyz;
	vec3 o = vec3(cos(a), 0.0, sin(a));
	float f = dot(o, normalize(vec3(CAMERA_POSITION_WORLD.x - w.x, 0.0, CAMERA_POSITION_WORLD.z - w.z)));
	fade = smoothstep(0.0, 0.18, s) * smoothstep(1.0, 0.7, s) * smoothstep(-0.25, 0.25, f) * smoothstep(0.15, 0.6, grow);
	fade *= mix(0.15, 1.0, foxy_window(w, CAMERA_POSITION_WORLD, foxy));
	side = UV.y;
	tone = mix(col_b.rgb, col_a.rgb, step(0.45, fract(c.w * 7.3))) * tint;
	VERTEX = (VIEW_MATRIX * vec4(w, 1.0)).xyz;
	MODELVIEW_MATRIX = mat4(1.0);
}

void fragment() {
	ALBEDO = tone;
	ALPHA = fade * 0.42 * smoothstep(0.0, 0.5, side) * smoothstep(1.0, 0.5, side);
}
