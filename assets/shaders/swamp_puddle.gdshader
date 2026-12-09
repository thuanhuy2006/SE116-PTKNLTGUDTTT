// Vũng nước đọng trên bãi đầm (SwampScatter, mặt phẳng 1 × 1 m): hình loang méo theo nhiễu (hạt giống = màu bản
// COLOR.r), viền đất ướt sẫm, giữa trong sẫm phản chiếu trời + gợn nhẹ.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

uniform vec4 water_color : source_color = vec4(0.16, 0.2, 0.17, 0.85);
uniform vec4 sky_color : source_color = vec4(0.55, 0.62, 0.58, 1.0);
uniform vec4 rim_color : source_color = vec4(0.12, 0.11, 0.08, 0.55);

varying float seed;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	seed = COLOR.r * 97.0;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float ang = atan(p.y, p.x);
	float r = length(p);
	float wob = vnoise(vec2(cos(ang), sin(ang)) * 1.6 + seed) * 0.45 + vnoise(vec2(cos(ang), sin(ang)) * 3.5 + seed * 1.7) * 0.18;
	float edge = 0.62 + wob * 0.6;
	float inside = smoothstep(edge, edge - 0.08, r);
	float rim = smoothstep(edge + 0.14, edge, r) * (1.0 - inside);
	// gợn nước
	float rip = vnoise(UV * 9.0 + vec2(TIME * 0.15, TIME * 0.11) + seed);
	vec3 n_view = normalize(NORMAL);
	float fres = pow(1.0 - clamp(dot(n_view, normalize(VIEW)), 0.0, 1.0), 3.0);
	vec3 wc = mix(water_color.rgb, sky_color.rgb, clamp(fres * 0.9 + rip * 0.12, 0.0, 1.0));
	ALBEDO = mix(rim_color.rgb, wc, inside);
	ALPHA = max(inside * water_color.a, rim * rim_color.a);
	ROUGHNESS = mix(0.8, 0.06, inside);
	SPECULAR = mix(0.2, 0.7, inside);
}
