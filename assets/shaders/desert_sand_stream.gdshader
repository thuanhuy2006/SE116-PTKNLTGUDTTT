// Hạt cát bay theo dòng, mỗi bản MultiMesh là một vệt ngắn dọc hướng bay. Trục +Z của node = hướng miệng Thú đội sọ.
// suck = false: đuôi hạt cuộn sau khối cát đang bay · suck = true: cát sát nền phía trước bị hút dồn vào miệng (gốc node)
// INSTANCE_CUSTOM: x góc · y pha · z, w ngẫu nhiên
shader_type spatial;
render_mode blend_mix, unshaded, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform vec4 col_a : source_color = vec4(0.98, 0.84, 0.58, 1.0);
uniform vec4 col_b : source_color = vec4(0.84, 0.61, 0.35, 1.0);
uniform vec4 col_c : source_color = vec4(0.62, 0.42, 0.24, 1.0);
uniform vec3 tint : source_color = vec3(1.0);
uniform bool suck = false;
uniform float radius = 0.6;
uniform float reach = 2.6;       // đuôi dài / hút từ xa bao nhiêu mét
uniform float floor_y = -1.0;    // mặt nền so với gốc (kiểu hút)
uniform float period = 0.42;
uniform float width = 0.05;
uniform float len = 0.22;
uniform float gate = 1.0;

varying float fade;
varying flat vec3 tone;

float hash(float n) { return fract(sin(n * 127.1) * 43758.5453); }

vec3 path(vec4 c, float t) {
	if (suck) {
		float far = mix(1.4, reach, c.z);
		float e = t * t * (1.6 - 0.6 * t);
		float a = (c.x - 0.5) * 1.15 + sin(t * 7.0 + c.w * TAU) * 0.07;
		float r = far * (1.0 - e);
		float up = smoothstep(0.35, 1.0, t);
		float w = c.x * TAU + t * 9.0;
		float curl = radius * 0.55 * up * (1.0 - t);
		return vec3(sin(a) * r + cos(w) * curl, mix(floor_y + 0.08 + 0.35 * hash(c.w * 3.0), 0.0, up) + sin(w) * curl, cos(a) * r);
	}
	float w = c.x * TAU + t * (5.0 + 3.0 * c.w);
	float r = radius * (0.55 + 0.6 * c.z) * (1.0 - 0.35 * t) + 0.35 * t * hash(c.w * 7.0);
	return vec3(cos(w) * r, sin(w) * r - 0.5 * t * t, radius * (0.4 - 0.9 * c.w) - t * reach * (0.5 + 0.5 * hash(c.w * 11.0)));
}

void vertex() {
	vec4 c = INSTANCE_CUSTOM;
	float t = fract(c.y + TIME / (period * (0.8 + 0.4 * c.w)));
	vec3 p = path(c, t);
	vec3 q = path(c, min(t + 0.04, 1.0));
	vec3 a = (MODEL_MATRIX * vec4(p, 1.0)).xyz;
	vec3 fwd = normalize((MODEL_MATRIX * vec4(q, 1.0)).xyz - a + vec3(0.0001));
	vec3 side = normalize(cross(fwd, normalize(CAMERA_POSITION_WORLD - a)));
	float s = width * (0.6 + 0.9 * hash(c.w * 5.0));
	a += side * VERTEX.x * s + fwd * VERTEX.y * (s + len * (suck ? 0.4 + t : 1.0 - 0.6 * t));
	fade = gate * smoothstep(0.0, 0.12, t) * (1.0 - smoothstep(suck ? 0.88 : 0.45, 1.0, t));
	float h = hash(c.w * 13.0);
	tone = (h < 0.45 ? col_a.rgb : (h < 0.8 ? col_b.rgb : col_c.rgb)) * tint;
	VERTEX = (VIEW_MATRIX * vec4(a, 1.0)).xyz;
	MODELVIEW_MATRIX = mat4(1.0);
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	ALBEDO = tone;
	ALPHA = fade * smoothstep(1.0, 0.35, dot(q, q)) * 0.95;
}
