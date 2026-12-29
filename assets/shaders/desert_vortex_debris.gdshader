// Đá vụn bay quanh lốc: khối low-poly mặt phẳng, tự lộn. INSTANCE_CUSTOM: x góc · y pha · z cỡ · w ngẫu nhiên
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled, fog_disabled;

#include "desert_vortex_shape.gdshaderinc"

uniform vec4 col_a : source_color = vec4(0.72, 0.50, 0.31, 1.0);
uniform vec4 col_b : source_color = vec4(0.55, 0.34, 0.22, 1.0);
uniform vec3 tint : source_color = vec3(1.0);
uniform float spin = 3.4;
uniform float period = 3.6;

varying vec3 wpos;
varying flat vec3 tone;

mat3 turn(vec3 ax, float a) {
	float s = sin(a), c = cos(a), o = 1.0 - c;
	return mat3(vec3(o * ax.x * ax.x + c, o * ax.x * ax.y + ax.z * s, o * ax.z * ax.x - ax.y * s),
			vec3(o * ax.x * ax.y - ax.z * s, o * ax.y * ax.y + c, o * ax.y * ax.z + ax.x * s),
			vec3(o * ax.z * ax.x + ax.y * s, o * ax.y * ax.z - ax.x * s, o * ax.z * ax.z + c));
}

void vertex() {
	vec4 c = INSTANCE_CUSTOM;
	float s = fract(c.y + TIME / period);
	float a = c.x * TAU + TIME * spin * (0.8 + 0.5 * c.w);
	vec3 p = vortex_point(mix(0.03, 0.85, s), a, 0.25 + 0.55 * c.w, TIME);
	float size = mix(0.10, 0.26, c.z * c.z) * smoothstep(0.0, 0.1, s) * smoothstep(1.0, 0.85, s) * smoothstep(0.1, 0.6, grow);
	vec3 q = turn(normalize(vec3(c.w - 0.5, 0.6, c.z - 0.4)), TIME * (3.0 + 4.0 * c.w) + c.x * 9.0) * (VERTEX * vec3(1.0, 0.7, 0.85));
	wpos = (MODEL_MATRIX * vec4(p + q * size, 1.0)).xyz;
	tone = mix(col_a.rgb, col_b.rgb, c.w) * tint;
	VERTEX = (VIEW_MATRIX * vec4(wpos, 1.0)).xyz;
	MODELVIEW_MATRIX = mat4(1.0);
}

void fragment() {
	vec3 n = normalize(cross(dFdx(wpos), dFdy(wpos)));
	n *= sign(dot(n, CAMERA_POSITION_WORLD - wpos));
	ALBEDO = tone * (0.72 + 0.42 * clamp(dot(n, normalize(vec3(-0.5, 0.75, 0.45))), 0.0, 1.0));
}
